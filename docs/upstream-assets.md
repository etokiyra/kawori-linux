# Upstream assets and package research

Pinned values live in [`../upstream/versions.env`](../upstream/versions.env).
This page records *why* each input is needed and what we learned while
researching it.

## Source repositories

| Project | URL | License | Use in Kawori |
| --- | --- | --- | --- |
| Void packages / xbps-src | <https://github.com/void-linux/void-packages> | mix (per template) | Build system and upstream templates. Pinned commit `8f4fa614`. |
| Void mklive | <https://github.com/void-linux/void-mklive> | BSD-2-Clause (see `COPYING`) | ISO builder and installer reference. Pinned commit `92e580a9`. |
| OpenRC | <https://github.com/OpenRC/openrc> | BSD-2-Clause | Init system; packaged in `packages/openrc`. Pinned `0.64.4`. |
| alpine-conf | <https://github.com/alpinelinux/alpine-conf> | MIT | Installer UX/structure reference (`setup-alpine`, `setup-disk`, `setup-user`, …). Pinned `88e9859f`. |
| Artix OpenRC | <https://github.com/artix-linux/openrc> | BSD-2-Clause | Reference for OpenRC on a non-systemd glibc distro. Local Artix install used for service/runlevel reference. |
| Artix service scripts | installed at `/etc/init.d` on the reference host | GPL-2.0 (mostly Gentoo/Artix) | Behavioural reference; adapted scripts keep their copyright headers. |
| Gentoo udev scripts | <https://github.com/gentoo/gentoo> | GPL-2.0 | Origin of the udev/udev-trigger/udev-settle scripts (via Artix). |
| Hyprland | <https://github.com/hyprwm/Hyprland> | BSD-3-Clause | Experimental overlay package; not in Void binary repos. |
| dwl | <https://codeberg.org/dwl/dwl> | GPL-3.0 (upstream; check) | Experimental overlay package; not in Void binary repos. License needs confirmation before inclusion. |

> **dwl licensing note:** dwl is GPL-3.0 upstream. Including a GPL-3.0 binary
> package is fine for the distro, but a *template* adapted from GPL-3.0 code
> must not be relicensed as GPL-2.0. Keep the template under GPL-3.0 and call
> this out in the package metadata, or write a clean-room template. Resolve
> before shipping the package.

## Void reference images

| Asset | URL | SHA-256 |
| --- | --- | --- |
| glibc x86_64 ROOTFS 20250202 | `https://repo-default.voidlinux.org/live/current/void-x86_64-ROOTFS-20250202.tar.xz` | `3f48e6673ac5907a897d913c97eb96edbfb230162731b4016562c51b3b8f1876` |
| glibc x86_64 base ISO 20250202 | `https://repo-default.voidlinux.org/live/current/void-live-x86_64-20250202-base.iso` | `0f7439f500740f62dd18972cae448cec7d8a85032c7eb8f1bf946100d9a92161` |
| Static XBPS tools | `https://repo-default.voidlinux.org/static/xbps-static-latest.x86_64-musl.tar.xz` | `603b3c55e9cabd5af79b461b929b14e1556a443c97b5714d188681c2172d9e28` |

Checksums for the Void images match the signed
`https://repo-default.voidlinux.org/live/current/sha256sum.txt`.

The ROOTFS is **not** required for the default build path; static XBPS +
user namespaces are enough. Keep it for rescue/reference work.

## What Void's base actually pulls

`base-system-0.114_2` depends on (among others):

```
base-files ncurses coreutils findutils diffutils libgcc dash bash grep gzip
file sed gawk less util-linux which tar man-pages mdocml shadow e2fsprogs
btrfs-progs xfsprogs f2fs-tools dosfstools procps-ng tzdata pciutils usbutils
iana-etc openssh dhcpcd kbd iproute2 iputils iw wpa_supplicant xbps nvi sudo
wifi-firmware void-artwork traceroute ethtool kmod acpid eudev runit-void
removed-packages glibc-locales linux
```

Only `base-system` and `base-container(-full)` depend on `runit-void`. Replacing
`base-system` with a Kawori metapackage is therefore sufficient to stop runit
from entering the default install.

`NetworkManager` hard-depends on `wpa_supplicant`, so v1 keeps it as an internal
backend. `NetworkManager` does **not** depend on `dhcpcd`; NM's internal DHCP is
used.

## OpenRC packaging facts

- OpenRC is **not** in Void's `srcpkgs` or binary index (checked against the
  2026-11-30 `x86_64` repodata, 14,790 packages).
- OpenRC 0.64.x builds with Meson; options we use:
  `-Daudit=disabled -Dselinux=disabled -Dpam=false -Dnewnet=false
  -Dsysvinit=false -Dshell=/bin/bash -Dbindir=/usr/bin -Dsbindir=/usr/bin
  -Dlibexecdir=lib`.
- `-Dshell=/bin/bash` is important: Void's `/bin/sh` is `dash`, and some
  Gentoo/Artix service scripts use bashisms.
- OpenRC installs `agetty`, `bootmisc`, `fsck`, `hostname`, `localmount`,
  `loopback`, `root`, `swap`, `sysctl`, `binfmt`, `hwclock`, `keymaps`,
  `modules`, `mtab`, `procfs`, `seedrng`, `devfs`, `sysfs`, `cgroups`, `dmesg`,
  etc. It does **not** ship udev, dbus, elogind, NetworkManager, BlueZ or
  display-manager scripts.
- The default runlevels created by Meson include `cgroups devfs dmesg sysfs` in
  `sysinit`; `bootmisc fsck hostname localmount loopback root swap sysctl` plus
  Linux extras in `boot`; `local netmount` in `default`. Kawori adds udev and
  the desktop services.
- Artix's reference model: `/sbin/init -> openrc-init`, no `/etc/inittab`,
  gettys as OpenRC services, `openrc-shutdown` for poweroff/reboot.

## Void package paths confirmed from `.xbps` archives

| Package | Daemon path | Upstream runit path |
| --- | --- | --- |
| `dbus` | `/usr/bin/dbus-daemon` | `/etc/sv/dbus` |
| `elogind` | `/usr/libexec/elogind/elogind` | `/etc/sv/elogind` |
| `NetworkManager` | `/usr/bin/NetworkManager` | `/etc/sv/NetworkManager` |
| `bluez` | `/usr/libexec/bluetooth/bluetoothd` | `/etc/sv/bluetoothd` |
| `eudev` | `/usr/bin/udevd`, `/usr/bin/udevadm` | `/etc/sv/udevd` |
| `lightdm` | `/usr/bin/lightdm` | `/etc/sv/lightdm` |
| `sddm` | `/usr/bin/sddm` | `/etc/sv/sddm` |
| `greetd` | `/usr/bin/greetd` | `/etc/sv/greetd` |
| `seatd` | `/usr/bin/seatd` | `/etc/sv/seatd` |
| `iwd` | `/usr/libexec/iwd` | `/etc/sv/iwd` |

All of these packages unconditionally install `/etc/sv/<name>` via `vsv`.
Kawori does not depend on those directories; `kawori-services` supplies OpenRC
scripts and the installer/ISO removes `/etc/sv`, `/etc/runit` and `/var/service`
after package installation.

## Void package names for the desktop profiles

### Common

`NetworkManager`, `network-manager-applet`, `blueman`, `bluez`, `pipewire`,
`wireplumber`, `alsa-utils`, `alsa-pipewire`, `pavucontrol`, `polkit`,
`elogind`, `dbus`, `xdg-desktop-portal`, `xdg-desktop-portal-gtk`,
`dejavu-fonts-ttf`, `noto-fonts-ttf`.

### XFCE

`xfce4`, `xfce4-pulseaudio-plugin`, `xfce4-power-manager`,
`xfce4-notifyd`, `xfce4-screenshooter`, `xfce4-terminal`, `thunar`,
`lightdm`, `lightdm-gtk-greeter`, `xorg-minimal`, `firefox`.

### KDE Plasma 6

`kde-plasma`, `plasma-nm`, `plasma-pa`, `bluedevil`, `polkit-kde-agent`,
`xdg-desktop-portal-kde`, `dolphin`, `konsole`, `sddm`, `firefox`.

### Cinnamon

`cinnamon`, `nemo`, `gnome-terminal`, `lightdm`, `lightdm-gtk-greeter`,
`xdg-desktop-portal-gtk`, `firefox`.

### MATE

`mate`, `mate-extra`, `mate-polkit`, `lightdm`, `lightdm-gtk-greeter`,
`firefox`.

### LXQt

`lxqt`, `qterminal`, `lxqt-policykit`, `lightdm`,
`lightdm-gtk-greeter`, `firefox`.

### niri

`niri`, `greetd`, `tuigreet`, `seatd`, `xwayland-satellite`, `yambar`, `foot`,
`fuzzel`, `swaybg`, `swaylock`, `swayidle`, `grim`, `slurp`, `wl-clipboard`,
`xdg-desktop-portal-wlr`, `polkit-gnome`.

> `waybar` is **not** in Void's binary repo at the pinned date. `yambar` is the
> default bar; waybar can be added to the overlay later.

### Hyprland (experimental)

`hyprland`, `hyprpaper`, `hypridle`, `hyprlock`,
`xdg-desktop-portal-hyprland`, `greetd`, `tuigreet`, `seatd`, `yambar`, `foot`,
`fuzzel`, `swaybg`, `grim`, `slurp`, `wl-clipboard`, `polkit-gnome`.

Void has `hyprutils` and `hyprwayland-scanner` but **not** `hyprland`,
`hyprlang`, `hyprcursor`, `aquamarine`, `hyprgraphics`, `hyprpaper`, `hypridle`,
`hyprlock`, or `xdg-desktop-portal-hyprland`. This is a multi-package packaging
project; see `packages/hyprland/README.md`.

### dwm

`dwm`, `dmenu`, `st` (or `xterm`), `xorg-minimal`, `lightdm`,
`lightdm-gtk-greeter`, `picom`.

`dwm` is configured by editing `config.h` and rebuilding; the installer can only
install a default build. Document this in the profile.

### dwl (experimental)

`dwl`, `dmenu`, `foot`, `greetd`, `tuigreet`, `seatd`, `swaybg`, `swaylock`,
`grim`, `slurp`, `wl-clipboard`, `xdg-desktop-portal-wlr`, `polkit-gnome`.

`dwl` is not in Void; it needs an overlay template against `wlroots`.

## void-mklive assumptions to patch

`mklive.sh` is not init-agnostic:

- `enable_services()` checks `/etc/sv/<service>` and symlinks into
  `/etc/runit/runsvdir/default/`; it runs unconditionally with
  `agetty-tty1..6 udevd`. Workaround: set `DEFAULT_SERVICE_LIST=` in the
  environment and enable OpenRC services in `iso/postsetup.sh`.
- `dracut/vmklive/adduser.sh` sets autologin by editing
  `/etc/sv/agetty-tty1/conf`.
- `dracut/vmklive/getty-serial.sh` symlinks runit getty services.
- `dracut/vmklive/accessibility.sh` enables runit services for espeakup/brltty.
- `dracut/vmklive/nomodeset.sh` writes `down` files into `/etc/sv/<dm>`.
- `dracut/vmklive/locale.sh` edits `/etc/rc.conf` for the keymap.

Kawori overlays patched copies from `iso/dracut/vmklive/` onto a disposable
mklive tree before building.

## Emulator/tooling

Reference host: Artix Linux (OpenRC), x86_64.

- **QEMU/KVM** is the primary VM: `qemu-desktop`, `edk2-ovmf`, `swtpm`.
- **libvirt + virt-manager** for graphical management: `libvirt`,
  `libvirt-openrc`, `virt-manager`, `dnsmasq`, `openbsd-netcat`.
- **podman** is optional; the default build uses static XBPS + user namespaces,
  not a container.
- Artix service commands:
  `sudo rc-update add libvirtd default && sudo rc-service libvirtd start`.
- Add the user to `libvirt` and `kvm` groups.

## Licensing summary

- Kawori code: GPL-2.0.
- Void mklive: BSD-2-Clause (compatible).
- OpenRC: BSD-2-Clause (compatible).
- alpine-conf: MIT (compatible).
- Artix/Gentoo service scripts: GPL-2.0 (compatible; keep headers).
- dwl: GPL-3.0 upstream (do not relicense the template).
- Hyprland: BSD-3-Clause.
