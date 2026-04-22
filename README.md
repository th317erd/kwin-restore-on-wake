# KWin Restore on Wake

A KWin script that saves window positions and restores them after monitors sleep/wake, preventing the notorious KDE Plasma window scramble.

## The Problem

When DPMS powers off your monitors (screen lock, energy saving, suspend), KDE's `kscreen` module detects the monitors as "removed" and KWin rearranges all your windows. When the monitors come back, your carefully arranged workspace is gone.

This is a [long-standing KDE bug](https://bugs.kde.org/show_bug.cgi?id=371978) that affects single and multi-monitor setups alike.

## The Fix

This script monitors for screen count changes. When screens disappear (DPMS off), it saves every window's position, size, and state. When screens return, it restores everything after a short debounce to let KWin finish reconfiguring.

As a safety net, positions are also saved every 30 seconds, so even if the DPMS event is missed, there's a recent snapshot to restore from.

## What Gets Saved

For each window:
- Position (x, y)
- Size (width, height)
- Output/monitor assignment
- Maximized, minimized, and fullscreen state
- Virtual desktop assignment

## Installation

### From File (Recommended)

1. Download `restorewindowsonwake.kwinscript` from the [Releases](../../releases) page
2. Open **System Settings** → **Window Management** → **KWin Scripts**
3. Click **"Install from File..."**
4. Select the downloaded `.kwinscript` file
5. Enable the checkbox next to "Restore Windows on Wake"
6. Click **Apply**

### From Command Line

```bash
# Plasma 6
kpackagetool6 --type KWin/Script --install restorewindowsonwake.kwinscript

# Plasma 5
kpackagetool5 --type KWin/Script --install restorewindowsonwake.kwinscript

# Enable it
kwriteconfig5 --file kwinrc --group Plugins --key restorewindowsonwakeEnabled true

# Reload KWin
qdbus org.kde.KWin /KWin reconfigure
```

### Upgrade

```bash
# Plasma 6
kpackagetool6 --type KWin/Script --upgrade restorewindowsonwake.kwinscript

# Plasma 5
kpackagetool5 --type KWin/Script --upgrade restorewindowsonwake.kwinscript
```

### Uninstall

```bash
# Plasma 6
kpackagetool6 --type KWin/Script --remove restorewindowsonwake

# Plasma 5
kpackagetool5 --type KWin/Script --remove restorewindowsonwake
```

## How It Works

1. **On load**: Saves all current window positions and records the screen count.
2. **Every 30 seconds**: Quietly saves a snapshot of all window positions (safety net).
3. **When screen count decreases** (DPMS off, monitor disconnect): Saves all window positions immediately.
4. **When screen count increases** (DPMS on, monitor reconnect): Waits 1.5 seconds for KWin to stabilize, then restores all windows to their saved positions.

The 1.5-second delay after screen reconnect is important — KWin needs a moment to finish its internal reconfiguration before we can reliably move windows.

## Compatibility

| Plasma Version | Status |
|---------------|--------|
| Plasma 6.x | Supported |
| Plasma 5.27+ | Supported |

Works on both X11 and Wayland sessions.

## Troubleshooting

### Check if the script is running

Look for log output in the KWin debug log:

```bash
# Wayland
journalctl --user -u plasma-kwin_wayland.service -f | grep RestoreWindowsOnWake

# X11
journalctl --user -f | grep RestoreWindowsOnWake
```

You should see messages like:
```
RestoreWindowsOnWake: initialized with 2 screen(s)
RestoreWindowsOnWake: saved 15 window positions
```

### Windows still scramble

If windows still rearrange after wake:

1. **The script might not be enabled.** Check: `grep restorewindowsonwake ~/.config/kwinrc`
2. **DPMS might not trigger a screen count change.** Some drivers blank the screen without actually removing the output. In this case, the script's 30-second periodic save is the fallback — but there's a window where recent position changes could be lost.
3. **KWin reconfiguration takes longer than 1.5 seconds.** On slow systems or with many monitors, try increasing the `restoreTimer.interval` in `main.qml`.

### Disable debug logging

The script uses `console.log` for status messages. These appear in the KWin journal but are otherwise harmless. To silence them, comment out the `log()` function body in `main.qml`.

## License

GPL-3.0 — see [LICENSE](LICENSE).

## Contributing

Issues and pull requests welcome. The script is a single QML file at `contents/ui/main.qml` — straightforward to read and modify.
