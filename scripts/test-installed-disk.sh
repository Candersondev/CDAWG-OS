#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output
tmp=$(mktemp -d "$PWD/output/installed-test.XXXXXX")
loop=""
cleanup() {
    if [[ -n "$loop" ]]; then
        sudo losetup -d "$loop" || return
    fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
disk="$tmp/disk.raw"
root="$tmp/root"
mkdir -p "$root"
cp -a work/rootfs/. "$root/"
mkdir -p "$root/boot/grub"
cp work/iso/boot/vmlinuz "$root/boot/vmlinuz"
cat > "$root/boot/grub/grub.cfg" <<'EOF'
serial --unit=0 --speed=115200
terminal_output serial
set timeout=0
set default=0
menuentry 'CDAWG installed disk test' {
    linux /boot/vmlinuz console=ttyS0 root=/dev/vda1 rw init=/init cdawg.root=write
}
EOF
# Build an ext4 partition in a regular file, never a host block device.
truncate -s 1024M "$tmp/root.ext4"
mkfs.ext4 -F -d "$root" "$tmp/root.ext4"
truncate -s 1026M "$disk"
printf 'label: dos\nunit: sectors\n\nstart=2048, size=2097152, type=83, bootable\n' | sfdisk "$disk"
dd if="$tmp/root.ext4" of="$disk" bs=1M seek=1 conv=notrunc,sparse status=none
# Install GRUB into the disposable image using its BIOS setup utility.
mkdir -p "$tmp/grub"
cp /usr/lib/grub/i386-pc/boot.img "$tmp/grub/"
grub-mkimage -O i386-pc -o "$tmp/grub/core.img" -p '(hd0,msdos1)/boot/grub' biosdisk part_msdos ext2 normal linux serial terminal
loop=$(sudo losetup --find --show --partscan "$disk")
[[ "$loop" =~ ^/dev/loop[0-9]+$ ]]
test "$(sudo losetup -n -O BACK-FILE "$loop")" = "$disk"
printf '(hd0) %s\n' "$loop" > "$tmp/device.map"
sudo grub-bios-setup -d "$tmp/grub" -m "$tmp/device.map" "$loop"
sudo losetup -d "$loop"
loop=""
status=0
timeout 240 qemu-system-x86_64 -m 2048 -smp 2 \
    -drive "file=$disk,format=raw,if=virtio" -boot c \
    -display none -monitor none -serial file:output/installed-disk.log \
    -nic none -no-reboot || status=$?
cat output/installed-disk.log
test "$status" -eq 0
grep -Fq CDAWG_ROOT_WRITE_OK output/installed-disk.log
echo CDAWG_INSTALLED_DISK_OK
