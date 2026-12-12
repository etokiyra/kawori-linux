# Services

Kawori does not ship init scripts. It uses **Artix's native OpenRC service
packages** (`dbus-openrc`, `elogind-openrc`, `networkmanager-openrc`,
`bluez-openrc`, `lightdm-openrc`, `sddm-openrc`, and so on). Those packages are
pulled in by `kawori-base` and the desktop profiles. Writing another service
layer would be duplicate work with worse coverage.

## Enabled by the installer

| Service | Runlevel | Package |
| --- | --- | --- |
| `dbus` | `default` | `dbus-openrc` |
| `elogind` | `boot` | `elogind-openrc` |
| `NetworkManager` | `default` | `networkmanager-openrc` |
| `bluetoothd` | `default` | `bluez-openrc` |
| `acpid` | `default` | `acpid-openrc` |
| `cronie` | `default` | `cronie-openrc` |
| `chrony` | `default` | `chrony-openrc` |
| `lightdm` or `sddm` | `default` | `lightdm-openrc` / `sddm-openrc` |
| `spice-vdagentd` | `default` | `spice-vdagent-openrc` (VM option) |
| `qemu-guest-agent` | `default` | `qemu-guest-agent-openrc` (VM option) |

The Artix `openrc` package already ships the complete `sysinit`, `boot`,
`default` and `shutdown` skeleton, including `udev`, `udev-trigger`,
`keymaps`, `hostname`, `localmount`, `fsck`, `elogind` dependencies and
`agetty.tty1..6`. The installer only adds Kawori's services.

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
