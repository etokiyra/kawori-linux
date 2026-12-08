# Services

Kawori uses **OpenRC** as PID 1. Void binary packages may ship runit service
directories under `/etc/sv`; those files are not used and do not make a service
available on Kawori. A service works only when Kawori ships an OpenRC unit in
`packages/kawori-services/files/init.d/`.

Do not try to mechanically translate runit `run` scripts. Prefer an existing
OpenRC unit from Artix, Gentoo or Alpine, adapt it to Void paths, and test it.

## Core services

These are part of the supported base system.

| Service | Package | Runlevel | Notes |
| --- | --- | --- | --- |
| `udev` | `eudev` | sysinit | Includes `udev-trigger` and `udev-settle`. |
| `dbus` | `dbus` | default | System bus. |
| `elogind` | `elogind` | default | Session and seat management. |
| `NetworkManager` | `NetworkManager` | default | Wired, Wi-Fi and DHCP. |
| `bluetoothd` | `bluez` | default | Enabled by the installer unless Bluetooth is disabled. |
| `chronyd` | `chrony` | default | NTP. |
| `cronie` | `cronie` | default | Cron. |
| `acpid` | `acpid` | default | ACPI events. |
| `agetty.tty1` … `agetty.tty6` | `openrc`/`kawori-services` | default | Text consoles. `tty2` is disabled for greetd profiles. |
| `lightdm` | `lightdm` | default | XFCE, Cinnamon, MATE, LXQt, dwm. |
| `sddm` | `sddm` | default | Plasma. |
| `greetd` | `greetd` | default | niri, Hyprland, dwl. Runs on VT2. |
| `seatd` | `seatd` | default | Wayland seat management. |
| `sshd` | `openssh` | optional | Installed but not enabled by default. |

`polkitd` is D-Bus-activated in normal desktop use. Kawori also ships an
explicit `polkitd` unit for users who prefer to start it as a service.

For niri, Hyprland and dwl, `greetd` owns VT2 and `agetty.tty2` is removed from
the default runlevel. `agetty.tty1` stays available as a recovery console.
Having a getty and greetd share a VT causes duplicated and missing input.

## Optional services

These are installed by Kawori only when the matching package is present. They
are not enabled by default.

| Service | Package | Notes |
| --- | --- | --- |
| `smartd` | `smartmontools` | Requires a smartd configuration to do useful work. |
| `rsyncd` | `rsync` | Fails unless `/etc/rsyncd.conf` exists. |
| `fancontrol` | `lm_sensors` | Fails unless `/etc/fancontrol` exists. |
| `dmeventd` | `device-mapper` | For LVM event monitoring. |
| `uuidd` | `util-linux` | UUID generation daemon. |
| `cupsd` | `cups` | Printing. |
| `avahi-daemon` | `avahi` | mDNS/DNS-SD discovery. |
| `polkitd` | `polkit` | Optional explicit policykit daemon. |

## VM guest services

These are useful when Kawori runs under QEMU/KVM but are not enabled by default.

| Service | Package | Notes |
| --- | --- | --- |
| `spice-vdagentd` | `spice-vdagent` | Host/guest clipboard and display integration. |
| `qemu-ga` | `qemu-ga` | QEMU guest agent. |

`run-vm.sh` enables the host side of the clipboard channel and forwards SSH to
the guest. The guest still needs the packages and services above.

## Intentionally handled elsewhere

- `wpa_supplicant` — NetworkManager starts it as needed for Wi-Fi.
- `alsa` — PipeWire owns audio in user sessions.
- `udevd` — Kawori uses its own `udev` OpenRC unit.
- `iptables` / `ip6tables` — no firewall policy has been chosen yet.

## Adding a service

1. Check whether Artix, Gentoo or Alpine already has an OpenRC unit.
2. Adapt paths and dependencies to Void/Kawori.
3. Test `start`, `stop`, `restart`, `status`, boot ordering and failure cases.
4. Add the file to `packages/kawori-services/files/init.d/`.
5. Add it to the list in `packages/kawori-services/template`.
6. Rebuild `kawori-services`, re-sign the repository and update this table.
7. Do not enable it by default unless it is part of the core system.

The installer and live-image postsetup scan `/etc/sv` before removing runit
leftovers and warn about any service that has no matching OpenRC unit. The
intentionally ignored names are `alsa`, `udevd`, `wpa_supplicant`, `iptables`
and `ip6tables`.
