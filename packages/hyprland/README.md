# Hyprland overlay

The Hyprland stack is built from templates adapted from
[`Makrennel/hyprland-void`](https://github.com/Makrennel/hyprland-void) at
commit `1ae3909` (Hyprland 0.49.0).

Packages in this overlay:

```text
aquamarine
glaze
hyprcursor
hyprgraphics
hypridle
hyprland
hyprland-protocols
hyprlang
hyprlock
libspng
sdbus-cpp
xdg-desktop-portal-hyprland
```

`hyprutils`, `hyprwayland-scanner`, `tomlplusplus` and the ordinary Wayland/X11
dependencies come from Void's binary repositories.

## Kawori changes

- `hyprcursor` and `hyprland` use `tomlplusplus-devel`, because Void splits the
  headers into the `-devel` subpackage.
- The `hyprland-devel` subpackage and header installation were removed; Kawori
  only ships the runtime compositor.
- The stack is built against Void's current `hyprutils` (`0.11.x`), not the
  older `0.7.1` from the upstream repository snapshot.
- `hyprpaper` is not required; Kawori's session uses `swaybg` for the wallpaper.

## Build order

`BUILD_ORDER` builds the stack before `kawori-desktop-hyprland`. The Hyprland
compile is the longest part of a full overlay build.

The Kawori profile starts it through:

```text
kawori-session kawori-hyprland
```

and the Hyprland config starts Waybar, mako and swaybg.

## Testing status

The packages build and are included in the local repo. A graphical Hyprland
session still needs a QEMU/hardware smoke test: DRM/GBM, EGL, greetd/tuigreet,
seatd, portals, and the Waybar modules.
