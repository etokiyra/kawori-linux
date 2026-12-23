# Services

Kawori uses **Artix's native OpenRC service packages** (`dbus-openrc`,
`elogind-openrc`, `networkmanager-openrc`, `bluez-openrc`, `lightdm-openrc`,
`sddm-openrc`, and so on), pulled in by `kawori-base` and the desktop profiles.
The one current exception is `ydotoold`: upstream ships only a systemd user
unit, so `kawori-desktop-hyprland` provides a small OpenRC script. Kawori does
not maintain a second general service layer.

## Enabled by the installer

| Service | Runlevel | Package | When |
| --- | --- | --- | --- |
| `dbus` | `default` | `dbus-openrc` | always |
| `elogind` | `boot` | `elogind-openrc` | always |
| `NetworkManager` | `default` | `networkmanager-openrc` | always |
| `acpid` | `default` | `acpid-openrc` | always |
| `cronie` | `default` | `cronie-openrc` | always |
| `chrony` | `default` | `chrony-openrc` | always |
| `bluetoothd` | `default` | `bluez-openrc` | unless Bluetooth is disabled |
| `lightdm` | `default` | `lightdm-openrc` | XFCE, Cinnamon, MATE, LXQt |
| `sddm` | `default` | `sddm-openrc` | Plasma |
| `greetd` | `default` | `greetd-openrc` | Hyprland and COSMIC |
| `ydotoold` | `default` | shipped by `kawori-desktop-hyprland` | Hyprland |
| `modules` | `boot` | `openrc` | Hyprland (`i2c-dev`, `uinput`) |
| `spice-vdagentd` | `default` | `spice-vdagent-openrc` | `--vm-guest` |
| `qemu-guest-agent` | `default` | `qemu-guest-agent-openrc` | `--vm-guest` |

`PROFILE=none` enables no display manager. The installer also disables
`hwclock` on the target when it detects a hypervisor; the live image disables it
for the same reason.

The Artix `openrc` package already ships the complete `sysinit`, `boot`,
`default` and `shutdown` skeleton, including `udev`, `udev-trigger`,
`keymaps`, `hostname`, `localmount`, `fsck`, `elogind` dependencies and
`agetty.tty1..6`. The installer only adds Kawori's services.

## Installed but not enabled

`polkit` is a dependency of `kawori-base`, but the installer does not enable a
`polkitd` service. Authentication agents come from the desktop profile
(`polkit-gnome`, `polkit-kde-agent`, `lxqt-policykit`, `mate-polkit`). If you
need the system polkit daemon, install the matching OpenRC service package and
enable it yourself. Kawori does not ship one.

## Not system services

PipeWire and WirePlumber are per-user session services. OpenRC has no
systemd-style user manager, so Kawori starts them in one of two ways:

- `kawori-audio` from `/etc/xdg/autostart/kawori-audio.desktop` in a full
  desktop session;
- `kawori-session <command>` for manual or window-manager sessions.

Create `/etc/kawori/no-audio` to disable both paths.

## D-Bus

The display managers are pointed at Kawori wrappers
(`kawori-lightdm-session`, `kawori-sddm-x11-session`,
`kawori-sddm-wayland-session`) that run `dbus-run-session` when
`DBUS_SESSION_BUS_ADDRESS` is not set, then delegate to the normal
`Xsession`/`wayland-session`. This provides the user bus without
`systemd --user`.

## Common commands

```sh
rc-status
rc-service NetworkManager status
sudo rc-update add sshd default
sudo rc-service sshd start
```

## VM guest integration

The installer detects a hypervisor and enables `spice-vdagentd` and
`qemu-guest-agent` when `--vm-guest` is used (the default in a VM). This gives
clipboard sharing, resolution changes and graceful shutdown in QEMU.
