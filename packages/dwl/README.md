# dwl overlay

Kawori ships **dwl 0.9**, built against Void's `wlroots-0.20`.

- Upstream: <https://codeberg.org/dwl/dwl>
- License: GPL-3.0-or-later
- Source: `https://codeberg.org/dwl/dwl/archive/v0.9.tar.gz`

## Kawori config

`files/config.h` is based on dwl's default config with:

- Hanami colours (`#15171c` background, `#d45c92` focus)
- Super as `MODKEY`
- `foot` terminal
- `wofi --show drun` launcher
- Firefox on `Super+W`
- `Super+Q` close window, `Super+Shift+Q` quit

## Session

`dwl.desktop` runs:

```text
kawori-session kawori-dwl
```

The wrapper starts swaybg, Waybar and mako shortly after dwl comes up, then
execs `dwl`. greetd/tuigreet is used by the installer profile.

## XWayland

The package is built with XWayland support and the profile installs
`xorg-server-xwayland`. `kawori-dwl` also sets `MOZ_ENABLE_WAYLAND=1` for
Firefox.

## Testing status

The package builds and is included in the local repo. A graphical dwl session
still needs a QEMU/hardware smoke test for DRM/GBM, EGL, seatd, the Waybar
`dwl/tags` module and the keybinds.
