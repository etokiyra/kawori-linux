# 0004 — Support five desktops, no window managers in v1

## Status

Accepted, except for the Hyprland exception recorded in 0008.

## Context

The previous matrix included XFCE, Plasma, Cinnamon, MATE, LXQt, niri,
Hyprland, dwm and dwl. Every entry needed a rice, a session wrapper, a display
manager configuration and tests. Window managers also fail in ways that are
hard to separate from the VM (keyboard grabs, GPU-less compositing).

## Decision

Supported installer profiles in v1:

- XFCE (default)
- KDE Plasma 6
- Cinnamon
- MATE
- LXQt
- None (configured base system, no desktop or window manager)

Window managers are removed from the installer and from the rice. Artix still
packages Hyprland, niri, sway, dwm and dwl; users can install them manually.

## Consequences

- The test matrix shrinks to five desktops, one no-desktop profile, two
  firmware types and three filesystems.
- Kawori no longer promises a tested tiling-WM experience.
- Reintroducing a WM later needs a named owner and a QEMU test plan.

## Status update (2026-12)

The Hyprland exception from 0008 is now a real profile:
`packages/kawori-desktop-hyprland`, which also ships the greetd/tuigreet login
path. The other profiles are `packages/kawori-desktop-{xfce,plasma,cinnamon,mate,lxqt,none}`.
The rest of the decision stands.
