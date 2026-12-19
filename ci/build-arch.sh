#!/bin/bash
# Runs inside an archlinux:latest container on the GitHub Actions runner.
# Builds the Arch packages and prebuilt kernel modules (linux + linux-zen).
set -euxo pipefail

export LC_ALL=C

# --- Toolchain and kernel headers -------------------------------------------
pacman -Sy --noconfirm archlinux-keyring
pacman -Syu --noconfirm --needed \
    base-devel libarchive util-linux curl zstd kmod \
    linux-headers linux-zen-headers

id builder >/dev/null 2>&1 || useradd -m builder

rm -rf /home/builder/src /home/builder/stage /home/builder/prebuilt
mkdir -p /home/builder/src /home/builder/stage /home/builder/prebuilt
cp -a /src/. /home/builder/src/
# makepkg looks for sources in $SRCDEST/startdir, so place the installer there.
if [ -f /home/builder/src/cache/NVIDIA-Linux-x86_64-470.256.02.run ]; then
    mv /home/builder/src/cache/NVIDIA-Linux-x86_64-470.256.02.run /home/builder/src/
    rmdir /home/builder/src/cache 2>/dev/null || true
fi
chown -R builder:builder /home/builder/src /home/builder/stage /home/builder/prebuilt
chmod 777 /out

# --- 1. Build the AUR-style packages ----------------------------------------
su - builder -c 'cd /home/builder/src && makepkg -A --noconfirm --nodeps'
cp /home/builder/src/*.pkg.tar.zst /out/

# --- 2. Build kernel modules against the installed headers ------------------
KERNEL_SRC=/home/builder/src/src/NVIDIA-Linux-x86_64-470.256.02/kernel

for KVER in $(ls /usr/lib/modules); do
    [ -d "/usr/lib/modules/$KVER/build" ] || continue

    echo "==> Building NVIDIA modules for $KVER"
    BUILD_DIR="/home/builder/modbuild-$KVER"
    rm -rf "$BUILD_DIR"
    cp -a "$KERNEL_SRC" "$BUILD_DIR"
    chown -R builder:builder "$BUILD_DIR"

    su - builder -c "
        set -e
        cd '$BUILD_DIR'
        make -j\$(nproc) modules \
            KERNEL_UNAME='$KVER' \
            IGNORE_CC_MISMATCH=1 \
            IGNORE_PREEMPT_RT_PRESENCE=1
    "

    mkdir -p "/home/builder/stage/$KVER"
    while IFS= read -r -d '' ko; do
        base=$(basename "$ko")
        zstd -q -f -T0 -3 "$ko" -o "/home/builder/stage/$KVER/${base}.zst"
    done < <(find "$BUILD_DIR" -maxdepth 2 -type f -name '*.ko' -print0)
done

# --- 3. Verify the built modules --------------------------------------------
echo "==> Verifying module vermagic"
for KVER in $(ls /home/builder/stage); do
    for m in nvidia nvidia-uvm nvidia-modeset nvidia-drm nvidia-peermem; do
        f="/home/builder/stage/$KVER/$m.ko.zst"
        [ -f "$f" ] || { echo "ERROR: missing module $f"; exit 1; }
        echo "$KVER $m: $(modinfo -F vermagic "$f")"
    done
done

# --- 4. Package the prebuilt modules ----------------------------------------
cat > /home/builder/prebuilt/PKGBUILD <<EOF
pkgname=nvidia-470xx-prebuilt
pkgver=470.256.02
pkgrel=1.$(date -u +%Y%m%d)
pkgdesc="Prebuilt NVIDIA 470xx kernel modules for Arch Linux (built on GitHub Actions)"
arch=('x86_64')
url="https://www.nvidia.com/"
license=('custom')
depends=('nvidia-470xx-utils=470.256.02')
conflicts=('nvidia-470xx-dkms')
provides=('nvidia-470xx-modules')
options=('!strip')
package() {
  local kver
  for kver in \$(ls /home/builder/stage); do
    install -d "\$pkgdir/usr/lib/modules/\$kver/kernel/drivers/video"
    install -m644 "/home/builder/stage/\$kver"/*.ko.zst \\
        "\$pkgdir/usr/lib/modules/\$kver/kernel/drivers/video/"
  done
  install -d "\$pkgdir/usr/share/doc/nvidia-470xx-prebuilt"
  ls /home/builder/stage > "\$pkgdir/usr/share/doc/nvidia-470xx-prebuilt/kernels"
}
EOF

chown -R builder:builder /home/builder/prebuilt
su - builder -c 'cd /home/builder/prebuilt && makepkg -A --noconfirm --nodeps'
cp /home/builder/prebuilt/*.pkg.tar.zst /out/

echo "==> Build artifacts:"
ls -lh /out
