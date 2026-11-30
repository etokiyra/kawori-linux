# Hyprland overlay (not yet implemented)

Hyprland and most of its stack are **not** in Void's binary repository at the
pinned date. This directory is a placeholder for the packaging work.

Already in Void:

- `hyprutils`
- `hyprwayland-scanner`

Missing and needed:

- `hyprland`
- `hyprlang`
- `hyprcursor`
- `aquamarine`
- `hyprgraphics`
- `hyprpaper`
- `hypridle`
- `hyprlock`
- `xdg-desktop-portal-hyprland`

## Packaging order

1. `hyprlang`
2. `hyprutils` (already upstream; use binary)
3. `aquamarine`
4. `hyprgraphics`
5. `hyprcursor`
6. `hyprland`
7. `hyprpaper`, `hypridle`, `hyprlock`
8. `xdg-desktop-portal-hyprland`

Use upstream release tarballs with pinned checksums, and build against Void's
`wlroots`/Wayland stack. Hyprland is BSD-3-Clause; keep the template license
accurate. Do not enable `kawori-desktop-hyprland` in `BUILD_ORDER` until all
dependencies build and the ISO boots with it.

Check for an existing community XBPS template first to avoid duplicating work.
