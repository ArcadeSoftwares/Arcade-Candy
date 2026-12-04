# Integrating Arcade Candy into Arcade-OS

**Arcade Candy** builds standard Arch Linux `pacman` packages and publishes them to `../Arcade-OS/local-repo/` (the `arcade-local` repository).

## 1. Automated Workflow (Recommended)

From `/home/abhi9av/Desktop/Arcade-Candy/`:

```bash
# Build arcade-compositor + arcade-greeter, update arcade-local, and hot-reload ISO (~60s)
./scripts/dev.sh hotreload
```

For a clean full ISO rebuild from scratch:

```bash
./scripts/dev.sh iso
```

## 2. Manual Package Build & Repo Sync

```bash
# Build packages and refresh ../Arcade-OS/local-repo/arcade-local.db.tar.gz
./scripts/build-repo.sh
```

Or manually per package:

```bash
cd packages/arcade-compositor && makepkg -sf --noconfirm --nodeps
cd ../arcade-greeter && makepkg -sf --noconfirm --nodeps
cp -f packages/*/*.pkg.tar.zst ../Arcade-OS/local-repo/
repo-add ../Arcade-OS/local-repo/arcade-local.db.tar.gz ../Arcade-OS/local-repo/*.pkg.tar.zst
```

## 3. Arcade-OS Profile Configuration

In `../Arcade-OS/Profile/`:

1. **`packages.x86_64`:** Ensure `arcade-compositor`, `arcade-greeter`, and `greetd` are listed.
2. **Systemd:** `arcade-greeter` installs `/usr/lib/systemd/system/greetd.service.d/arcade-candy.conf`, which overrides `ExecStart` to `/usr/bin/greetd --config /etc/arcade-candy/greetd/config.toml`.
3. **Default Wallpaper:** Stored in `Arcade-OS/Profile/airootfs/usr/share/wallpapers/Arcade/contents/images/3840x2160.png` and referenced by `swaybg` in `wayfire.ini` as well as fallback in `lock/shell.qml` and `greetd/shell.qml`.
4. **Live Boot Behavior:** `wayfire.ini` launches **Calamares** automatically only when `/run/archiso` exists (without opening `kgx` terminal on live boot).
