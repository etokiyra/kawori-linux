# Kawori Linux

Kawori is a **glibc, x86_64 Linux distribution built on Artix Linux**. It keeps
Artix's pacman package manager, rolling base and native **OpenRC** service
scripts, then adds an installer that does not make you read a wiki first,
desktop profiles, the Hanami rice and a small signed package repository.

> **Status: pre-alpha.** Testing images are public. The installer and the
> desktop matrix are still being validated. **There is no signed release yet.**
> Use a disposable VM until that changes.

Website: <https://kaworilinux.org>

Quick command reference: [`docs/commands.md`](docs/commands.md)

## Why Kawori?

Artix already gives you a systemd-free, OpenRC-first Arch derivative with a
large binary package set, the AUR and service scripts for every daemon. Kawori
sits on top of that base and handles the parts Artix leaves to the user:

- a guided installer with sane storage defaults and a dry-run plan;
- session glue so D-Bus, portals and audio work without `systemd --user`;
- a Hanami rice that is already applied on first login;
- workarounds for the base's sharp edges, documented instead of hidden;
- a consistent identity, boot menu and documentation;
- a small signed overlay for Kawori's own packages;
- no telemetry, account walls, age-verification hooks or AI features in the
  base system.

Kawori does **not** fork Artix, rebuild its packages, or replace OpenRC. It
consumes Artix's repositories and adds a layer. The overlay is small on
purpose; the project is the installer, the session plumbing, the ISO build,
the signed repository, the desktop profiles and the workarounds for the base's
sharp edges. The rice is the part that photographs well, not the whole thing.

## What is in the tree

- A live ISO built from the pinned Artix OpenRC base image. GRUB shows the
  Hanami mark, the system logs in as `root` with password `kawori`, and the motd
  points at `kawori-install`.
- An installer that plans and performs GPT installs with an EFI or BIOS boot
  partition, ext4/XFS/Btrfs root, a swapfile, and optional LUKS2 root
  encryption with a separate unencrypted `/boot`.
- Two ISO variants. The **offline** image is the main one: a signed no-desktop
  bundle, plus both online and offline install modes. The **online** image is
  smaller and needs Artix mirrors for everything.
- A desktop selection with `linux-lts`, `linux` or `linux-zen`, lib32, Arch
  `extra`/`multilib`, audio and Bluetooth toggles, and a recommended CLI
  toolkit.
- Session wrappers that guarantee a user D-Bus bus for every desktop. Hyprland
  uses greetd/tuigreet and `start-hyprland`.
- `rei`, a libalpm-backed package manager with an opt-in AUR workflow.
- XFCE, KDE Plasma 6, Cinnamon, MATE, LXQt, Hyprland (Caelestia or end-4),
  COSMIC and GNOME (both experimental) and a no-desktop profile.
- A signed local Kawori repository on the live image, so the installer can
  install Kawori packages without a remote Kawori server.

## What is not ready yet

- A fully validated install and first boot on both UEFI and BIOS.
- Real-hardware testing for Wi-Fi, Bluetooth, audio and graphics.
- LVM, RAID, encrypted `/boot`, TPM/keyfile unlock and full-disk encryption
  beyond LUKS2 root.
- Signed release images, release notes and a support policy. The published
  testing ISOs are unsigned snapshots, not releases.
- A stable system. Expect breaking changes.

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
- **KDE Plasma 6** — Wayland/X11 desktop (SDDM).
- **Cinnamon** — GTK desktop (LightDM).
- **MATE** — classic GTK desktop (LightDM).
- **LXQt** — lightweight Qt desktop with Openbox (LightDM).
- **Hyprland** — Wayland compositor with Caelestia or end-4; online only.
  The installer asks which shell to deploy and applies the Hanami theme to
  both.
- **COSMIC** — experimental Wayland desktop (greetd + cosmic-greeter); online
  only.
- **GNOME** — experimental GNOME 51 on Artix's libelogind stack (LightDM);
  online only.
- **None** — configured base system only; no desktop, window manager or
  display manager.

Every desktop profile ships the Hanami rice: light and dark wallpapers,
matching Plasma/GTK colour schemes, Papirus icons, Arc themes, Inter and
JetBrains Mono fonts, and Bibata Modern Ice cursors. A first-login hook applies
the matching wallpaper and palette, and a session watcher follows later
light/dark changes. See [`docs/desktop.md`](docs/desktop.md).

Hyprland is the first window-manager profile. It installs Caelestia or end-4
from their upstream installers, then adds the Kawori OpenRC services, the
uv-managed Python environment and the Hanami colours, wallpaper, icons,
cursor and fonts. The other window managers (niri, sway, dwm, dwl) are not
profiles. "It packages" is not a support policy.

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

Kawori targets **x86_64 PCs with UEFI or BIOS firmware**. The installer writes
a whole disk by default and erases it after confirmation; `--layout manual`
reuses existing partitions instead. Budget at least 20 GiB of disk and 4 GiB of
RAM for the live image. Online installs need a network connection; the offline
ISO installs the no-desktop profile without one.

## Getting Kawori

Download the current testing ISOs from <https://kaworilinux.org/download/>.
Each build lists its SHA-256; verify it before booting. There is no signed
release yet, so the checksum is the only integrity check.

The source is on GitHub:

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
5. Sign the ISOs, publish release notes and define what "supported" means.

See [`ROADMAP.md`](ROADMAP.md) for the detailed roadmap.

## Documentation

- [`ROADMAP.md`](ROADMAP.md) — the canonical plan and what is left to do
- [`docs/voice.md`](docs/voice.md) — how Kawori writes website, docs and terminal text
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

## Contact

Bugs and reproducible reports go to
[GitHub issues](https://github.com/etokiyra/kawori-linux/issues). For private
questions or security reports, email
[kiyrai@proton.me](mailto:kiyrai@proton.me). Personal work that is not Kawori
lives at <https://kiyra.dev>.

## License

Kawori distribution code is GPL-2.0; see [`LICENSE`](LICENSE). Package licenses
vary and every `PKGBUILD` declares its own SPDX identifier in `license=`, so
read the package you install: the branding assets are CC0-1.0, the rice mixes
CC0-1.0 and LGPL-2.0-or-later, the cursors are GPL-3.0-or-later, and `rei`,
`rias` and `yay-bin` are GPL-3.0-or-later. Documentation is CC-BY-SA-4.0 unless
otherwise stated. Upstream components retain their own licenses; see
[`docs/upstream-assets.md`](docs/upstream-assets.md).

Kawori is an independent project and is not affiliated with Artix Linux, Arch
Linux or the Void Linux project.
