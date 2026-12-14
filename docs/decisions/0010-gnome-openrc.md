# 0010 — GNOME on OpenRC: spike Artix's libelogind packages

## Status

Proposed. `kawori-desktop-gnome` exists as an experimental profile; it is not
validated.

## Context

Artix removed GNOME desktop support in September 2025. `gnome-session` 49
removed its non-systemd fallback, which is why the roadmap assumed a fork or a
pin to GNOME 48.

Current Artix `world` packages tell a different story:

- `gnome-session` 51.0, `gnome-shell` 51.2, `mutter` 51.2 and
  `gnome-settings-daemon` 51.1 depend on `libelogind`, not systemd.
- The AUR name `gnome-session-openrc` does not exist (AUR RPC returned
  `resultcount: 0` on 2026-12-14). A patch set would be ours to maintain.
- `gdm` also links elogind, but GDM is not required: LightDM can start a
  GNOME session.

## Decision

Spike a profile from Artix `world` GNOME 51 with LightDM and
`lightdm-gtk-greeter`, no GDM:

- `kawori-desktop-gnome` metapackage, online-only because the apps come from
  Arch `extra`;
- `/usr/bin/kawori-gnome-session` sets `XDG_CURRENT_DESKTOP=GNOME` and starts
  `gnome-session` through `kawori-session`, which provides the user D-Bus bus
  and PipeWire;
- the Hanami rice applies the GTK theme, icons, cursor, font and wallpaper
  through `gsettings`.

Do not claim support. If `gnome-session` still calls systemd at runtime, fall
back to the roadmap's pin-or-wait options and record the exact failure.

## Consequences

- The profile is labeled experimental in the installer docs.
- It needs login, logout, suspend/resume, audio, Bluetooth, portals, XWayland,
  lock screen and reboot tests before it can be promoted.
- If the spike works, the maintenance surface is Artix's packages, not a
  Kawori patch set. That is the cheapest honest path.
