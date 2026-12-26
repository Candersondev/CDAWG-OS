#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
VERSION=2.41
TARGET=x86_64-cdawg-linux-gnu
PREFIX="$ROOT/work/toolchain/cross"
SYSROOT="$ROOT/work/toolchain/sysroot"
ARCHIVE="glibc-$VERSION.tar.xz"
# Published by crosstool-ng, packages/glibc/2.41/chksum
GLIBC_SHA256=a5a26b22f545d6b7d7b3dd828e11e428f24f4fac43c934fb071b6a7d0828e901
[[ "$GLIBC_SHA256" =~ ^[a-fA-F0-9]{64}$ ]] || exit 2
export PATH="$PREFIX/bin:$PATH"
test -s "$SYSROOT/usr/include/linux/version.h"
command -v "$TARGET-gcc"
make -C "$ROOT/work/toolchain/build-gcc" -j"${JOBS:-$(nproc)}" all-target-libgcc
make -C "$ROOT/work/toolchain/build-gcc" install-target-libgcc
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
# Bootstrap compiler has no target C++ runtime; prevent host C++ detection.
CC="$TARGET-gcc" CXX=no AR="$TARGET-ar" RANLIB="$TARGET-ranlib" \
    ../glibc-$VERSION/configure --prefix=/usr --host="$TARGET" --build="$BUILD" \
    --with-headers="$SYSROOT/usr/include" --disable-werror --disable-tests --enable-kernel=6.1 libc_cv_slibdir=/usr/lib
make -j"${JOBS:-$(nproc)}"
make install DESTDIR="$SYSROOT"
test -s "$SYSROOT/usr/include/stdio.h"
test -s "$SYSROOT/usr/include/features.h"
LIBC=$(find "$SYSROOT" -type f -name libc.so.6 -print -quit)
test -n "$LIBC"
"$TARGET-readelf" -h "$LIBC"
mkdir -p "$SYSROOT/lib64"
LOADER=$(find "$SYSROOT/usr/lib" -type f -name ld-linux-x86-64.so.2 -print -quit)
test -n "$LOADER"
ln -sfn ../usr/lib/ld-linux-x86-64.so.2 "$SYSROOT/lib64/ld-linux-x86-64.so.2"
printf '#include <stdio.h>\nint main(void) { puts("CDAWG_GLIBC_RUNTIME_OK"); return 0; }\n' > smoke.c
"$TARGET-gcc" --sysroot="$SYSROOT" -o smoke smoke.c
"$TARGET-readelf" -d smoke | grep 'libc.so.6'
"$LOADER" --inhibit-cache --library-path "$SYSROOT/usr/lib" ./smoke | grep -qx CDAWG_GLIBC_RUNTIME_OK
echo CDAWG_GLIBC_OK
