#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
SYSROOT="$ROOT/work/toolchain/sysroot"
TARGET=x86_64-cdawg-linux-gnu
export PATH="$ROOT/work/toolchain/cross/bin:$PATH"
export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
# Build the target password hashing library before configuring systemd.
mkdir -p "$ROOT/work/toolchain/native-libxcrypt"
(
    cd "$ROOT/work/toolchain/native-libxcrypt"
    apt-get source --download-only libxcrypt
    files=( *.dsc )
    test "${#files[@]}" -eq 1
    dpkg-source -x "${files[0]}" src
    cd src
    if [[ ! -f configure ]]; then autoreconf -fiv; fi
    CC="$TARGET-gcc" AR="$TARGET-ar" RANLIB="$TARGET-ranlib" \
        ./configure --host="$TARGET" --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"${JOBS:-$(nproc)}"
    make DESTDIR="$SYSROOT" install
)
test -f "$SYSROOT/usr/include/crypt.h"
test -e "$SYSROOT/usr/lib/libcrypt.so"
echo CDAWG_LIBXCRYPT_OK
mkdir -p "$ROOT/work/toolchain/native-systemd"
cd "$ROOT/work/toolchain/native-systemd"
apt-get source --download-only systemd
files=( *.dsc )
test "${#files[@]}" -eq 1
dpkg-source -x "${files[0]}" src
# Backfill filesystem names introduced after systemd's source release.
# Keep the upstream unknown-filesystem validation enabled.
table=src/src/basic/filesystems-gperf.gperf
test -f "$table"
if ! grep -q BCACHEFS_SUPER_MAGIC "$table"; then
    sed -i '/^btrfs,/i bcachefs,        {BCACHEFS_SUPER_MAGIC}' "$table"
fi
if ! grep -q PID_FS_MAGIC "$table"; then
    sed -i '/^pipefs,/i pidfs,           {PID_FS_MAGIC}' "$table"
fi
grep -q BCACHEFS_SUPER_MAGIC "$table"
grep -q PID_FS_MAGIC "$table"
cat > cross.ini <<EOF
[binaries]
c = '$TARGET-gcc'
cpp = '$TARGET-g++'
ar = '$TARGET-ar'
strip = '$TARGET-strip'
pkg-config = 'pkg-config'
[host_machine]
system = 'linux'
cpu_family = 'x86_64'
cpu = 'x86_64'
endian = 'little'
[properties]
sys_root = '$SYSROOT'
pkg_config_libdir = ['$SYSROOT/usr/lib/pkgconfig', '$SYSROOT/usr/share/pkgconfig']
needs_exe_wrapper = true
EOF
meson setup build src --cross-file cross.ini --prefix=/usr --libdir=lib --buildtype=release \
    -Dmode=release -Dtests=false -Dman=false -Dhtml=false \
    -Dpam=false -Dselinux=false -Dapparmor=false -Daudit=false \
    -Dopenssl=false -Dgnutls=false -Dlibcryptsetup=false \
    -Dlibidn2=false -Dlibcurl=false -Dlibfido2=false \
    -Dseccomp=true -Dkmod=true -Dblkid=true \
    -Ddefault-hierarchy=unified
meson compile -C build
DESTDIR="$SYSROOT" meson install -C build
test -x "$SYSROOT/usr/lib/systemd/systemd"
test -x "$SYSROOT/usr/bin/systemctl"
test -x "$SYSROOT/usr/bin/udevadm"
echo CDAWG_SYSTEMD_BUILD_OK
