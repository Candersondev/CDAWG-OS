# CDAWG OS — Genesis
Experimental independent Linux live-system build scaffold. Ubuntu is only the build host; the kernel and BusyBox are compiled from upstream source. This is not yet a full GNU/Linux distribution or installer.

## Ubuntu build VM (x86-64)
```sh
sudo apt update
sudo apt install build-essential bc bison flex libssl-dev libelf-dev curl xz-utils bzip2 cpio gzip grub-common grub-pc-bin grub-efi-amd64-bin xorriso mtools qemu-system-x86 perl
chmod +x build.sh scripts/test.sh scripts/init
./build.sh
./scripts/test.sh
```
Build as an ordinary user. Expected result: GRUB boots Linux into a BusyBox root shell. Run `cat /etc/os-release`, `uname -a`, `ls /`, and `poweroff -f` in the guest. No persistent storage or network is configured. The QEMU test uses BIOS; UEFI requires a separate OVMF test. The ISO is live only, not installable.

## Limitations
Build scripts have been syntax-checked only; no compilation or boot verification has been performed. Source versions are historical bootstrap pins, not current security recommendations. Downloads are not cryptographically pinned or signature-verified yet. Do not deploy or expose to networks. Host compiler and libraries are used for this bootstrap; a dedicated reproducible toolchain, GNU userspace, signed packages, networking, installer, desktop, security updates and license compliance for redistributed binaries are future work. Upstream components retain their respective licenses.
