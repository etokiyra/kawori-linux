# 0005 — Networking, audio and Bluetooth from Artix packages

## Status

Accepted.

## Context

Artix already packages NetworkManager, wpa_supplicant, PipeWire,
WirePlumber, BlueZ and their OpenRC services. Kawori only needs to choose
defaults and start the user-session pieces.

## Decision

- **Network:** NetworkManager with its internal DHCP client and the
  wpa_supplicant backend. `dhcpcd` is not installed as a service.
- **Audio:** PipeWire, `pipewire-pulse`, `pipewire-alsa` and WirePlumber,
  started in the user session (`kawori-audio` autostart or `kawori-session`).
- **Bluetooth:** BlueZ with `bluetoothd` enabled by default.
- **VM:** `spice-vdagent` and `qemu-guest-agent` are optional installer extras.

The Kawori NetworkManager drop-in disables Wi-Fi powersave and keeps DHCP
internal.

## Consequences

- No Kawori daemon wrappers and no custom service scripts.
- Audio depends on the desktop honouring XDG autostart, or on a manual
  `kawori-session`.
- `/etc/kawori/no-audio` disables the user-session audio start.
