#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output
disk=$(mktemp "$PWD/output/core-disk.XXXXXX")
trap 'rm -f "$disk"' EXIT
truncate -s 128M "$disk"
mkfs.ext4 -F "$disk"
for mode in write read; do
    log="output/persistence-$mode.log"
    status=0
    timeout 180 qemu-system-x86_64 -m 2048 -smp 2 -kernel work/iso/boot/vmlinuz -initrd work/iso/boot/initramfs.gz -append "console=ttyS0 cdawg.test=$mode" -drive "file=$disk,format=raw,if=virtio" -display none -monitor none -serial "file:$log" -nic none -no-reboot || status=$?
    cat "$log"
    test "$status" -eq 0
    grep -Fq "CDAWG_PERSISTENCE_${mode^^}_OK" "$log"
done
