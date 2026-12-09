#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
VERSION=2.44
TARGET=x86_64-cdawg-linux-gnu
PREFIX="$ROOT/work/toolchain/cross"
SYSROOT="$ROOT/work/toolchain/sysroot"
ARCHIVE="binutils-$VERSION.tar.xz"
# Require a digest independently authenticated against upstream before building.
: "${BINUTILS_SHA256:?Set independently verified GNU binutils 2.44 SHA256}"
[[ "$BINUTILS_SHA256" =~ ^[a-fA-F0-9]{64}$ ]] || exit 2
mkdir -p sources "$PREFIX" "$SYSROOT" work/toolchain/build-binutils
if [[ ! -f sources/$ARCHIVE ]]; then
    curl --fail --location --retry 3 "https://ftp.gnu.org/gnu/binutils/$ARCHIVE" -o "sources/$ARCHIVE.part"
    mv "sources/$ARCHIVE.part" "sources/$ARCHIVE"
fi
printf '%s  %s\n' "$BINUTILS_SHA256" "sources/$ARCHIVE" | sha256sum --check -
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
