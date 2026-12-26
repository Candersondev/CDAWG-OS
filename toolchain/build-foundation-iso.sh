#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
S="$ROOT/work/toolchain/sysroot"
R="$ROOT/work/rootfs"
I="$ROOT/work/iso"
# Build the existing kernel and static rescue environment first.
bash build.sh
test -x "$S/usr/bin/bash"
test -x "$S/usr/bin/ls"
mkdir -p "$R/usr/lib" "$R/usr/bin" "$R/lib64"
# Remove BusyBox applet links before copying GNU executables.
for p in "$S/usr/bin/"*; do
    [[ -f "$p" && -x "$p" ]] || continue
    name=${p##*/}
    rm -f "$R/usr/bin/$name" "$R/bin/$name"
    cp -L "$p" "$R/usr/bin/$name"
done
cp -a "$S/usr/lib/"*.so* "$R/usr/lib/"
ln -sfn ../usr/lib/ld-linux-x86-64.so.2 "$R/lib64/ld-linux-x86-64.so.2"
ln -sfn ../usr/bin/bash "$R/bin/bash"
# Preserve BusyBox as a rescue shell and for mounting filesystems.
cat > "$R/init" <<'EOF'
#!/bin/busybox sh
set -e
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export HOME=/root TERM=linux
/bin/busybox mount -t devtmpfs devtmpfs /dev
/bin/busybox mount -t proc proc /proc
/bin/busybox mount -t sysfs sysfs /sys
/bin/busybox mount -t tmpfs tmpfs /run
/bin/busybox hostname cdawg
/usr/bin/bash --noprofile --norc -c '[[ $((2+3)) == 5 ]]'
/usr/bin/ls --version
/usr/bin/printf '%s\n' CDAWG_FOUNDATION_BOOT_OK
while true; do
    /bin/busybox setsid /bin/busybox cttyhack /bin/bash --noprofile --norc -i || true
    /bin/busybox sleep 1
done
EOF
chmod 755 "$R/init"
printf 'NAME="CDAWG OS"\nVERSION="0.0.2 Foundation"\nID=cdawg\nVERSION_ID=0.0.2\nPRETTY_NAME="CDAWG OS 0.0.2 Foundation"\n' > "$R/etc/os-release"
printf 'root:x:0:0:root:/root:/bin/bash\n' > "$R/etc/passwd"
printf 'root:x:0:\n' > "$R/etc/group"
sed -i 's/0\.0\.1/0.0.2/g; s/Genesis/Foundation/g' "$I/boot/grub/grub.cfg"
(cd "$R"; find . -print0 | cpio --null -o --format=newc --owner=0:0 | gzip -9) > "$I/boot/initramfs.gz"
grub-mkrescue -o "$ROOT/output/CDAWG-OS-0.0.2-x86_64.iso" "$I"
sha256sum output/CDAWG-OS-0.0.2-x86_64.iso > output/foundation.sha256
