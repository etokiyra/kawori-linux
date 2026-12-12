# Kawori Linux

Kawori is a **glibc, x86_64 Linux distribution built on Artix Linux**. It keeps
Artix's pacman package manager, rolling-release base and native **OpenRC**
service scripts, and adds a friendlier installer with preconfigured desktop
profiles, a Hanami rice and a small Kawori package repository.

> **Status: pre-alpha.** The live ISO and the installer are still being
> validated end to end. **There is no public ISO yet** — Kawori is not ready
> for daily use.

Website: <https://kaworilinux.org>

Quick command reference: [`docs/commands.md`](docs/commands.md)

## Why Kawori?

Artix already gives a systemd-free, OpenRC-first Arch derivative with a large
binary package set, the AUR and service scripts for every daemon. Kawori sits on
top of that base and focuses on the parts Artix leaves to the user:

- a guided, interactive installer with sane storage defaults;
- a Kawori rice applied on first login;
- a consistent identity, boot experience and documentation;
- a small signed overlay for Kawori's own packages.

Kawori does **not** fork Artix, rebuild its packages, or replace OpenRC. It
consumes Artix's repositories and adds a thin layer.

## What works today

- A Kawori live ISO boots the pinned Artix OpenRC base image, shows the Hanami
  mark in the GRUB menu, and logs in as `root` with password `kawori`. The motd
  tells you to run `kawori-install`.
- The installer can plan and perform a GPT install with an EFI or BIOS boot
  partition, ext4/XFS/Btrfs root, a swapfile, and optional LUKS2 root
  encryption with a separate unencrypted `/boot`.
- Two ISO variants: an **offline** ISO (main) with a signed no-desktop package
  bundle and both online/offline install modes, and an **online** ISO for
  network installs. Online mode offers every desktop profile and a Wi-Fi
  helper; offline mode installs the configured no-desktop system without a
  network.
- The installer offers a desktop selection and `linux-lts`, `linux` or `linux-zen`,
  the lib32 repository, the Arch extra/multilib repositories, audio and
  Bluetooth toggles, and a recommended CLI toolkit.
- Every desktop session is started through a small wrapper that guarantees a
  user D-Bus session (`DBUS_SESSION_BUS_ADDRESS`) for the desktop. Hyprland
  uses greetd/tuigreet and `start-hyprland`.
- `rei` is a libalpm-backed package manager with an opt-in AUR workflow.
- XFCE, KDE Plasma 6, Cinnamon, MATE, LXQt, Hyprland (Caelestia or end-4)
  and a no-desktop profile are available in the installer.
- The live image carries a signed local Kawori package repository so the
  installer can install Kawori packages without a remote Kawori server.

## What is not ready yet

- A fully validated install and first boot on both UEFI and BIOS. Testing
  images are published; there is no signed, supported release.
- Real-hardware testing for Wi-Fi, Bluetooth, audio and graphics.
- LVM, RAID, encrypted `/boot`, TPM/keyfile unlock and full-disk encryption
  beyond LUKS2 root.
- A public download and release signing process. The remote package repository
  is published at `https://kaworilinux.org/repo`.
- A stable support policy. Expect breaking changes.

## ISO availability

**Testing-only ISOs are published, but there is no signed release yet.**

Two images are available from the website:

- `kawori-offline-x86_64-*.iso` — the main image; includes the signed
  no-desktop package bundle and can install online or offline.
- `kawori-online-x86_64-*.iso` — network-only; all desktop profiles.

They are pre-alpha snapshots with SHA-256 checksums, not signed releases. These
still need to pass before a release:

- full UEFI and BIOS installs in QEMU;
- first boot to a working display manager;
- network, audio, Bluetooth and desktop sessions;
- clean shutdown and reboot;
- published signatures and release notes.

Until then, use a disposable VM. Do not install Kawori on hardware or disks you
care about.

## Planned defaults

- **Base:** Artix Linux rolling, pacman, glibc, x86_64, with the Arch
  `extra`/`multilib` repositories enabled through
  `artix-archlinux-support`.
- **Init:** OpenRC (`openrc-init`), with no systemd.
- **Network:** NetworkManager for wired and wireless connections.
- **Audio:** PipeWire and WirePlumber in the user session.
- **Bluetooth:** BlueZ, enabled by default.
- **Services:** D-Bus, elogind, polkit, udev, NetworkManager, chrony, cronie
  and acpid.
- **Boot:** GRUB on UEFI and BIOS, with mkinitcpio images.
- **Package overlay:** a small Kawori repository for branding, the installer,
  session helpers, the rice and desktop metapackages.

## Desktop profiles

The installer offers:

- **XFCE** — default, light X11 desktop (LightDM).
- **KDE Plasma 6** — full Wayland/X11 desktop (SDDM).
- **Cinnamon** — modern GTK desktop (LightDM).
- **MATE** — classic GTK desktop (LightDM).
- **LXQt** — lightweight Qt desktop (LightDM).
- **Hyprland** — Wayland compositor with Caelestia or end-4; online only.
  The installer asks which shell to deploy and applies the Hanami theme to
  both.
- **None** — configured base system only; no desktop, window manager or
  display manager.

Every desktop profile ships the Hanami rice: light and dark Hanami
wallpapers, matching Plasma/GTK colour schemes, Papirus icons, Arc window
themes, Inter and JetBrains Mono fonts, and Bibata Modern Ice cursors. A
first-login hook applies the matching wallpaper and palette, and a session
watcher follows later light/dark changes. See
[`docs/desktop.md`](docs/desktop.md).

Hyprland is the first window-manager profile. It installs Caelestia or end-4
from their upstream installers, then adds the Kawori OpenRC services, the
uv-managed Python environment and the Hanami colours, wallpaper, icons,
cursor and fonts. The other window managers (niri, sway, dwm, dwl) are not
profiles yet.

## Package management

Kawori uses **pacman** and the Artix repositories. The `rei` package manager is
installed alongside pacman by default:

```sh
rei install firefox
rei -su                  # force-refresh + upgrade
rei -u                   # upgrade from the already-synced databases
rei -f editor
rei -ai <package>
```

`rei` talks to libalpm directly and shares pacman's database, so pacman and rei
can be used on the same system. It adds a transaction summary, parallel
prefetching, lowercase shortcuts and an AUR workflow with recursive dependency
resolution and a PKGBUILD safety review. AUR packages are community code, are
not tested by Kawori, and may fail or take a long time to compile.

See [`docs/rei.md`](docs/rei.md) for the full workflow.

## Requirements

Kawori targets **x86_64 PCs with UEFI or BIOS firmware**. The installer
currently expects a whole disk and will erase it after confirmation. Budget at
least 20 GiB of disk, 4 GiB of RAM for the live image, and an internet
connection for the initial package install.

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

See [`ROADMAP.md`](ROADMAP.md) for the detailed roadmap.

## Documentation

- [`ROADMAP.md`](ROADMAP.md) — the canonical plan and what is left to do
- [`docs/commands.md`](docs/commands.md) — build, VM, install, SSH and update commands
- [`docs/architecture.md`](docs/architecture.md) — design and layers
- [`docs/branding.md`](docs/branding.md) — final Hanami logo and palette
- [`docs/desktop.md`](docs/desktop.md) — desktop defaults and the rice
- [`docs/build.md`](docs/build.md) — building from source
- [`docs/packaging.md`](docs/packaging.md) — Kawori overlay and PKGBUILDs
- [`docs/rei.md`](docs/rei.md) — the `rei` package helper and AUR builder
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

Kawori is an independent project and is not affiliated with Artix Linux, Arch
Linux or the Void Linux project.
