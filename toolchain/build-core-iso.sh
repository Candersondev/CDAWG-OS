#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
S="$ROOT/work/toolchain/sysroot"
R="$ROOT/work/rootfs"
I="$ROOT/work/iso"
# Build the existing kernel and static rescue environment first.
bash build.sh
test -x "$S/usr/bin/bash"
test -x "$S/usr/bin/ls"
mkdir -p "$R/usr/lib" "$R/usr/bin" "$R/lib64"
# Remove BusyBox applet links before copying GNU executables.
for p in "$S/usr/bin/"*; do
    [[ -f "$p" && -x "$p" ]] || continue
    name=${p##*/}
    rm -f "$R/usr/bin/$name" "$R/bin/$name"
    cp -L "$p" "$R/usr/bin/$name"
done
cp -a "$S/usr/lib/"*.so* "$R/usr/lib/"
mkdir -p "$R/usr/sbin"
if [[ -d "$S/usr/sbin" ]]; then
    for p in "$S/usr/sbin/"*; do
        [[ -f "$p" && -x "$p" ]] || continue
        name=${p##*/}
        rm -f "$R/usr/sbin/$name" "$R/sbin/$name"
        cp -L "$p" "$R/usr/sbin/$name"
    done
fi
if [[ -d "$S/usr/libexec" ]]; then
    mkdir -p "$R/usr/libexec"
    cp -a "$S/usr/libexec/." "$R/usr/libexec/"
fi
ln -sfn ../usr/lib/ld-linux-x86-64.so.2 "$R/lib64/ld-linux-x86-64.so.2"
# Preserve GNU binaries when migrating BusyBox applets.
for dir in bin sbin lib; do
    mkdir -p "$R/usr/$dir"
    if [[ -d "$R/$dir" && ! -L "$R/$dir" ]]; then
        cp -an "$R/$dir/." "$R/usr/$dir/"
        rm -rf "$R/$dir"
    fi
    ln -sfn "usr/$dir" "$R/$dir"
done
# BusyBox applet links may reference the old /bin path, which remains valid.
test -x "$R/usr/bin/busybox"
"$R/usr/bin/busybox" sh -c 'echo CDAWG_RESCUE_SHELL_OK' | grep -qx CDAWG_RESCUE_SHELL_OK
mkdir -p "$R/var/lib/cdawg" "$R/var/log" "$R/var/cache" "$R/home" "$R/boot" "$R/opt" "$R/srv" "$R/etc"
ln -sfn ../run "$R/var/run"
ln -sfn ../run/lock "$R/var/lock"
chmod 700 "$R/root"
# Preserve BusyBox as a rescue shell and for mounting filesystems.
install -m 755 scripts/core-init "$R/init"
chmod 755 "$R/init"
ln -sfn ../../init "$R/usr/sbin/init"
install -m 755 scripts/udhcpc.script "$R/etc/udhcpc.script"
printf 'NAME="CDAWG OS"\nVERSION="0.0.3 Core"\nID=cdawg\nVERSION_ID=0.0.3\nPRETTY_NAME="CDAWG OS 0.0.3 Core"\n' > "$R/etc/os-release"
printf 'root:x:0:0:root:/root:/bin/bash\n' > "$R/etc/passwd"
printf 'root:x:0:\n' > "$R/etc/group"
# Include D-Bus runtime configuration without importing host configuration.
for dir in etc/dbus-1 usr/share/dbus-1; do
    if [[ -d "$S/$dir" ]]; then
        mkdir -p "$R/$dir"
        cp -a "$S/$dir/." "$R/$dir/"
    fi
done
printf 'messagebus:x:81:81:D-Bus:/nonexistent:/bin/false\n' >> "$R/etc/passwd"
printf 'messagebus:x:81:\n' >> "$R/etc/group"
mkdir -p "$R/var/lib/dbus"
# Stage PAM modules and use an explicit, fail-closed local authentication policy.
mkdir -p "$R/usr/lib/security" "$R/etc/pam.d" "$R/etc/default"
cp -a "$S/usr/lib/security/." "$R/usr/lib/security/"
test -f "$R/usr/lib/security/pam_unix.so"
printf 'root:!:19000:0:99999:7:::\nmessagebus:!:19000:0:99999:7:::\n' > "$R/etc/shadow"
chmod 600 "$R/etc/shadow"
printf 'root:!::\nmessagebus:!::\n' > "$R/etc/gshadow"
chmod 600 "$R/etc/gshadow"
printf 'passwd: files\ngroup: files\nshadow: files\nhosts: files dns\n' > "$R/etc/nsswitch.conf"
printf 'ENCRYPT_METHOD SHA512\nUID_MIN 1000\nGID_MIN 1000\n' > "$R/etc/login.defs"
for service in login su passwd chpasswd; do
    printf 'auth required pam_unix.so\naccount required pam_unix.so\npassword required pam_unix.so sha512 shadow\nsession required pam_unix.so\n' > "$R/etc/pam.d/$service"
done
printf 'auth required pam_deny.so\naccount required pam_deny.so\npassword required pam_deny.so\nsession required pam_deny.so\n' > "$R/etc/pam.d/other"
test -x "$R/usr/sbin/useradd"
test -x "$R/usr/bin/passwd"
# Stage systemd runtime files, not development headers or host configuration.
for dir in usr/lib/systemd usr/lib/udev usr/lib/sysusers.d usr/lib/tmpfiles.d usr/lib/sysctl.d usr/lib/modules-load.d etc/systemd etc/udev; do
    if [[ -d "$S/$dir" ]]; then
        mkdir -p "$R/$dir"
        cp -a "$S/$dir/." "$R/$dir/"
    fi
done
test -x "$R/usr/lib/systemd/systemd"
test -x "$R/usr/bin/systemctl"
test -x "$R/usr/bin/udevadm"
mkdir -p "$R/etc/systemd/system" "$R/var/lib/systemd" "$R/run" "$R/var/tmp"
chmod 1777 "$R/var/tmp"
touch "$R/etc/machine-id" "$R/etc/fstab"
# Keep the rescue init as the default; the disk test selects systemd explicitly.
install -m 644 config/cdawg-systemd-test.service "$R/etc/systemd/system/cdawg-systemd-test.service"
install -m 644 config/cdawg-dbus.service "$R/etc/systemd/system/cdawg-dbus.service"
mkdir -p "$R/etc/systemd/system/multi-user.target.wants"
ln -sfn ../cdawg-dbus.service "$R/etc/systemd/system/multi-user.target.wants/cdawg-dbus.service"
ln -sfn /usr/lib/systemd/system/multi-user.target "$R/etc/systemd/system/default.target"
sed -i 's/0\.0\.1/0.0.3/g; s/Genesis/Core/g' "$I/boot/grub/grub.cfg"
(cd "$R"; find . -print0 | cpio --null -o --format=newc --owner=0:0 | gzip -9) > "$I/boot/initramfs.gz"
grub-mkrescue -o "$ROOT/output/CDAWG-OS-0.0.3-x86_64.iso" "$I"
sha256sum output/CDAWG-OS-0.0.3-x86_64.iso > output/core.sha256
