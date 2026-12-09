# Roadmap

Kawori is pre-alpha. The order below reflects risk, not ambition.

## Now: make the Artix base installable

- [x] Move the overlay from XBPS templates to PKGBUILDs.
- [x] Replace the custom OpenRC/Void service layer with Artix `*-openrc`
      packages.
- [x] Port the installer to a pacman bootstrap, mkinitcpio and Artix service
      names.
- [x] Remaster the pinned Artix OpenRC image into a Kawori live ISO.
- [x] Sign the Kawori repository with GPG.
- [ ] Validate the repacked live rootfs through the full chroot setup.
- [ ] Validate UEFI and BIOS installs in QEMU.
- [ ] Validate ext4, XFS and Btrfs, with and without LUKS.
- [ ] Validate the five desktop profiles, the no-desktop profile and their display managers.

## Next: first public development ISO

- [ ] Publish the ISO on GitHub Releases with SHA-256 and a signature.
- [ ] Publish the signed package repository at `https://kaworilinux.org/repo`.
- [ ] Test on at least one physical UEFI and one physical BIOS machine.
- [ ] Verify Wi-Fi, Bluetooth, audio, suspend and shutdown on hardware.
- [ ] Add a `kawori-install` recovery/repair entry point.
- [ ] Add an offline install path that does not need Artix mirrors.

## Later

- LVM and RAID layouts.
- Encrypted `/boot`, TPM unlock and keyfile unlock.
- Secure Boot signing and reproducible builds.
- A graphical front-end over the existing installer backend.
- Optional support for window managers if a maintainer owns the test matrix.

## Explicitly out of scope for v1

- musl, aarch64 or ARM images.
- systemd compatibility.
- Forking or rebuilding the Artix package set.
- A Kawori kernel fork.
