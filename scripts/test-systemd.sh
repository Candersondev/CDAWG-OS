#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output
disk=$(mktemp "$PWD/output/systemd-disk.XXXXXX")
trap 'rm -f "$disk"' EXIT
truncate -s 1024M "$disk"
mkfs.ext4 -F -d work/rootfs "$disk"
status=0
timeout 240 qemu-system-x86_64 -m 2048 -smp 2 \
    -kernel work/iso/boot/vmlinuz \
    -append "console=ttyS0 root=/dev/vda rw init=/usr/lib/systemd/systemd systemd.unit=cdawg-systemd-test.service systemd.log_target=console systemd.show_status=1" \
    -drive "file=$disk,format=raw,if=virtio" -display none -monitor none \
    -serial file:output/systemd-boot.log -nic none -no-reboot || status=$?
cat output/systemd-boot.log
test "$status" -eq 0
grep -Fq CDAWG_SYSTEMD_BOOT_OK output/systemd-boot.log

grep -Fxq CDAWG_AUTH_RUNTIME_OK output/systemd-boot.log || grep -Fq CDAWG_AUTH_RUNTIME_OK output/systemd-boot.log
