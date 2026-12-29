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
export CXX="$TARGET-g++"
export JOBS="${JOBS:-$(nproc)}"
# APT authenticates source indexes and verifies archive hashes.
# Only source packages are downloaded; no Ubuntu target binaries are installed.
fetch_source() {
    local name=$1
    mkdir -p "$ROOT/work/toolchain/native-$name"
    cd "$ROOT/work/toolchain/native-$name"
    apt-get source --download-only "$name" >&2
    local files=( *.dsc )
    test "${#files[@]}" -eq 1
    dpkg-source -x "${files[0]}" src >&2
    cd src
}
fetch_source expat
if [[ ! -f configure && -d expat ]]; then cd expat; fi
if [[ ! -f configure ]]; then bash ./buildconf.sh; fi
./configure --host="$TARGET" --prefix=/usr --without-docbook --without-xmlwf --without-tests --without-examples
make -j"$JOBS"
make DESTDIR="$SYSROOT" install
fetch_source libcap2
make -j"$JOBS" CC="$CC" AR="$AR" RANLIB="$RANLIB" BUILD_CC=gcc PAM_CAP=no GOLANG=no lib=lib prefix=/usr
make DESTDIR="$SYSROOT" CC="$CC" BUILD_CC=gcc PAM_CAP=no GOLANG=no lib=lib prefix=/usr install
fetch_source util-linux
if [[ ! -f configure ]]; then autoreconf -fiv; fi
./configure --host="$TARGET" --prefix=/usr --libdir=/usr/lib --bindir=/usr/bin --sbindir=/usr/sbin --disable-nls --without-ncurses --disable-login --disable-su --disable-runuser --disable-chfn-chsh --without-systemd --without-udev --without-selinux --without-audit --without-python --enable-libblkid --enable-libmount --enable-libuuid --enable-libsmartcols --disable-makeinstall-chown --disable-makeinstall-setuid --enable-mount --enable-blkid
make -j"$JOBS"
make DESTDIR="$SYSROOT" install
LOADER="$SYSROOT/usr/lib/ld-linux-x86-64.so.2"
for program in mount findmnt lsblk blkid; do
    p="$SYSROOT/usr/bin/$program"
    if [[ ! -x "$p" ]]; then p="$SYSROOT/usr/sbin/$program"; fi
    test -x "$p" || { echo "Missing installed utility: $program" >&2; exit 1; }
    "$LOADER" --inhibit-cache --library-path "$SYSROOT/usr/lib" "$p" --version
done
for library in libexpat libcap libblkid libmount libuuid libsmartcols; do
    test -e "$SYSROOT/usr/lib/$library.so"
done
echo CDAWG_SYSTEM_LIBRARIES_OK
