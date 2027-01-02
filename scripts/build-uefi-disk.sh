#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output
tmp=$(mktemp -d "$PWD/output/uefi-image.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
root="$tmp/root"
mkdir -p "$root"
cp -a work/rootfs/. "$root/"
mkdir -p "$root/boot/grub"
cp work/iso/boot/vmlinuz "$root/boot/vmlinuz"
fs_uuid=$(cat /proc/sys/kernel/random/uuid)
part_uuid=$(cat /proc/sys/kernel/random/uuid)
cat > "$tmp/grub.cfg" <<EOF
serial --unit=0 --speed=115200
terminal_output serial
set timeout=3
menuentry 'CDAWG OS Core experimental' {
    search --no-floppy --fs-uuid --set=root $fs_uuid
    linux /boot/vmlinuz console=tty0 console=ttyS0,115200 root=PARTUUID=$part_uuid rootwait rw init=/init
}
menuentry 'CDAWG OS disk validation' {
    search --no-floppy --fs-uuid --set=root $fs_uuid
    linux /boot/vmlinuz console=ttyS0 root=PARTUUID=$part_uuid rootwait rw init=/init cdawg.root=write
}
EOF
# Use a separate test configuration only for disposable CI images.
if [[ "${1:-}" == "--test" ]]; then
    printf '\nset default=1\nset timeout=0\n' >> "$tmp/grub.cfg"
fi
grub-mkstandalone --modules="part_gpt fat ext2 search search_fs_uuid linux serial terminal" -O x86_64-efi -o "$tmp/BOOTX64.EFI" "boot/grub/grub.cfg=$tmp/grub.cfg"
truncate -s 64M "$tmp/esp"
mkfs.vfat -F 32 "$tmp/esp"
mmd -i "$tmp/esp" ::/EFI ::/EFI/BOOT
mcopy -i "$tmp/esp" "$tmp/BOOTX64.EFI" ::/EFI/BOOT/BOOTX64.EFI
truncate -s 1024M "$tmp/root.ext4"
mkfs.ext4 -F -U "$fs_uuid" -d "$root" "$tmp/root.ext4"
disk="$tmp/disk.raw"
truncate -s 1092M "$disk"
printf 'label: gpt\nunit: sectors\n\nstart=2048, size=131072, type=U\nstart=133120, size=2097152, type=L, uuid=%s\n' "$part_uuid" | sfdisk "$disk"
dd if="$tmp/esp" of="$disk" bs=1M seek=1 conv=notrunc,sparse status=none
dd if="$tmp/root.ext4" of="$disk" bs=1M seek=65 conv=notrunc,sparse status=none
if [[ "${1:-}" == "--test" ]]; then
    mv "$disk" output/uefi-test.raw
else
    qemu-img convert -f raw -O qcow2 "$disk" output/CDAWG-OS-0.0.3-UEFI.qcow2
    sha256sum output/CDAWG-OS-0.0.3-UEFI.qcow2 > output/uefi-disk.sha256
fi
