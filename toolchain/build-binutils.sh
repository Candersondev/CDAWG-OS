#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
VERSION=2.44
TARGET=x86_64-cdawg-linux-gnu
PREFIX="$ROOT/work/toolchain/cross"
SYSROOT="$ROOT/work/toolchain/sysroot"
ARCHIVE="binutils-$VERSION.tar.xz"
# SHA-512 published in Buildroot's binutils.hash, sourced from GNU release checksums.
BINUTILS_SHA512=b85d3bbc0e334cf67a96219d3c7c65fbf3e832b2c98a7417bf131f3645a0307057ec81cd2b29ff2563cec53e3d42f73e2c60cc5708e80d4a730efdcc6ae14ad7
mkdir -p sources "$PREFIX" "$SYSROOT" work/toolchain/build-binutils
if [[ ! -f sources/$ARCHIVE ]]; then
    curl --fail --location --retry 3 "https://ftp.gnu.org/gnu/binutils/$ARCHIVE" -o "sources/$ARCHIVE.part"
    mv "sources/$ARCHIVE.part" "sources/$ARCHIVE"
fi
printf '%s  %s\n' "$BINUTILS_SHA512" "sources/$ARCHIVE" | sha512sum --check -
rm -rf "work/toolchain/binutils-$VERSION" work/toolchain/build-binutils
tar -xf "sources/$ARCHIVE" -C work/toolchain
mkdir -p work/toolchain/build-binutils
cd work/toolchain/build-binutils
../binutils-$VERSION/configure --target="$TARGET" --prefix="$PREFIX" --with-sysroot="$SYSROOT" --disable-nls --disable-werror --disable-multilib
make -j"${JOBS:-$(nproc)}"
make install
"$PREFIX/bin/$TARGET-as" --version
"$PREFIX/bin/$TARGET-ld" --version
printf '.text\n.globl _start\n_start:\n mov $60, %%rax\n xor %%rdi, %%rdi\n syscall\n' > smoke.s
"$PREFIX/bin/$TARGET-as" -o smoke.o smoke.s
"$PREFIX/bin/$TARGET-ld" -o smoke smoke.o
"$PREFIX/bin/$TARGET-readelf" -h smoke
./smoke
echo CDAWG_BINUTILS_OK
