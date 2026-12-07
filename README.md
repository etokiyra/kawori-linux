# Kawori Linux

Kawori is a **glibc, x86_64 Linux distribution** built on Void Linux's
[XBPS](https://github.com/void-linux/xbps) package manager and binary package
repositories. It keeps Void's minimal, rolling-release character but replaces
runit with **OpenRC**, uses **NetworkManager**, **PipeWire/WirePlumber**,
**BlueZ**, **elogind** and **udev**, and ships an **Alpine-style installer** that
can preconfigure a desktop or window manager.

> **Status: pre-alpha, first boot achieved.** A Kawori live ISO boots on
> OpenRC with Kawori branding, D-Bus, elogind, NetworkManager, BlueZ and gettys
> running. The installer backend now partitions, installs, configures and
> installs GRUB, but still needs VM validation before real hardware.

## Why this exists

Void is an excellent minimal base, but it is deliberately runit-only. Kawori
explores a different point in the design space: Void's package model and glibc
userland, with OpenRC's dependency-ordered services and a friendlier first-boot
experience, without adopting systemd.

## Design principles

- **Void underneath.** Use Void's signed glibc binary repositories as upstream.
  Keep XBPS, its package format, and its rolling model.
- **OpenRC as PID 1.** Boot with `openrc-init`, not an inittab or runit shim.
- **Small Kawori overlay.** Build only what must differ: OpenRC, the base
  metapackage, service scripts, branding, installer, desktop profiles, and any
  packages we choose to patch. Do not rebuild the world by default.
- **Sensible defaults, not a locked desktop.** NetworkManager, PipeWire,
  WirePlumber, BlueZ, elogind, polkit, udev and a firewall-friendly base should
  work after install. The installer offers desktop profiles; a text-only install
  remains possible.
- **No systemd.** No systemd, systemd-logind, systemd-networkd, or systemd user
  session assumptions in the default install.
- **GPL-2.0.** Distribution code and packages are GPL-2.0; documentation is
  CC-BY-SA-4.0 unless noted.

## Architecture at a glance

```
Void glibc binary repos  ──┐
                           ├──►  Kawori xbps repo  ──►  Kawori ISO / installed system
Kawori overlay packages ──┘
```

- **Upstream:** `void-linux/void-packages` (XBPS + templates) and the official
  glibc binary repository.
- **Kawori overlay:** `packages/` — OpenRC, `base-system` replacement,
  `kawori-base`, service scripts, branding, session helper, desktop
  metapackages.
- **ISO:** a lightly patched `void-mklive` tree plus `iso/dracut/` patches for
  OpenRC's getty/autologin model. The ISO carries the signed Kawori repo so the
  installer and target work without a remote package server.
- **Installer:** `installer/` — prompt-driven, Alpine `setup-*` inspired, with a
  non-destructive plan mode.
- **VM testing:** QEMU/KVM with OVMF; scripts in `scripts/vm/`.

See [`docs/architecture.md`](docs/architecture.md) for the full design,
[`docs/upstream-assets.md`](docs/upstream-assets.md) for pinned sources, and
[`docs/packaging.md`](docs/packaging.md) for the `kawori-src` workflow.

## Repository layout

| Path | Purpose |
| --- | --- |
| `docs/` | Architecture, build, testing, roadmap and ADRs |
| `packages/` | Kawori XBPS source packages (overlay) |
| `installer/` | Alpine-style installer and per-desktop package lists |
| `iso/` | ISO build wrapper, live-rootfs hooks and patched dracut scripts |
| `scripts/` | Host checks, upstream fetch, package build, QEMU helpers, `kawori-src` |
| `config/` | Reference configuration for NetworkManager, PipeWire, Bluetooth, desktops |
| `upstream/` | Pinned upstream versions and patch notes |

## Build quickstart

Host packages (Artix/Arch):

```sh
sudo pacman -S --needed qemu-desktop edk2-ovmf swtpm libvirt libvirt-openrc \
  virt-manager dnsmasq openbsd-netcat podman
sudo rc-update add libvirtd default
sudo rc-service libvirtd start
sudo usermod -aG libvirt,kvm "$USER"
```

Then:

```sh
./scripts/check-host.sh
./scripts/fetch-upstream.sh       # clone/pin void-packages, void-mklive, xbps-static
./scripts/bootstrap.sh            # xbps-src binary-bootstrap (user namespaces)
./scripts/build-packages.sh       # build the Kawori overlay into build/repo
sudo ./iso/build-iso.sh           # needs root for loop mounts / mksquashfs
./scripts/vm/run-vm.sh            # boot the ISO in QEMU/KVM

# inside the live ISO (the profile/kernel menus appear interactively):
sudo kawori-install --execute --disk /dev/vda
```

Full details, including offline/signing notes, are in
[`docs/build.md`](docs/build.md).

## Desktop profiles

The installer is designed to offer:

- XFCE (default, X11)
- KDE Plasma 6
- Cinnamon
- MATE
- LXQt
- niri (Wayland)
- Hyprland (Wayland, **experimental** — packaged by Kawori, not in Void)
- dwm (X11, **manual config** — dwm is configured by rebuilding it)
- dwl (Wayland, **experimental** — packaged by Kawori, not in Void)

GNOME is deliberately not a v1 profile: its user-session assumptions are too
systemd-shaped for this base. See
[`docs/decisions/0004-desktop-profiles.md`](docs/decisions/0004-desktop-profiles.md).

## Roadmap

1. Build OpenRC, a Kawori base rootfs, and boot it in QEMU with serial console.
2. Get udev, D-Bus, elogind, NetworkManager, BlueZ, PipeWire and WirePlumber
   running under OpenRC.
3. Make the installer actually partition/install (UEFI + BIOS, ext4, swapfile).
4. Add desktop profiles and display-manager autologin.
5. Build a branded live ISO with the Kawori installer.
6. Harden, sign, document, and publish.

See [`docs/roadmap.md`](docs/roadmap.md).

## License

GPL-2.0. See [`LICENSE`](LICENSE). Documentation is CC-BY-SA-4.0 unless
otherwise stated. Upstream components retain their own licenses; see
[`docs/upstream-assets.md`](docs/upstream-assets.md).
