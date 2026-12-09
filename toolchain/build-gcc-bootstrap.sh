#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
VERSION=14.2.0
TARGET=x86_64-cdawg-linux-gnu
PREFIX="$ROOT/work/toolchain/cross"
SYSROOT="$ROOT/work/toolchain/sysroot"
ARCHIVE="gcc-$VERSION.tar.xz"
# Digest corroborated by Mozilla/Thunderbird toolchain manifests.
GCC_SHA256=a7b39bc69cbf9e25826c5a60ab26477001f7c08d85cec04bc0e29cabed6f3cc9
[[ "$GCC_SHA256" =~ ^[a-fA-F0-9]{64}$ ]] || exit 2
export PATH="$PREFIX/bin:$PATH"
command -v "$TARGET-as"
command -v "$TARGET-ld"
mkdir -p sources "$SYSROOT"
if [[ ! -f sources/$ARCHIVE ]]; then
    curl --fail --location --retry 3 "https://ftp.gnu.org/gnu/gcc/gcc-$VERSION/$ARCHIVE" -o "sources/$ARCHIVE.part"
    mv "sources/$ARCHIVE.part" "sources/$ARCHIVE"
fi
printf '%s  %s\n' "$GCC_SHA256" "sources/$ARCHIVE" | sha256sum --check -
rm -rf "work/toolchain/gcc-$VERSION" work/toolchain/build-gcc
tar -xf "sources/$ARCHIVE" -C work/toolchain
mkdir -p work/toolchain/build-gcc
cd work/toolchain/build-gcc
../gcc-$VERSION/configure --target="$TARGET" --prefix="$PREFIX" --with-sysroot="$SYSROOT" --without-headers --with-newlib --enable-languages=c --disable-shared --disable-threads --disable-multilib --disable-nls --disable-libssp --disable-libquadmath --disable-libatomic --disable-libgomp --disable-libsanitizer
make -j"${JOBS:-$(nproc)}" all-gcc
make install-gcc
"$TARGET-gcc" -dumpmachine | grep -qx "$TARGET"
cat > smoke.c <<'EOF'
void _start(void) {
    __asm__ volatile ("syscall" : : "a"(60L), "D"(0L) : "rcx", "r11", "memory");
    __builtin_unreachable();
}
EOF
"$TARGET-gcc" -ffreestanding -fno-stack-protector -fno-pie -nostdlib -static -no-pie -o smoke smoke.c
"$TARGET-readelf" -h smoke
./smoke
echo CDAWG_GCC_BOOTSTRAP_OK
