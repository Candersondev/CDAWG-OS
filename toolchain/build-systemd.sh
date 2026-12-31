#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
SYSROOT="$ROOT/work/toolchain/sysroot"
TARGET=x86_64-cdawg-linux-gnu
export PATH="$ROOT/work/toolchain/cross/bin:$PATH"
export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
mkdir -p "$ROOT/work/toolchain/native-systemd"
cd "$ROOT/work/toolchain/native-systemd"
apt-get source --download-only systemd
files=( *.dsc )
test "${#files[@]}" -eq 1
dpkg-source -x "${files[0]}" src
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
