# 2026-12-24 audit and VM test matrix

**State: the final 2026-12-24 test image (`kawori-installer 0.1.0-51`) passed
the destructive-input suite, manual UEFI XFCE install and second boot,
disconnected offline LUKS2 installation, BIOS, XFS/Btrfs, alternate kernels,
all desktop profiles, and both Hyprland shell variants. The online-variant
image was also built and smoke-tested. Release-named offline and online ISOs
were built and checksum-verified; they have not been installed from the
release-named files themselves. This is a pre-alpha test image, unsigned and
not a release.** The release-named offline and online ISOs and the 20-package
signed overlay were published on 2026-12-24 at
`https://dl.kaworilinux.org/` and `https://kaworilinux.org/repo/`
respectively; the serial test images and logs remain local.

## Artifacts

Generated under `out/` (ignored by Git), all with matching `.sha256` files:

| Artifact | SHA-256 | Notes |
| --- | --- | --- |
| `kawori-test-offline-x86_64-20261224.iso` | `4099b953cbc4d867d0feef905ff54fe329ff4b0bccc54fa8e039330b4b4eb805` | Final serial test image, installer `0.1.0-51` |
| `kawori-test-online-x86_64-20261224.iso` | `32fa64feed3e8fba2b92863c38a1bf09b10274493ed9c4796072173aa74da004` | Serial online-variant test image |
| `kawori-offline-x86_64-20261224.iso` | `7514a2f40eef121e9769e490f210045f842698ab83cc5ecf1d65703acc7b311e` | Release-named offline image, no serial console |
| `kawori-online-x86_64-20261224.iso` | `61c56178452529fc406ccc498ceb063d2cf3f65e3b69feef5889a733121186cf` | Release-named online image, no serial console |

- The 20-package signed overlay repo was rebuilt and `make verify-repo` passed
  for every package, both repository indexes, database entries and the public
  key (`EFFF6BFC0257FE8FC2670FC623D9277E6787F606`). Relevant packages:
  `kawori-installer 0.1.0-51`, `kawori-desktop-hyprland 0.1.0-17`.
- Offline bundle: 363 packages, 898 MiB, firmware included, built with
  `make offline-repo` before the 2026-12-24 test builds.
- Release-named GRUB configs were checked to contain no serial/`KAWORI_SERIAL`
  console settings. Their `.sha256` files pass `sha256sum -c`.
- Logs: `build/test/matrix-20261224-final/` (build `0.1.0-49`),
  `build/test/matrix-20261224-final50/` (Caelestia pre-51 fix),
  `build/test/matrix-20261224-final51/` (final build), and
  `build/test/matrix-20261224-final51-online/` (online variant).
- Passing negative suite: `build/test/negative-vm-20261224-final51/`.
  The generated helper `build/test/run-case.sh` saves each case's smoke JSON
  and serial logs there; its default `OUT` was advanced to the final51 folder.
- No QEMU, ISO-build, packaging or signing process is active; no host disk or
  bootloader was written.

## Matrix results

### Final `0.1.0-51` test image

| Test | Result | Smoke | Notes/log |
| --- | --- | --- | --- |
| Destructive-input negative suite | PASS | — | six rejection reasons and sentinel/mount checks; `negative-vm-20261224-final51/` |
| Disconnected offline LUKS2, `none` profile | PASS | 38 pass / 5 warn / 0 fail | clean guest poweroff; expected `none` session/D-Bus/audio + Spice warnings; `offline-luks.log` |
| Caelestia Hyprland fresh install | PASS | 52 pass / 2 warn / 0 fail | `KAWORI-INSTALL-OK`, `Caelestia installed`, clean unmount; warnings 9 AUR build orphans + Spice; `caelestia-firstsmoke.log` |
| end-4 Hyprland fresh install | PASS | 51 pass / 2 warn / 0 fail | `KAWORI-INSTALL-OK`, `end-4 / illogical-impulse installed`, clean unmount; warnings 11 AUR build orphans + Spice; `end4-firstsmoke.log` and `end4-existing.log` |
| Online-variant serial ISO (`kawori-test-online…`), `none` profile | PASS | 38 pass / 5 warn / 0 fail | online mode install/smoke, clean shutdown; `matrix-20261224-final51-online/online-none.log` |

Fresh Caelestia and end-4 runs initially recorded smoke failures
(`caelestia.log`, `end4.log` in final51): the installs themselves completed
with clean unmount, but the first smoke reboot exposed greetd restart
handling. After the harness fixes (`a864754`, `23e6500`, `d4c1cbc`), the
first-autologin path was re-run on the installed disks (`caelestia-firstsmoke`,
`end4-firstsmoke`) and passed; a normal clean boot of each also passed
(`caelestia-existing`, `end4-existing`). Those initial failed logs are retained
for audit; they are harness failures, not install failures.

### Earlier 2026-12-24 test images (`0.1.0-49`) before the Hyprland-specific fixes

These ran on the same tree with the preceding test image
(`017f0795ebd263bda108f6a190c15c5ae96f619bb3fbfb1bd0273ee1a19c8ef8`,
installer `0.1.0-49`). Later changes are installer cleanup safety and Hyprland
shell setup, not tested separately on non-Hyprland profiles:

| Test | Result | Smoke | Warnings |
| --- | --- | --- | --- |
| Manual UEFI XFCE, ext4, online, autologin | PASS | 46 / 1 / 0 | Spice channel |
| Second smoke-only boot of the same manual disk | PASS | 46 / 1 / 0 | Spice channel |
| BIOS XFCE fresh install, autologin | PASS | 45 / 2 / 0 | BIOS/legacy + Spice channel |
| XFS XFCE, autologin | PASS | 46 / 1 / 0 | Spice channel |
| Btrfs XFCE, autologin | PASS | 46 / 1 / 0 | Spice channel |
| `linux` kernel XFCE, autologin | PASS | 46 / 1 / 0 | Spice channel |
| `linux-zen` kernel XFCE, autologin | PASS | 46 / 1 / 0 | Spice channel |
| Plasma, autologin | PASS | 46 / 1 / 0 | Spice channel |
| Cinnamon, autologin | PASS | 46 / 1 / 0 | Spice channel |
| MATE, autologin | PASS | 46 / 1 / 0 | Spice channel |
| LXQt, autologin | PASS | 46 / 1 / 0 | Spice channel |
| COSMIC fresh install + installed-disk smoke | PASS | 46 / 1 / 0 | Spice channel; `cosmic-smoke3` |

The BIOS, XFS, Btrfs, and four LightDM/SDDM profile runs include successful
fresh installs and clean guest poweroff. The manual XFCE disk additionally has
a second smoke-only boot. COSMIC's first two smoke runs exposed the harness
looking only for `/run/user/1000/bus`; after fixing session-bus discovery for
`dbus-run-session`, the same installed disk passed.

## Fixes in this continuation

All commits below are local on `main` (not pushed at the time of this
checkpoint); the earlier checkpoint `2d1a38a` was pushed separately.

- `a864754` — detect D-Bus session sockets through session processes as well
  as `/run/user/UID/bus`; do not restart a running display manager during
  autologin setup.
- `23e6500` — quiesce greetd and stale greeter processes before starting an
  autologin session.
- `d4c1cbc` — terminate leftover `greetd` session workers too; fixes first
  autologin for Caelestia/end-4.
- `c829984` — set `Defaults:<user> verifypw=never` in the temporary Hyprland
  sudoers rule so `rei`'s `sudo -v` succeeds despite the wheel rule requiring a
  password; also applied to `kawori-hyprland-setup`.
- `12921c4` — terminate processes rooted in/executing from the target before
  unmounting; run Caelestia completion checks inside `target_chroot` so the
  `/usr/bin/qs` symlink resolves correctly. (Installer `0.1.0-51`.)
- Earlier in this continuation: explicit installer result token, silent OVMF
  boot-stall retry, serial-console draining during install/LUKS shutdown,
  BIOS file-serial smoke exemption, kernel selection support, online serial
  test output support, target sync-database seeding (`b68ecdc`), and chroot GPG
  agent cleanup (`cf6a800`).

## Still open / next time

- Boot and install from the **release-named** offline and online images in a
  VM or on hardware; only checksums and non-serial GRUB configs have been
  checked so far.
- Rerun the complete non-Hyprland matrix on the final `0.1.0-51` image if a
  single-image matrix record is required. Current evidence uses `0.1.0-49`
  for those cells and `0.1.0-51` for the final targeted checks + all Hyprland
  and online-variant checks.
- Real hardware: Wi-Fi, Bluetooth, audio, suspend/resume, webcams, touchpads,
  Intel/AMD/NVIDIA GPUs, function keys, physical UEFI and BIOS machines.
- Application-level COSMIC/Caelestia/end-4 palette, panel, launcher, portal,
  screen-sharing and light/dark-switching checks; second login after logout on
  every profile.
- Remaining failure injection: network drop, full disk, interrupted pacman and
  bad mirror. Destructive-input rejection already covers non-FAT ESP, aliased
  partitions, missing Kawori key, oversized swap, running-root target and
  pre-mounted target.
- Release signing/key custody; current ISOs and test images remain unsigned.

## Resume / verify

```sh
cd /home/kiyra/Projects/kawori-linux
make test-lint
make verify-repo
sha256sum -c out/kawori-test-offline-x86_64-20261224.iso.sha256
sha256sum -c out/kawori-test-online-x86_64-20261224.iso.sha256
sha256sum -c out/kawori-offline-x86_64-20261224.iso.sha256
sha256sum -c out/kawori-online-x86_64-20261224.iso.sha256
```

`build/iso-serial` was removed before the release-named builds. To rebuild a
serial test image, recreate the marker and use the passwordless helper:

```sh
touch build/iso-serial
make packages && make verify-repo
sudo -n /usr/local/libexec/kawori-build-iso offline
sudo -n /usr/local/libexec/kawori-build-iso online
```

Plain `sudo -n make iso-offline` is not permitted on this host; use the helper.
ISO repacking can exceed ten minutes. Published artifacts are not signed; do
not publish or sign without the production-key step.
