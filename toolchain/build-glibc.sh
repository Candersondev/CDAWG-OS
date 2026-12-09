#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
VERSION=2.41
TARGET=x86_64-cdawg-linux-gnu
PREFIX="$ROOT/work/toolchain/cross"
SYSROOT="$ROOT/work/toolchain/sysroot"
ARCHIVE="glibc-$VERSION.tar.xz"
: "${GLIBC_SHA256:?Set independently authenticated glibc archive SHA256}"
[[ "$GLIBC_SHA256" =~ ^[a-fA-F0-9]{64}$ ]] || exit 2
export PATH="$PREFIX/bin:$PATH"
test -s "$SYSROOT/usr/include/linux/version.h"
command -v "$TARGET-gcc"
mkdir -p sources
if [[ ! -f sources/$ARCHIVE ]]; then
    curl --fail --location --retry 3 "https://ftp.gnu.org/gnu/glibc/$ARCHIVE" -o "sources/$ARCHIVE.part"
    mv "sources/$ARCHIVE.part" "sources/$ARCHIVE"
fi
printf '%s  %s\n' "$GLIBC_SHA256" "sources/$ARCHIVE" | sha256sum --check -
rm -rf "work/toolchain/glibc-$VERSION" work/toolchain/build-glibc
tar -xf "sources/$ARCHIVE" -C work/toolchain
mkdir -p work/toolchain/build-glibc
cd work/toolchain/build-glibc
BUILD=$(../glibc-$VERSION/scripts/config.guess)
CC="$TARGET-gcc" AR="$TARGET-ar" RANLIB="$TARGET-ranlib" \
    ../glibc-$VERSION/configure --prefix=/usr --host="$TARGET" --build="$BUILD" \
    --with-headers="$SYSROOT/usr/include" --disable-werror --enable-kernel=6.1
make -j"${JOBS:-$(nproc)}"
make install DESTDIR="$SYSROOT"
test -s "$SYSROOT/usr/include/stdio.h"
test -s "$SYSROOT/usr/include/features.h"
LIBC=$(find "$SYSROOT" -type f -name libc.so.6 -print -quit)
test -n "$LIBC"
"$TARGET-readelf" -h "$LIBC"
echo CDAWG_GLIBC_OK
