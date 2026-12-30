#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
TARGET=x86_64-cdawg-linux-gnu
SYSROOT="$ROOT/work/toolchain/sysroot"
export PATH="$ROOT/work/toolchain/cross/bin:$PATH"
export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
export CC="$TARGET-gcc" CXX="$TARGET-g++" AR="$TARGET-ar" RANLIB="$TARGET-ranlib"
export JOBS="${JOBS:-$(nproc)}"
fetch_source() {
    local name=$1
    mkdir -p "$ROOT/work/toolchain/native-$name"
    cd "$ROOT/work/toolchain/native-$name"
    apt-get source --download-only "$name"
    local files=( *.dsc )
    test "${#files[@]}" -eq 1
    dpkg-source -x "${files[0]}" src
    cd src
}
build_autotools() {
    if [[ ! -f configure ]]; then autoreconf -fiv; fi
    ./configure --host="$TARGET" --prefix=/usr --libdir=/usr/lib "$@"
    make -j"$JOBS"
    make DESTDIR="$SYSROOT" install
}
fetch_source libseccomp
build_autotools --disable-static
fetch_source kmod
if [[ ! -f configure ]]; then
    gtkdocize --copy
    if [[ ! -f libkmod/docs/gtk-doc.make ]]; then
        install -m 644 /usr/share/gtk-doc/data/gtk-doc.make libkmod/docs/gtk-doc.make
    fi
    test -s libkmod/docs/gtk-doc.make
fi
build_autotools --disable-gtk-doc --disable-static --without-xz --without-zlib --without-zstd --without-openssl
fetch_source dbus
build_autotools --disable-static --disable-tests --disable-xml-docs --disable-doxygen-docs --disable-systemd --without-x --with-dbus-user=messagebus
fetch_source iproute2
# Avoid optional host libraries and build only the core networking tools.
make -j"$JOBS" CC="$CC" AR="$AR" PKG_CONFIG=pkg-config SUBDIRS="lib ip misc" HAVE_ELF=n HAVE_LIBBPF=n HAVE_MNL=n HAVE_SELINUX=n
install -d "$SYSROOT/usr/sbin"
install -m 755 ip/ip misc/ss "$SYSROOT/usr/sbin/"
fetch_source procps
build_autotools --disable-static --disable-nls --without-ncurses --disable-watch --disable-kill --disable-modern-top --without-systemd
LOADER="$SYSROOT/usr/lib/ld-linux-x86-64.so.2"
"$LOADER" --inhibit-cache --library-path "$SYSROOT/usr/lib" "$SYSROOT/usr/sbin/ip" -Version
"$LOADER" --inhibit-cache --library-path "$SYSROOT/usr/lib" "$SYSROOT/usr/sbin/ss" -Version
"$LOADER" --inhibit-cache --library-path "$SYSROOT/usr/lib" "$SYSROOT/usr/bin/ps" --version
for program in kmod dbus-daemon; do
    p="$SYSROOT/usr/bin/$program"
    if [[ ! -x "$p" ]]; then p="$SYSROOT/usr/sbin/$program"; fi
    test -x "$p" || { echo "Missing installed utility: $program"; exit 1; }
    "$LOADER" --inhibit-cache --library-path "$SYSROOT/usr/lib" "$p" --version
done
test -x "$SYSROOT/usr/bin/dbus-send"
for library in libseccomp libkmod libdbus-1; do
    test -e "$SYSROOT/usr/lib/$library.so"
done
echo CDAWG_SYSTEM_SERVICES_OK
