# Integrating Arcade Crystal into Arcade-OS

Arcade Crystal builds standard Arch `pacman` packages and publishes them to `../Arcade-OS/local-repo/` (the `arcade-local` repository).

## 1. Build & Publish Packages

From `Arcade-Crystal/`:
1. Build each package in `packages/`:
   ```bash
   cd packages/arcade-compositor && makepkg -sf
   ```
2. Copy the resulting `*.pkg.tar.zst` files into `../Arcade-OS/local-repo/`.
3. Update the `arcade-local` repository database:
   ```bash
   repo-add ../Arcade-OS/local-repo/arcade-local.db.tar.gz ../Arcade-OS/local-repo/*.pkg.tar.zst
   ```

## 2. Enable in `Arcade-OS`

Once packages are published to `arcade-local`:
1. In `Arcade-OS/Profile/packages.x86_64`, add `arcade-compositor`, `arcade-shell`, `arcade-greeter`, and `greetd` under `# GUI Layer (arcade-local)`.
2. Enable `greetd.service` in `Arcade-OS/Profile/airootfs/etc/systemd/system/multi-user.target.wants/`.
3. Remove the temporary `tty1` autologin (`getty@tty1.service.d/autologin.conf`), `cage`, `qt6-wayland`, and `/usr/local/bin/arcade-install`.
4. Build the ISO from `Arcade-OS/`:
   ```bash
   ./build.sh --clean
   ```
