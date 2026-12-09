#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
source config/versions.conf
ARCHIVE="linux-$LINUX_VERSION.tar.xz"
SYSROOT="$ROOT/work/toolchain/sysroot"
: "${LINUX_SHA256:?Set independently authenticated Linux archive SHA256}"
mkdir -p sources work/toolchain "$SYSROOT/usr"
if [[ ! -f sources/$ARCHIVE ]]; then
    curl --fail --location --retry 3 "https://cdn.kernel.org/pub/linux/kernel/v6.x/$ARCHIVE" -o "sources/$ARCHIVE.part"
    mv "sources/$ARCHIVE.part" "sources/$ARCHIVE"
fi
printf '%s  %s\n' "$LINUX_SHA256" "sources/$ARCHIVE" | sha256sum --check -
rm -rf "work/toolchain/linux-$LINUX_VERSION"
tar -xf "sources/$ARCHIVE" -C work/toolchain
make -C "work/toolchain/linux-$LINUX_VERSION" ARCH=x86 INSTALL_HDR_PATH="$SYSROOT/usr" headers_install
test -s "$SYSROOT/usr/include/linux/version.h"
test -s "$SYSROOT/usr/include/asm/unistd_64.h"
CC="$ROOT/work/toolchain/cross/bin/x86_64-cdawg-linux-gnu-gcc"
printf '#include <linux/types.h>\n#include <asm/unistd.h>\nint syscall_number = __NR_write;\n' | "$CC" --sysroot="$SYSROOT" -ffreestanding -x c -c -o "$ROOT/work/toolchain/headers-smoke.o" -
echo CDAWG_LINUX_HEADERS_OK
