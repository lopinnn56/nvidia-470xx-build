#!/bin/bash
# Runs inside archlinux:latest on GitHub Actions. Builds nouveau-fw, which
# carries the VBIOS/PGRAPH firmware nouveau needs on G96 (GeForce G210).
set -euxo pipefail

export LC_ALL=C

pacman -Sy --noconfirm archlinux-keyring || true
pacman -Syu --noconfirm --needed base-devel python3 util-linux git

id builder >/dev/null 2>&1 || useradd -m builder
rm -rf /home/builder/src
mkdir -p /home/builder/src
cp -a /src/nouveau-fw/. /home/builder/src/
chown -R builder:builder /home/builder/src
chmod 777 /out

su - builder -c 'cd /home/builder/src && makepkg -A --noconfirm --nodeps'
cp /home/builder/src/*.pkg.tar.zst /out/

echo "==> Built firmware package:"
ls -lh /out
