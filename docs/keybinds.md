# Keybinds, Gestures & Launcher Commands

## Desktop Shortcuts (`wayfire.ini`)

| Shortcut | Action |
|---|---|
| `Super + Space` | Toggle Caelestia-style bottom-edge App & Command Launcher |
| `Super + Enter` | Launch Terminal (`kgx`) |
| `Super + Q` | Close focused window |
| `Super + F` | Toggle maximize on focused window |
| `Super + H` | Minimize focused window into dock (`squeezimize`) |
| `Super + L` / `Super + M` | Activate lockscreen (`qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate`) |
| `Super + I` | Launch Calamares system installer (`sudo --preserve-env=...`) |
| `Super + Left Drag` | Move floating window |
| `Super + Right Drag` | Resize floating window |

## Dock & Top Bar Interactions

- **Scroll wheel on Bottom Dock:** Smoothly resize dock icons between `30px` and `56px`.
- **Click Dock App:** Launch app (with bounce animation) or focus/minimize/restore existing Wayland window.
- **Top-Left Plymouth Logo:** Open liquid-edge System Menu (`Lock Screen`, `Change Session`, `Install Arcade OS`, `Restart`, `Shut Down`).
- **Top-Center Clock:** Hover to expand full date (`ddd, MMM d · h:mm AP`); click to toggle liquid-edge CPU/RAM & MPRIS Media HUD.
- **Top-Right Status Cluster:** Click to open liquid-edge Control Center (Wi-Fi networks & toggle, Bluetooth toggle, vertical Sound & Brightness pill sliders).

## Launcher `>` Command Mode

Press `Super + Space` (or click the `2×2` SVG Menu icon on the dock) and type `>` to run system commands:

| Command | Action |
|---|---|
| `>wallpaper` | Open horizontal wallpaper carousel (system + `~/Pictures/Wallpapers/` + `+` file picker) |
| `>theme` | Open Theme & Color Picker (Dynamic wallpaper palette, Light/Dark mode, custom hue slider) |
| `>lock` | Lock Screen (`WlSessionLock`) |
| `>session` | Change Session (terminate current Wayfire session and return to `greetd`) |
| `>install` | Install Arcade OS (`calamares`, visible on live boot) |
| `>restart` | Reboot (`systemctl reboot`) |
| `>shut down` | Power Off (`systemctl poweroff`) |
| `>light` / `>dark` | Switch desktop & GTK `color-scheme` between Light and Dark mode |
