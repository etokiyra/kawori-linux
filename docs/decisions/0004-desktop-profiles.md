# ADR 0004: Desktop/WM profiles

- **Status:** accepted
- **Date:** 2026-11-30

## Context

Kawori should preconfigure a few desktops/WMs without becoming a "one desktop"
distro. Void's binary repo has XFCE, Plasma 6, Cinnamon, MATE, LXQt, niri and
dwm, but not Hyprland or dwl. `waybar` is also missing from the pinned binary
repo.

## Decision

Ship installer profiles for:

- **XFCE** — default, X11, reliable without systemd;
- **KDE Plasma 6** — SDDM, plasma-nm, plasma-pa, Bluedevil;
- **Cinnamon**, **MATE**, **LXQt** — X11/GTK/Qt alternatives;
- **niri** — Wayland, greetd + tuigreet + seatd + yambar;
- **dwm** — X11, installed as a default build; users rebuild for customization;
- **Hyprland** — **experimental**, packaged by Kawori (large dependency stack);
- **dwl** — **experimental**, packaged by Kawori against wlroots.

Do **not** ship GNOME in v1. Its session/portal assumptions are systemd-shaped
and Artix has already dropped official GNOME support. Revisit only with a
dedicated effort.

## Consequences

- Nine profiles, two explicitly experimental.
- Hyprland and dwl need overlay packaging before their profiles can install;
  the metapackages are present but excluded from the default build.
- `waybar` is not in Void at the pinned date; niri/Hyprland default to `yambar`.
  Waybar can be added to the overlay later.
- Each profile needs its own display-manager/session configuration and a smoke
  test before release.
