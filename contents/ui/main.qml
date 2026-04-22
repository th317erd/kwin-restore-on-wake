import QtQuick
import org.kde.kwin

Item {
    id: root

    // Saved window states: { windowId: { x, y, width, height, outputName, desktop } }
    property var savedPositions: ({})
    property int lastScreenCount: 0
    property bool hasSavedState: false
    property bool restorePending: false

    function log(msg) {
        console.log("RestoreWindowsOnWake: " + msg);
    }

    // -----------------------------------------------------------------------
    // Save all window positions
    // -----------------------------------------------------------------------
    function saveAllWindows() {
        var positions = {};
        var count = 0;
        var clients = Workspace.stackingOrder;

        for (var i = 0; i < clients.length; i++) {
            var client = clients[i];

            // Skip special windows
            if (client.specialWindow || client.desktopWindow || client.dock) {
                continue;
            }

            // Skip windows without a resource class (transients, popups)
            if (!client.resourceClass || client.resourceClass.length === 0) {
                continue;
            }

            var geo = client.frameGeometry;
            var outputName = client.output ? client.output.name : "";

            positions[client.internalId] = {
                resourceClass: client.resourceClass,
                caption:       client.caption,
                x:             geo.x,
                y:             geo.y,
                width:         geo.width,
                height:        geo.height,
                outputName:    outputName,
                maximized:     client.maximizedHorizontally && client.maximizedVertically,
                minimized:     client.minimized,
                fullScreen:    client.fullScreen,
                desktop:       client.desktops.length > 0 ? client.desktops[0].x11DesktopNumber : -1,
            };
            count++;
        }

        savedPositions = positions;
        hasSavedState = true;
        log("saved " + count + " window positions");
    }

    // -----------------------------------------------------------------------
    // Restore all window positions
    // -----------------------------------------------------------------------
    function restoreAllWindows() {
        if (!hasSavedState) {
            log("no saved state to restore");
            return;
        }

        var clients = Workspace.stackingOrder;
        var restored = 0;

        for (var i = 0; i < clients.length; i++) {
            var client = clients[i];
            var saved = savedPositions[client.internalId];

            if (!saved) {
                continue;
            }

            // Restore minimized state
            if (saved.minimized && !client.minimized) {
                client.minimized = true;
            } else if (!saved.minimized && client.minimized) {
                client.minimized = false;
            }

            // Restore fullscreen
            if (saved.fullScreen && !client.fullScreen) {
                client.fullScreen = true;
                restored++;
                continue;
            }

            // Restore maximized state
            if (saved.maximized) {
                // First move to the correct position (output), then maximize
                client.frameGeometry = Qt.rect(saved.x, saved.y, saved.width, saved.height);
                client.setMaximize(true, true);
                restored++;
                continue;
            }

            // Restore normal window geometry
            client.frameGeometry = Qt.rect(saved.x, saved.y, saved.width, saved.height);
            restored++;
        }

        log("restored " + restored + " window positions");
    }

    // -----------------------------------------------------------------------
    // Screen change monitoring
    // -----------------------------------------------------------------------
    // Use a timer to debounce rapid screen change events (DPMS off then on
    // fires multiple events). We save on screen decrease, restore on increase.
    Timer {
        id: restoreTimer
        interval: 1500  // wait 1.5s after screens stabilize
        repeat: false
        onTriggered: {
            if (restorePending) {
                restorePending = false;
                restoreAllWindows();
            }
        }
    }

    // Poll screen count — Workspace.screens changes trigger this binding
    property int currentScreenCount: Workspace.screens.length

    onCurrentScreenCountChanged: {
        log("screen count changed: " + lastScreenCount + " -> " + currentScreenCount);

        if (currentScreenCount < lastScreenCount && currentScreenCount >= 0) {
            // Screens decreased — monitors going to sleep or disconnecting.
            // Save positions BEFORE KWin scrambles them.
            // Only save if we're going from a valid count to fewer.
            if (lastScreenCount > 0) {
                log("screens decreased — saving window positions");
                saveAllWindows();
            }
        } else if (currentScreenCount > lastScreenCount && hasSavedState) {
            // Screens increased — monitors waking up.
            // Delay restore to let KWin finish its internal reconfiguration.
            log("screens increased — scheduling restore");
            restorePending = true;
            restoreTimer.restart();
        } else if (currentScreenCount === lastScreenCount && currentScreenCount > 0) {
            // Same count but outputs might have changed (resolution, position).
            // This can happen during DPMS wake without count change.
        }

        lastScreenCount = currentScreenCount;
    }

    // -----------------------------------------------------------------------
    // Periodic save as a safety net
    // -----------------------------------------------------------------------
    Timer {
        id: periodicSaveTimer
        interval: 30000  // every 30 seconds
        repeat: true
        running: true
        onTriggered: {
            // Only save if screens are at full count (not during DPMS off)
            if (Workspace.screens.length === lastScreenCount && lastScreenCount > 0) {
                saveAllWindows();
            }
        }
    }

    // -----------------------------------------------------------------------
    // Initialization
    // -----------------------------------------------------------------------
    Component.onCompleted: {
        lastScreenCount = Workspace.screens.length;
        log("initialized with " + lastScreenCount + " screen(s)");

        // Initial save
        saveAllWindows();
    }
}
