// KWin Restore on Wake v1.6
// Fixed: only restore once per screen event, then stop.

var snapshot = {};
var lastScreenCount = workspace.numScreens;
var hasSavedState = false;
var frozen = false;
var needsRestore = false;  // set true on screen change, cleared after restore

function log(msg) {
    print("RestoreWindowsOnWake: " + msg);
}

function capturePositions() {
    var positions = {};
    var count = 0;
    var clients = workspace.clientList();

    for (var i = 0; i < clients.length; i++) {
        var c = clients[i];
        if (c.specialWindow || c.desktopWindow || c.dock) continue;
        if (!c.resourceClass || c.resourceClass.length === 0) continue;

        var g = c.geometry;
        positions[c.windowId] = {
            x: g.x, y: g.y, w: g.width, h: g.height,
            screen: c.screen, min: c.minimized, fs: c.fullScreen, desk: c.desktop
        };
        count++;
    }
    return { pos: positions, n: count };
}

function doRestore() {
    if (!hasSavedState) return;

    // Clear the flag BEFORE moving windows — any events triggered by
    // our geometry changes will see needsRestore=false and ignore them.
    needsRestore = false;
    frozen = false;

    var clients = workspace.clientList();
    var n = 0;

    for (var i = 0; i < clients.length; i++) {
        var c = clients[i];
        var s = snapshot[c.windowId];
        if (!s) continue;

        // Only move if position actually changed — avoids triggering
        // geometry change events for windows that are already correct.
        var g = c.geometry;
        var moved = false;

        if (s.min && !c.minimized) { c.minimized = true; moved = true; }
        else if (!s.min && c.minimized) { c.minimized = false; moved = true; }

        if (s.fs && !c.fullScreen) { c.fullScreen = true; n++; continue; }

        if (g.x !== s.x || g.y !== s.y || g.width !== s.w || g.height !== s.h) {
            c.geometry = { x: s.x, y: s.y, width: s.w, height: s.h };
            moved = true;
        }

        if (moved) n++;
    }

    log("restored " + n + " windows");
}

// Screen events — freeze snapshot and mark that a restore is needed
workspace.numberScreensChanged.connect(function (count) {
    if (!needsRestore && !frozen) {
        frozen = true;
        log("screens: " + lastScreenCount + " -> " + count + " — FROZEN");
    }
    needsRestore = true;
    lastScreenCount = count;
});

workspace.screenResized.connect(function (s) {
    if (!needsRestore && !frozen) {
        frozen = true;
        log("screen " + s + " resized — FROZEN");
    }
    needsRestore = true;
});

// Layout finalized — restore once, then stop.
var restoreTimer = new QTimer();
restoreTimer.interval = 1500;
restoreTimer.singleShot = true;
restoreTimer.timeout.connect(function () {
    if (needsRestore && hasSavedState) {
        doRestore();
        // needsRestore is now false — won't trigger again
        // until the next screen event sets it back to true
    }
});

workspace.virtualScreenGeometryChanged.connect(function () {
    if (!needsRestore) return;  // ignore events from our own restore
    log("virtualScreenGeometryChanged");
    restoreTimer.stop();
    restoreTimer.start();
});

// Periodic snapshot — every 5 seconds when idle
var saveTimer = new QTimer();
saveTimer.interval = 5000;
saveTimer.timeout.connect(function () {
    if (!frozen && !needsRestore) {
        var result = capturePositions();
        snapshot = result.pos;
        hasSavedState = true;
    }
});
saveTimer.start();

// Init
var init = capturePositions();
snapshot = init.pos;
hasSavedState = true;
log("v1.6 init: " + lastScreenCount + " screens, " + init.n + " windows");
