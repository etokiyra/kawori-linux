# Architecture

## Goals

Kawori is a glibc, x86_64, Void-based distribution that:

1. boots with OpenRC instead of runit;
2. keeps XBPS and Void's binary package model;
3. works out of the box with NetworkManager, PipeWire/WirePlumber, BlueZ,
   elogind, polkit and udev;
4. ships a prompt-driven, Alpine-inspired installer; and
5. offers preconfigured desktop/WM profiles without forcing one desktop.

## Non-goals (v1)

- musl, aarch64, i686 or ARM images;
- systemd compatibility;
- a full source rebuild of Void's package set;
- GNOME as a supported desktop;
- secure boot signing and reproducible builds (tracked later).

## Layers

### 1. Upstream Void binary repositories

The ISO and installed system consume Void's signed glibc `current` repository.
This gives us the entire binary package set (kernel, Mesa, Xorg, Plasma, XFCE,
PipeWire, BlueZ, etc.) without rebuilding it.

### 2. Kawori overlay repository

A small XBPS repository built from `packages/`:

| Package | Role |
| --- | --- |
| `openrc` | OpenRC 0.64.x, built for Void paths, `openrc-init` as PID 1. |
| `base-system` | Overrides Void's runit-pulling metapackage; depends on `kawori-base`. |
| `kawori-base` | Base metapackage: OpenRC, services, NetworkManager, audio, Bluetooth, boot tools. |
| `kawori-services` | OpenRC init scripts and `conf.d` files not shipped by OpenRC itself. |
| `kawori-branding` | `os-release`, issue/motd, release identity. |
| `kawori-session` | User-session wrapper that starts D-Bus/PipeWire/WirePlumber before a WM. |
| `kawori-desktop-*` | Desktop/WM metapackages and profile dependencies. |

The overlay is deliberately small. If an unmodified Void binary works, we use
it. Runit service directories left by upstream packages are removed centrally
instead of rebuilding every package.

### Local-only repo distribution

Kawori does not require a remote package server. The ISO carries the signed
overlay at `/var/db/kawori/repo`; the installer copies it and the public key into
the target and configures `repository=/var/db/kawori/repo`. The installed system
can reinstall/update Kawori overlay packages offline from that snapshot.

Void's own packages still come from Void's mirrors, so a network connection is
needed for the initial desktop install. If a remote Kawori repo is added later,
it is just another `repository=` line.

### File ownership and branding

XBPS `replaces` means **whole-package replacement**, not per-file override. It
must not be used to take over `/usr/lib/os-release` from `base-files` or
`/etc/rc.conf` from `openrc`; doing so would mark those packages for removal.

Instead:

- `kawori-branding` installs assets under `/usr/share/kawori/` and applies
  `/usr/lib/os-release`, `/etc/os-release`, `/etc/issue` and `/etc/motd` from an
  `INSTALL` hook.
- `kawori-base` stages `/etc/rc.conf` and the OpenRC `conf.d` files under
  `/usr/share/kawori/config/` and applies them from an `INSTALL` hook.

The hooks run with the target root as cwd. If `base-files` or `openrc` is
reinstalled/upgraded later, re-apply with
`xbps-reconfigure -f kawori-branding kawori-base`.

### 3. ISO

`void-mklive` builds the live rootfs, initramfs, GRUB/Syslinux boot and squashfs.
Kawori uses it with:

- `-b kawori-base` instead of `base-system`;
- `-r .../build/repo` (a local filesystem path, not `file://`) for the overlay;
- `DEFAULT_SERVICE_LIST=" "` to bypass mklive's hard-coded `/etc/sv` enabling;
- `-x iso/postsetup.sh` to enable OpenRC services in the rootfs;
- a patched `dracut/vmklive` overlay for OpenRC autologin/serial/accessibility.

## Boot chain

```
UEFI/BIOS
  └─ GRUB / Syslinux
      └─ Linux kernel + dracut initramfs
          └─ switch_root
              └─ /sbin/init  ->  /usr/bin/openrc-init   (PID 1)
                  ├─ rc sysinit
                  ├─ rc boot
                  └─ rc default
                      ├─ udev / udev-trigger
                      ├─ dbus
                      ├─ elogind
                      ├─ NetworkManager
                      ├─ bluetoothd
                      ├─ agetty.tty1..6
                      └─ display-manager (lightdm / sddm / greetd)
```

### Why `openrc-init`?

OpenRC traditionally runs under SysVinit or busybox init. `openrc-init` is a
small PID 1 that starts OpenRC and handles shutdown/reboot through
`openrc-shutdown`. Artix Linux uses exactly this model (`/sbin/init ->
openrc-init`, no `/etc/inittab`), which makes it a well-tested reference.

Alternatives considered:

- **busybox init + inittab** (Alpine): proven, but pulls busybox into a glibc
  Void base and duplicates getty management.
- **SysVinit**: adds another init package and an inittab; unnecessary.
- **runit as PID 1 with OpenRC for services**: explicitly rejected; the goal is
  to remove runit.

### Gettys

OpenRC's bundled `agetty` service is used. `kawori-services` installs
`/etc/init.d/agetty.tty1..6` symlinks and `/etc/conf.d/agetty.ttyN` files, and
the installer/ISO enables them in the `default` runlevel. Autologin is a
`conf.d` change (`agetty_options="--noclear -a <user>"`), not an inittab edit.

## Services

OpenRC itself ships: `bootmisc`, `fsck`, `hostname`, `localmount`, `loopback`,
`root`, `swap`, `sysctl`, `binfmt`, `hwclock`, `keymaps`, `modules`, `mtab`,
`procfs`, `seedrng`, `devfs`, `sysfs`, `cgroups`, `dmesg`, `agetty`, etc.

Kawori adds:

| Script | Notes |
| --- | --- |
| `udev`, `udev-trigger`, `udev-settle` | Adapted from Artix/Gentoo; Void's `eudev` paths. |
| `dbus` | System bus; creates `/run/dbus`, ensures machine-id. |
| `elogind` | `logind` provider for desktops. |
| `NetworkManager` | `provide net`; `need dbus`. |
| `bluetoothd` | BlueZ daemon. |
| `iwd` | Optional Wi-Fi backend; not enabled by default in v1. |
| `lightdm`, `sddm`, `greetd` | Display managers, each `provide display-manager`. |
| `seatd` | Seat management for some Wayland compositors. |
| `acpid`, `cronie` | Laptop/power and scheduled jobs. |

### Service ordering

- `dbus` must start before `elogind`, `NetworkManager`, `bluetoothd`.
- `elogind` provides `logind`; display managers `use logind`.
- `NetworkManager` provides `net`; `netmount` can depend on it.
- `udev` must be in `sysinit`, before `fsck`/`localmount`.

The installer and `iso/postsetup.sh` enable services with `rc-update add`; no
package ships pre-enabled runlevel symlinks (system state stays out of packages).

## User services: PipeWire, WirePlumber, D-Bus

OpenRC is a system service manager; it does not provide a systemd-style user
manager. Kawori therefore starts user-session services the portable way:

- `kawori-session <command>` ensures a D-Bus session (`dbus-run-session` when
  needed), starts `pipewire` and `wireplumber` if they are not already running,
  then execs the desktop/WM command.
- `/etc/xdg/autostart/pipewire.desktop` and `wireplumber.desktop` are installed
  for desktops that honour XDG autostart.
- Display-manager session files and `~/.xinitrc` use `kawori-session`.

This avoids depending on `openrc-user`, `systemd --user`, or distro-specific
supervision.

## Networking

- **NetworkManager** is the only user-facing network manager.
- **DHCP** is handled internally by NetworkManager; `dhcpcd` is not installed or
  enabled.
- **Wi-Fi:** NetworkManager's default `wpa_supplicant` backend is kept for v1
  because Void's `NetworkManager` package hard-depends on `wpa_supplicant`.
  `wpa_supplicant` is not exposed as a service; NM drives it. An `iwd` backend is
  available as an option and is scripted in `kawori-services`.
- `iw`, `iproute2`, `iputils` and firmware packages are present.

## Audio and Bluetooth

- `pipewire`, `wireplumber`, `alsa-utils`, `alsa-pipewire`, `pavucontrol`.
- `bluez` + `blueman`; `bluetoothd` is a system OpenRC service.
- Bluetooth is enabled at boot (`AutoEnable=true` is BlueZ's default); the
  installer does not block it.

### Firmware

`kawori-base` includes `wifi-firmware` for older Wi-Fi chips. Modern GPU and
Wi-Fi firmware is deliberately **not** in the base because
`linux-firmware-network` alone is ~460 MiB. The installer should offer a
"firmware" option (default on for real hardware) that installs
`linux-firmware-amd`, `linux-firmware-intel` and/or the full `linux-firmware`
meta. VMs generally do not need it.

## Installer

`installer/kawori-install` is a prompt-driven, Alpine `setup-*`-inspired tool:

- interactive install is the default; `--dry-run`/`--plan` is the non-destructive mode;
- profiles live in `installer/profiles/*.list`;
- storage layouts: full GPT with 512 MiB ESP (UEFI) or 1 MiB BIOS boot,
  optional unencrypted `/boot` for LUKS, and manual partition selection;
- ext4, XFS or Btrfs root, with a swapfile;
- optional LUKS2 root encryption (separate unencrypted `/boot`); LVM and RAID
  remain deferred;
- it installs from the ISO's signed Kawori repo plus Void mirrors, with
  non-free and multilib enabled by default;
- the user picks the desktop/WM from a menu, the stable or LTS kernel, and
  whether audio/Bluetooth are enabled;
- an optional recommended CLI toolkit is installed from
  `installer/profiles/recommended.list`;
- it copies the Kawori repo and public key into the target, configures
  `/etc/xbps.d/10-kawori.conf`, users/passwords, OpenRC services, initramfs and
  GRUB;
- LVM, RAID, encrypted `/boot` and multi-disk layouts are still deferred (see
  ADR 0003 and its implementation update).

The installer is split into `lib/common.sh`, `lib/disk.sh`,
`lib/packages.sh` and `lib/system.sh` so a TUI frontend can be added later
without rewriting the backend.

`scripts/kawori-src.sh` is the source-package bridge: import an upstream Void
template, edit it, build it, and refresh/sign the local repo. See
[`packaging.md`](packaging.md).

## Build and test

- Build host: Artix/Arch is the reference; xbps-src runs as a normal user with
  static XBPS and user namespaces.
- `scripts/fetch-upstream.sh` pins and fetches all sources.
- `scripts/bootstrap.sh` runs `xbps-src binary-bootstrap`.
- `scripts/build-packages.sh` copies the overlay into the pinned
  `void-packages` clone and builds into `build/repo`.
- `iso/build-iso.sh` patches a disposable copy of `void-mklive`, runs
  `mklive.sh`, and writes `out/kawori-*.iso`.
- `scripts/vm/run-vm.sh` boots it with QEMU/KVM + OVMF.

## Known risks and open work

1. **OpenRC is not packaged by Void.** Our template must build cleanly against
   Void's glibc, `dash`/`bash`, merged-usr layout, and eudev.
2. **Service coverage.** Only the services needed for a working desktop are
   ported initially. Every other package still installs `/etc/sv` files; a
   cleanup step removes them, but package-level patches are future work.
3. **dracut/live boot.** void-mklive's dracut hooks assume runit for live user
   autologin, serial getty and accessibility. `iso/dracut/vmklive/` patches the
   critical ones; the rest must be validated in QEMU.
4. **Shutdown/reboot.** `openrc-init` + `openrc-shutdown` need testing with
   dracut's shutdown path and UEFI.
5. **NetworkManager + iwd.** v1 uses `wpa_supplicant` as NM's backend; switching
   to iwd requires enabling `iwd` and setting `wifi.backend=iwd`.
6. **Hyprland/dwl.** Hyprland is packaged from the `hyprland-void` templates and
   dwl 0.9 is packaged against `wlroots-0.20`. Both build and are in the local
   repo; they still need graphical QEMU/hardware smoke tests.
7. **Installer safety.** Partitioning, chroot install, initramfs and bootloader
   steps work in QEMU but still need the full matrix and real-hardware tests.
8. **Signing.** Dev builds auto-generate a signing key and are signed, but
   production needs a protected offline RSA key and a public key shipped in the
   ISO/installed rootfs. The installer's key install path is still a stub.
9. **Trademark/name.** "Void" and "Kawori" usage should be reviewed before a
   public release.
