#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output
mode=${1:-bios}
iso=${2:-output/CDAWG-OS-0.0.1-x86_64.iso}
marker=${3:-CDAWG_BOOT_OK}
test -s "$iso"
firmware=()
case "$mode" in
    bios) ;;
    uefi)
        code=/usr/share/OVMF/OVMF_CODE_4M.fd
        vars=/usr/share/OVMF/OVMF_VARS_4M.fd
        test -r "$code" && test -r "$vars"
        cp "$vars" output/OVMF_VARS.fd
        firmware=(-drive "if=pflash,format=raw,readonly=on,file=$code" -drive "if=pflash,format=raw,file=output/OVMF_VARS.fd")
        ;;
    *) echo "Unknown boot mode: $mode" >&2; exit 2 ;;
esac
log=output/boot-$mode.log
: > "$log"
qemu-system-x86_64 "${firmware[@]}" -m 2048 -smp 2 -cdrom "$iso" -boot d -display none -monitor none -serial "file:$log" -nic none -no-reboot &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true' EXIT
for ((i=0;i<180;i++)); do
    if grep -Fq "$marker" "$log"; then
        cat "$log"
        exit 0
    fi
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
done
cat "$log"
echo "Boot verification failed" >&2
exit 1
