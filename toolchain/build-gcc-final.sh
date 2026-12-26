#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
VERSION=14.2.0
TARGET=x86_64-cdawg-linux-gnu
PREFIX="$ROOT/work/toolchain/cross"
SYSROOT="$ROOT/work/toolchain/sysroot"
export PATH="$PREFIX/bin:$PATH"
test -s "$SYSROOT/usr/include/stdio.h"
test -f "$SYSROOT/usr/lib/ld-linux-x86-64.so.2"
# Reuse the source tree verified by the bootstrap stage in this CI job.
test -x "work/toolchain/gcc-$VERSION/configure"
rm -rf work/toolchain/build-gcc-final
mkdir -p work/toolchain/build-gcc-final
cd work/toolchain/build-gcc-final
../gcc-$VERSION/configure --target="$TARGET" --prefix="$PREFIX" \
    --with-sysroot="$SYSROOT" --enable-languages=c,c++ --enable-shared \
    --enable-threads=posix --disable-multilib --disable-nls \
    --disable-libsanitizer --disable-libquadmath --disable-libgomp
make -j"${JOBS:-$(nproc)}"
make install
"$TARGET-g++" -dumpmachine | grep -qx "$TARGET"
for lib in libgcc_s.so.1 libstdc++.so.6; do
    path=$("$TARGET-g++" -print-file-name="$lib")
    test -f "$path"
    cp -L "$path" "$SYSROOT/usr/lib/$lib"
done
cat > smoke.cpp <<'EOF'
#include <iostream>
#include <vector>
#include <stdexcept>
int main() {
    try {
        std::vector<int> values{1,2,3};
        if (values.at(2) == 3) throw std::runtime_error("ok");
    } catch (const std::runtime_error&) {
        std::cout << "CDAWG_CPP_RUNTIME_OK" << std::endl;
        return 0;
    }
    return 1;
}
EOF
"$TARGET-g++" --sysroot="$SYSROOT" -std=c++17 -o smoke-cpp smoke.cpp
"$TARGET-readelf" -d smoke-cpp | grep 'libstdc++.so.6'
"$SYSROOT/usr/lib/ld-linux-x86-64.so.2" --inhibit-cache --library-path "$SYSROOT/usr/lib" ./smoke-cpp | grep -qx CDAWG_CPP_RUNTIME_OK
echo CDAWG_GCC_FINAL_OK
