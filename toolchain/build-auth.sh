#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
TARGET=x86_64-cdawg-linux-gnu
SYSROOT="$ROOT/work/toolchain/sysroot"
export PATH="$ROOT/work/toolchain/cross/bin:$PATH"
export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
export CC="$TARGET-gcc" AR="$TARGET-ar" RANLIB="$TARGET-ranlib"
fetch_source() {
    mkdir -p "$ROOT/work/toolchain/native-$1"
    cd "$ROOT/work/toolchain/native-$1"
    apt-get source --download-only "$1"
    local files=( *.dsc )
    test "${#files[@]}" -eq 1
    dpkg-source -x "${files[0]}" src
    cd src
    if [[ ! -f configure ]]; then autoreconf -fiv; fi
}
fetch_source pam
./configure --host="$TARGET" --prefix=/usr --libdir=/usr/lib --disable-nls --disable-doc --disable-regenerate-docu --disable-audit --disable-selinux
make -j"${JOBS:-$(nproc)}"
make DESTDIR="$SYSROOT" install
fetch_source shadow
./configure --host="$TARGET" --prefix=/usr --libdir=/usr/lib --disable-nls --with-libpam --without-audit --without-selinux --without-acl --without-attr --without-libbsd --without-sssd
make -j"${JOBS:-$(nproc)}"
make DESTDIR="$SYSROOT" install
test -e "$SYSROOT/usr/lib/libpam.so"
test -x "$SYSROOT/usr/sbin/useradd"
test -x "$SYSROOT/usr/bin/passwd"
echo CDAWG_AUTH_BUILD_OK
