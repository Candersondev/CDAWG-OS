#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source config/versions.conf
ROOT=$PWD
JOBS=${JOBS:-$(nproc)}
for cmd in gcc make curl xz bzip2 cpio gzip grub-mkrescue xorriso bison flex bc perl; do command -v "$cmd" >/dev/null || { echo "Missing dependency: $cmd"; exit 1; }; done
mkdir -p sources work output
rm -f output/CDAWG-OS-0.0.1-x86_64.iso
fetch() { local url=$1 file=$2; if [[ ! -f sources/$file ]]; then curl --fail --location --retry 3 "$url" -o "sources/$file.part"; mv "sources/$file.part" "sources/$file"; fi; }
fetch "https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$LINUX_VERSION.tar.xz" "linux-$LINUX_VERSION.tar.xz"
fetch "https://busybox.net/downloads/busybox-$BUSYBOX_VERSION.tar.bz2" "busybox-$BUSYBOX_VERSION.tar.bz2"
tar -xf "sources/linux-$LINUX_VERSION.tar.xz" -C work
tar -xf "sources/busybox-$BUSYBOX_VERSION.tar.bz2" -C work
K=$ROOT/work/linux-$LINUX_VERSION
B=$ROOT/work/busybox-$BUSYBOX_VERSION
R=$ROOT/work/rootfs
I=$ROOT/work/iso
rm -rf "$R" "$I"
mkdir -p "$R" "$I/boot/grub"
make -C "$K" ARCH=x86_64 defconfig
"$K/scripts/config" --file "$K/.config" -e BLK_DEV_INITRD -e RD_GZIP -e DEVTMPFS -e TMPFS -e SERIAL_8250 -e SERIAL_8250_CONSOLE -e EXT4_FS -e BTRFS_FS -e VIRTIO -e VIRTIO_PCI -e VIRTIO_BLK -e VIRTIO_NET -e NET -e INET -e UNIX -e CGROUPS -e NAMESPACES -e TMPFS_POSIX_ACL -e FHANDLE -e DEVTMPFS_MOUNT -d SYSTEM_TRUSTED_KEYS -d SYSTEM_REVOCATION_KEYS
make -C "$K" ARCH=x86_64 olddefconfig
make -C "$K" ARCH=x86_64 -j"$JOBS" bzImage
make -C "$B" defconfig
sed -i 's/^# CONFIG_STATIC is not set$/CONFIG_STATIC=y/' "$B/.config"
# Legacy CBQ traffic control is incompatible with modern host UAPI headers.
# Use iproute2 for traffic control in the permanent userspace.
sed -i -E 's/^CONFIG_TC=y$/# CONFIG_TC is not set/' "$B/.config"
grep -qx '# CONFIG_TC is not set' "$B/.config"
make -C "$B" -j"$JOBS"
make -C "$B" CONFIG_PREFIX="$R" install
mkdir -p "$R"/{dev,proc,sys,etc,run,tmp,root,mnt}
chmod 1777 "$R/tmp"
install -m 755 scripts/init "$R/init"
cp config/os-release "$R/etc/os-release"
printf 'cdawg\n' > "$R/etc/hostname"
(cd "$R"; find . -print0 | cpio --null -o --format=newc --owner=0:0 | gzip -9) > "$I/boot/initramfs.gz"
cp "$K/arch/x86/boot/bzImage" "$I/boot/vmlinuz"
cp config/grub.cfg "$I/boot/grub/grub.cfg"
grub-mkrescue -o "$ROOT/output/CDAWG-OS-0.0.1-x86_64.iso" "$I"
echo "ISO created in output/"
