#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
TARGET=x86_64-cdawg-linux-gnu
SYSROOT="$ROOT/work/toolchain/sysroot"
export PATH="$ROOT/work/toolchain/cross/bin:$PATH"
# Buildroot bash.hash, commit b7882d024ae484c52473955fbbcbf3b5f0717c2f
BASH_SHA256=9599b22ecd1d5787ad7d3b7bf0c59f312b3396d1e281175dd1f8a4014da621ff
# GNU coreutils 9.6 release announcement
COREUTILS_SHA256=7a0124327b398fd9eb1a6abde583389821422c744ffa10734b24f557610d3283
mkdir -p sources
build_package() {
    local name=$1 version=$2 digest=$3
    shift 3
    local archive="$name-$version.tar.gz"
    if [[ "$name" == coreutils ]]; then archive="$name-$version.tar.xz"; fi
    [[ "$digest" =~ ^[a-fA-F0-9]{64}$ ]]
    if [[ ! -f "$ROOT/sources/$archive" ]]; then
        curl --fail --location --retry 3 "https://ftp.gnu.org/gnu/$name/$archive" -o "$ROOT/sources/$archive.part"
        mv "$ROOT/sources/$archive.part" "$ROOT/sources/$archive"
    fi
    printf '%s  %s\n' "$digest" "$ROOT/sources/$archive" | sha256sum --check -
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
build_package bash 5.2.37 "$BASH_SHA256" --without-bash-malloc --disable-readline
build_package coreutils 9.6 "$COREUTILS_SHA256" --without-gmp --without-selinux --without-libcap --disable-acl
LOADER="$SYSROOT/usr/lib/ld-linux-x86-64.so.2"
run_target() { "$LOADER" --inhibit-cache --library-path "$SYSROOT/usr/lib" "$@"; }
run_target "$SYSROOT/usr/bin/bash" --noprofile --norc -c '[[ $((2+3)) == 5 ]] && printf "CDAWG_BASH_OK\n"' | grep -qx CDAWG_BASH_OK
run_target "$SYSROOT/usr/bin/ls" --version
run_target "$SYSROOT/usr/bin/printf" '%s\n' CDAWG_COREUTILS_OK | grep -qx CDAWG_COREUTILS_OK
echo CDAWG_USERSPACE_OK
