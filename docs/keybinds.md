# Keybinds, Gestures & Launcher Commands

## Desktop Shortcuts (`wayfire.ini`)

| Shortcut | Action |
|---|---|
| `Super + Space` | Toggle centered macOS-style Applications Menu Popup |
| `Ctrl + Space` | Toggle bottom-edge Spotlight (Applications + System Options) |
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

## Spotlight Search & System Options (`Ctrl + Space`)

Press `Ctrl + Space` to open the bottom-edge Spotlight drawer and search **Applications** and **System Options** directly:

| Query / Option | Action |
|---|---|
| `wallpaper` | Open horizontal wallpaper carousel (system + `~/Pictures/Wallpapers/` + `+` file picker) |
| `theme` | Open Theme & Color Picker (Dynamic wallpaper palette, Light/Dark mode, custom hue slider) |
| `Lock Screen` | Lock Screen (`WlSessionLock`) |
| `Change Session` | Change Session (terminate current Wayfire session and return to `greetd`) |
| `Install Arcade OS` | Install Arcade OS (`calamares`, visible on live boot) |
| `Restart` | Reboot (`systemctl reboot`) |
| `Shut Down` | Power Off (`systemctl poweroff`) |
| `Light Mode` / `Dark Mode` | Switch desktop & GTK `color-scheme` between Light and Dark mode |
