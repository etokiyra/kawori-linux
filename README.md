# Kawori Linux

Kawori is a **glibc, x86_64 Linux distribution built on Void Linux**. It keeps
Void's XBPS package manager, binary package repositories and rolling-release
base, but replaces runit with **OpenRC** and adds a friendlier installer with
preconfigured desktop and window-manager profiles.

> **Status: pre-alpha.** The Kawori live ISO boots under OpenRC and the core
> services are working. The installer is still being validated end to end.
> **There is no public ISO yet** — Kawori is not ready for daily use.

Website: <https://kaworilinux.org>

Quick command reference: [`docs/commands.md`](docs/commands.md)

## Why Kawori?

Void is an excellent minimal base, but it is deliberately runit-only. Kawori
explores a different point in the design space: Void's package model and glibc
userland, with OpenRC's dependency-ordered services and a more guided first-boot
experience, without adopting systemd.

## What works today

- A Kawori live ISO boots with `openrc-init` as PID 1, shows the Hanami mark
  in the boot menu and pre-login console, and logs in as `root` with password
  `kawori`. No live `kawori` user or autologin is created; the motd tells you to
  run `kawori-install`.
- D-Bus, elogind, NetworkManager, BlueZ, chrony, cronie, udev and OpenRC gettys
  start in the live environment.
- The installer can plan and perform a GPT install with an EFI or BIOS boot
  partition, ext4/XFS/Btrfs root, a swapfile, and optional LUKS2 root
  encryption with a separate unencrypted `/boot`.
- The installer checks internet access first and offers a Wi-Fi helper when
  the live image is offline. It then offers desktop/WM selection, stable, LTS
  or mainline kernels, non-free and multilib repositories, audio and Bluetooth
  toggles, and a recommended CLI toolkit.
- `rei` provides a friendlier XBPS interface and an opt-in workflow for
  building and installing Void source packages.
- XFCE, KDE Plasma 6, Cinnamon, MATE, LXQt, niri, Hyprland, dwm and dwl have
  installer profiles.
- The live image carries a signed local Kawori package repository so the
  installer can bootstrap a target without a remote Kawori server.

## What is not ready yet

- A fully validated install and first boot on both UEFI and BIOS.
- Real-hardware testing for Wi-Fi, Bluetooth, audio and graphics.
- LVM, RAID, encrypted `/boot`, TPM/keyfile unlock and full-disk encryption
  beyond LUKS2 root.
- A public download and release signing process. The remote package repository
  is published at `https://kaworilinux.org/repo`.
- A stable support policy. Expect breaking changes.

## ISO availability

**A public Kawori ISO is coming soon, but it is not available yet.**

Before the first public image, these need to pass:

- full UEFI and BIOS installs in QEMU;
- first boot to a working display manager;
- network, audio, Bluetooth and desktop sessions;
- clean shutdown and reboot;
- published checksums and signatures.

Until then, development ISOs are for testing only. Do not install Kawori on
hardware or disks you care about.

## Planned defaults

- **Base:** Void Linux glibc binary repositories, XBPS, rolling release.
- **Init:** OpenRC (`openrc-init`), with no runit or systemd.
- **Network:** NetworkManager for wired and wireless connections.
- **Audio:** PipeWire and WirePlumber in the user session.
- **Bluetooth:** BlueZ, enabled by default.
- **Services:** D-Bus, elogind, polkit, udev, chrony, cronie and acpid.
- **Boot:** GRUB on UEFI and BIOS, with dracut initramfs images.
- **Package overlay:** a small Kawori repository for OpenRC, base packages,
  service scripts, branding, session helpers and desktop metapackages.

## Desktop profiles

The installer is designed to offer:

- **XFCE** — default, light X11 desktop.
- **KDE Plasma 6** — full Wayland/X11 desktop.
- **Cinnamon** — modern GTK desktop.
- **MATE** — classic GTK desktop.
- **LXQt** — lightweight Qt desktop.
- **niri** — scrollable Wayland compositor.
- **Hyprland** — dynamic Wayland compositor.
- **dwm** — minimal X11 window manager with Kawori defaults; rebuildable.
- **dwl** — minimal Wayland window manager.

Every profile ships a basic Kawori rice: the Hanami wallpaper, Arc-Dark and
Papirus-Dark where the desktop supports them, and Waybar + wofi/mako or
dunst/rofi for the window managers. See [`docs/desktop.md`](docs/desktop.md).

GNOME is not a planned v1 profile because its user-session assumptions are too
systemd-shaped for this base.

## Package management

Kawori uses Void's XBPS package manager. A small helper, `rei`, is installed by
default:

```sh
rei install firefox
rei update
rei search editor
rei install-src <package>
```

`rei install` and `rei update` use XBPS underneath. `rei install-src` builds a
package from a Void source template with `xbps-src`; that is community code, is
not tested by Kawori, and may fail or take a long time to compile. `rei` warns
before every source build.

See [`docs/rei.md`](docs/rei.md) for the full workflow.

## Requirements

Kawori targets **x86_64 PCs with UEFI or BIOS firmware**. Exact RAM, disk and
firmware requirements will be published with the first ISO. The installer
currently expects a whole disk and will erase it after confirmation.

## Getting Kawori

There is no download yet. When the first ISO is ready, this section will link to
the image, its SHA-256 checksum and the signing key.

For now, the source is available on GitHub:

```sh
git clone https://github.com/etokiyra/kawori-linux.git
cd kawori-linux
```

## Project status and roadmap

Kawori is in active pre-alpha development. The current priorities are:

1. Validate the installer and first boot on UEFI and BIOS.
2. Verify desktop sessions, audio, Bluetooth and shutdown/reboot.
3. Validate ext4/XFS/Btrfs, manual partitioning and LUKS installs.
4. Test on real hardware.
5. Publish a signed ISO and package repository.

See [`docs/roadmap.md`](docs/roadmap.md) for the detailed roadmap.

## Documentation

- [`docs/commands.md`](docs/commands.md) — build, VM, install, SSH and update commands
- [`docs/architecture.md`](docs/architecture.md) — design and layers
- [`docs/branding.md`](docs/branding.md) — final Hanami logo and palette
- [`docs/desktop.md`](docs/desktop.md) — desktop/WM defaults and keybinds
- [`docs/build.md`](docs/build.md) — building from source
- [`docs/packaging.md`](docs/packaging.md) — Kawori overlay and `kawori-src`
- [`docs/rei.md`](docs/rei.md) — the `rei` package helper and source builder
- [`docs/services.md`](docs/services.md) — supported OpenRC services
- [`docs/testing.md`](docs/testing.md) — VM and installed-system test plans
- [`docs/upstream-assets.md`](docs/upstream-assets.md) — pinned upstream sources
- [`installer/README.md`](installer/README.md) — installer options and behavior

## Contributing

Kawori is a small project and is not accepting a broad contributor process yet.
For now, use GitHub issues for bugs and testing reports. Include the ISO name,
SHA-256, QEMU or hardware details, and the relevant installer or serial log.

## License

Kawori distribution code and packages are GPL-2.0. Documentation is
CC-BY-SA-4.0 unless otherwise stated. Upstream components retain their own
licenses; see [`docs/upstream-assets.md`](docs/upstream-assets.md).

Kawori is an independent project and is not affiliated with the Void Linux
project.
