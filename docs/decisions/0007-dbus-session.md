# 0007 — Guarantee a D-Bus session for every desktop

## Status

Accepted.

## Context

Kawori runs OpenRC, so there is no `systemd --user` to provide a session bus.
X11 sessions started through the distribution `Xsession` usually pick up
`/etc/X11/xinit/xinitrc.d/80-dbus.sh`, but that depends on `dbus-launch`,
does not cover SDDM's Wayland path, and is easy to lose when a display manager
changes its defaults. Desktops without `DBUS_SESSION_BUS_ADDRESS` break
notifications, portals, polkit agents and user services.

## Decision

Ship three small session wrappers in `kawori-session` and point the display
managers at them:

- LightDM: `session-wrapper=/usr/bin/kawori-lightdm-session`;
- SDDM X11: `SessionCommand=/usr/bin/kawori-sddm-x11-session`;
- SDDM Wayland: `SessionCommand=/usr/bin/kawori-sddm-wayland-session`.

Each wrapper runs `dbus-run-session` when `DBUS_SESSION_BUS_ADDRESS` is empty,
then delegates to the distribution's `Xsession` or `wayland-session` so
profile and `xinitrc.d` handling stays intact. The existing `kawori-session`
helper remains for manual and window-manager sessions.

## Consequences

- Every supported desktop gets a session bus on OpenRC.
- `dbus-run-session` owns the bus lifetime; when the desktop exits, the bus
  exits with it.
- The wrapper is a single point to add future session setup.
