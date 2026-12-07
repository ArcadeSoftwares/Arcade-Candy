# Local Packages (`*.pkg.tar.zst`)

Place any prebuilt Arch `.pkg.tar.zst` packages here (for example, `arcade-connect-0.1.0-1-x86_64.pkg.tar.zst` built from `~/Desktop/Arcade-Connect`).

When you run `./scripts/dev.sh build`, `./scripts/dev.sh hotreload`, `./scripts/dev.sh iso`, or `./scripts/build-repo.sh`, all `*.pkg.tar.zst` files in this folder are automatically copied into `../Arcade-OS/local-repo/` and indexed into `arcade-local.db.tar.gz`.
