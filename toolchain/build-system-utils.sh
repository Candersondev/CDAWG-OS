#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
TARGET=x86_64-cdawg-linux-gnu
SYSROOT="$ROOT/work/toolchain/sysroot"
export PATH="$ROOT/work/toolchain/cross/bin:$PATH"
export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
mkdir -p sources
# Bootstrap the GNU release keyring from the official HTTPS distribution site.
KEYRING="$ROOT/sources/gnu-keyring.gpg"
curl --proto '=https' --proto-redir '=https' -fL --retry 3 https://ftp.gnu.org/gnu/gnu-keyring.gpg -o "$KEYRING"
test -s "$KEYRING"
build_gnu() {
    local name=$1 version=$2
    shift 2
    local archive="$name-$version.tar.xz"
    local url="https://ftp.gnu.org/gnu/$name/$archive"
    curl -fL --retry 3 "$url" -o "$ROOT/sources/$archive"
    curl -fL --retry 3 "$url.sig" -o "$ROOT/sources/$archive.sig"
    gpgv --keyring "$KEYRING" "$ROOT/sources/$archive.sig" "$ROOT/sources/$archive"
    rm -rf "$ROOT/work/toolchain/$name-$version" "$ROOT/work/toolchain/build-$name"
    tar -xf "$ROOT/sources/$archive" -C "$ROOT/work/toolchain"
    mkdir -p "$ROOT/work/toolchain/build-$name"
    (
        cd "$ROOT/work/toolchain/build-$name"
        CC="$TARGET-gcc" AR="$TARGET-ar" RANLIB="$TARGET-ranlib" \
            "../$name-$version/configure" --host="$TARGET" --prefix=/usr --disable-nls "$@"
        make -j"${JOBS:-$(nproc)}"
        make DESTDIR="$SYSROOT" install
    )
}
build_gnu findutils 4.10.0
build_gnu grep 3.11 --disable-perl-regexp
build_gnu sed 4.9
build_gnu gawk 5.3.1 --without-readline --without-mpfr
build_gnu diffutils 3.10
build_gnu tar 1.35
LOADER="$SYSROOT/usr/lib/ld-linux-x86-64.so.2"
for program in find grep sed gawk diff tar; do
    "$LOADER" --inhibit-cache --library-path "$SYSROOT/usr/lib" "$SYSROOT/usr/bin/$program" --version
done
echo CDAWG_SYSTEM_UTILS_OK
