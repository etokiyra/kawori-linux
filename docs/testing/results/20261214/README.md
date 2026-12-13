# 2026-12-14 fresh XFCE install

First fresh install from the serial test image, driven end to end by
`make test-fresh`.

- Image: `out/kawori-test-offline-x86_64-20261213.iso`
  SHA-256 `f4fe3830a89a86981672e28b4c55ff35bff98192314c2900127ece332f3bcf31`
- VM: QEMU/KVM q35, 4 CPUs, 4 GiB RAM, UEFI/OVMF, blank 24 GiB virtio disk
- Network: QEMU user networking
- Install:
  `kawori-install --yes --online --disk /dev/vda --profile xfce --fs ext4 --layout full --kernel linux-lts --no-recommended`
- Packages from the ISO snapshot: `kawori-rice 0.3.1-2`,
  `kawori-desktop-xfce 0.1.0-2`
- Result: installer printed `KAWORI-INSTALL-OK`, the disk booted to LightDM
  under UEFI, and the smoke test reported **35 pass, 6 warn, 0 fail**
  (`kawori-smoke-v1`).

The installer used the signed Kawori snapshot inside the image, not the
published repository. The ESP mounted as vfat, the XFCE transaction completed,
and the installed disk booted on its own EFI entry.

Warnings, all expected for an unattended run that stops at the login screen:

- `sshd` is stopped; the installer does not enable it.
- `spice-vdagentd` is stopped; the VM has no Spice channel.
- There is no login session for `test`, so there is no user D-Bus address, no
  `/run/user/1000` and the audio checks are skipped.

Not covered by this run: logging in and using the desktop, session audio,
BIOS/SeaBIOS, XFS, Btrfs, LUKS, manual partitioning, other profiles, Hyprland,
real hardware, and the online ISO variant.

Reproduce:

```sh
touch build/iso-serial
make packages
sudo make iso-offline
make test-fresh
```

The JSON result is written to `build/test/fresh-smoke.json`; the serial log and
guest output stay next to it.
