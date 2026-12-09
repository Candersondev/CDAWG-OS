#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output
log=output/boot.log
: > "$log"
qemu-system-x86_64 -m 2048 -smp 2 -cdrom output/CDAWG-OS-0.0.1-x86_64.iso -boot d -display none -monitor none -serial "file:$log" -nic none -no-reboot &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true' EXIT
for ((i=0;i<180;i++)); do
    if grep -Fq 'CDAWG_BOOT_OK' "$log"; then
        cat "$log"
        exit 0
    fi
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
done
cat "$log"
echo "Boot verification failed" >&2
exit 1
