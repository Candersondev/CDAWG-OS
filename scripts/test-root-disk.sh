#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output
disk=$(mktemp "$PWD/output/root-disk.XXXXXX")
trap 'rm -f "$disk"' EXIT
truncate -s 512M "$disk"
mkfs.ext4 -F -d work/rootfs "$disk"
for mode in write read; do
    log="output/root-disk-$mode.log"
    status=0
    timeout 180 qemu-system-x86_64 -m 2048 -smp 2 -kernel work/iso/boot/vmlinuz -append "console=ttyS0 root=/dev/vda rw init=/init cdawg.root=$mode" -drive "file=$disk,format=raw,if=virtio" -display none -monitor none -serial "file:$log" -nic none -no-reboot || status=$?
    cat "$log"
    test "$status" -eq 0
    grep -Fq "CDAWG_ROOT_${mode^^}_OK" "$log"
done
