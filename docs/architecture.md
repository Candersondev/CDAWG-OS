# CDAWG OS architecture

## Bootstrap (Genesis)
The current Linux/BusyBox live ISO is a disposable bootstrap, not a production system. Require successful compilation and BIOS smoke test before promoting it. Add UEFI testing and authenticated upstream source verification before distributing binaries.

## Permanent foundation
Target x86-64 GNU/Linux with glibc, GCC, binutils, GNU coreutils, Bash, systemd and a merged /usr layout. ARM64 follows after x86-64 stabilizes. Build on a Linux host without inheriting its binary packages.

### Toolchain stages
1. Establish a reviewed, versioned source manifest with trusted upstream signatures or independently authenticated hashes.
2. Build cross-binutils and bootstrap GCC in an isolated prefix targeting x86_64-cdawg-linux-gnu.
3. Install Linux userspace API headers into a dedicated sysroot.
4. Bootstrap glibc and compiler runtime following the selected upstream-compatible build sequence.
5. Build final cross GCC and verify ELF interpreter, ABI and sysroot isolation.
6. Build target-native binutils, GCC, glibc and GNU utilities in an isolated target environment.
7. Assemble root filesystem and systemd boot environment; test with QEMU.

Never install bootstrap components into the host /usr. Avoid privileged builds where possible. Record source provenance, licenses and build logs.

### Acceptance gates
- Toolchain compiles and links a C program for the target without host library leakage.
- Target binary executes in the target environment.
- GNU root filesystem boots and starts essential services.
- BIOS and UEFI smoke tests pass.
- Source integrity verification and redistribution compliance are documented.

## Later layers
Persistent storage: Btrfs, ext4, LVM and encrypted volumes.
Networking: iproute2, NetworkManager, nftables.
Package management: signed metadata, dependency resolution, transactional installation and rollback.
Desktop: Wayland, KDE Plasma, PipeWire and Flatpak.
Server and enterprise profiles share the same base packages.

These are proposed engineering choices, not implemented capabilities.
