#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
exec qemu-system-x86_64 -m 2048 -smp 2 -cdrom output/CDAWG-OS-0.0.1-x86_64.iso -boot d -serial stdio -nic none
