# Roadmap

## Phase 0 — Scaffold (current)

- [x] Decide overlay-on-Void architecture.
- [x] Pin upstream sources and checksums.
- [x] Add OpenRC, base, service, branding, session and desktop templates.
- [x] Add installer skeleton with explicit plan mode and profile lists.
- [x] Add xbps-src/ISO/QEMU scripts.
- [ ] Validate the OpenRC template build.
- [ ] Boot a minimal Kawori rootfs in QEMU.

## Phase 1 — First boot

- [x] Build `openrc`, `kawori-services`, `kawori-base`, `base-system`.
- [x] Produce an ISO that reaches an OpenRC getty.
- [x] Verify `openrc-init` is `/sbin/init` and no runit files remain.
- [x] Verify D-Bus, elogind, NetworkManager, BlueZ and branding in the live ISO.
- [x] Verify `openrc-shutdown -r now` reboots.
- [ ] Verify `openrc-shutdown -p now` powers off.
- [ ] Add an automated serial-console boot test.

## Phase 2 — Core services

- udev/udev-trigger/udev-settle ordering.
- D-Bus + elogind + polkit.
- NetworkManager with DHCP and Wi-Fi.
- PipeWire/WirePlumber in a user session.
- BlueZ + Blueman.
- chrony/cronie/acpid.
- Decide `iwd` vs `wpa_supplicant` backend long-term.

## Phase 3 — Installer

- [x] Disk planning for UEFI and BIOS.
- [x] GPT + ESP + ext4/XFS/Btrfs root + swapfile.
- [x] Full-disk and manual partition layouts.
- [x] Optional LUKS2 root encryption with separate unencrypted `/boot`.
- [x] xbps bootstrap into the target, chroot configuration, initramfs, GRUB.
- [x] User, hostname, timezone, locale, keymap.
- [x] Profile package installation and display-manager/session wiring.
- [x] Stable/LTS kernel choice, audio/Bluetooth toggles and recommended CLI set.
- [x] Optional non-free/multilib repos; local Kawori repo copied to target.
- [ ] Validate full-disk and manual installs on UEFI and BIOS in QEMU.
- [ ] Validate LUKS first boot, shutdown and reboot.
- [ ] LVM/RAID and encrypted `/boot`.

## Phase 3.5 — Package tooling

- [x] `rei` XBPS wrapper.
- [x] `rei install-src` / `build-src` Void source workflow.
- [x] Explicit source-package warning and opt-in confirmation.
- [ ] Test source builds on the installed system.
- [ ] Add a curated community-package index if needed.

## Phase 4 — Desktops

- XFCE (default), Plasma 6, Cinnamon, MATE, LXQt, niri, dwm.
- Hyprland and dwl overlay packaging.
- Per-profile configs, autologin, portals, audio, Bluetooth applets.
- Screenshots and docs for each profile.

## Phase 5 — ISO and release

- Branded GRUB/Syslinux, splash, issue/motd.
- Live user, autologin, serial/accessibility.
- Signed repo and key shipping.
- Release checksums, download page, changelog.
- Installer rescue mode.

## Phase 6 — Longer term

- Optional full `void-packages` fork for package-level runit removal.
- Secure boot.
- Reproducible builds.
- aarch64 (only after x86_64 is solid).
- musl edition (explicitly out of scope for now).
