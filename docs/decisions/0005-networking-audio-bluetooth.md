# ADR 0005: Networking, audio and Bluetooth defaults

- **Status:** accepted
- **Date:** 2026-11-30

## Context

Kawori replaces Void's `dhcpcd` + `wpa_supplicant` + runit networking stack with
NetworkManager, and provides PipeWire/WirePlumber and BlueZ out of the box.
OpenRC has no systemd-style user manager, so audio user services need a portable
starting mechanism.

## Decision

### Networking

- **NetworkManager is the only user-facing network manager.**
- NetworkManager uses its **internal DHCP client**; `dhcpcd` is not installed or
  enabled.
- v1 keeps NetworkManager's **`wpa_supplicant` backend**. Void's NetworkManager
  binary hard-depends on `wpa_supplicant`, and it is reliable. It is not exposed
  as a service and users do not configure it directly.
- `iwd` is installed as an option; switching to it requires:
  `wifi.backend=iwd` and enabling the `iwd` OpenRC service. This is documented,
  not default.
- `NetworkManager` provides the OpenRC virtual `net`, so `netmount` works.

### Audio

- PipeWire + WirePlumber are **user-session** services.
- `kawori-session` starts them (after a D-Bus session) before exec'ing the
  desktop/WM; `/etc/xdg/autostart` links cover desktops that honour XDG
  autostart.
- No system-wide PipeWire service and no systemd user units.

### Bluetooth

- BlueZ is installed and `bluetoothd` is a system OpenRC service.
- Blueman is the default GUI; Plasma uses Bluedevil.
- Bluetooth is enabled at boot; VMs without an adapter simply report no
  controller.

## Consequences

- Users see one network UI (`nmcli`, `nm-applet`, `plasma-nm`, `nm-tray`).
- A future rebuild of NetworkManager could remove the `wpa_supplicant`
  dependency and make iwd the default; not a v1 requirement.
- Audio depends on the session wrapper. Minimal WMs must be launched through
  `kawori-session` (or an equivalent user-service setup) to get sound.
