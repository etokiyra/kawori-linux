# 0008 — Add a Hyprland profile with Caelestia and end-4

## Status

Accepted.

## Context

Artix packages Hyprland and the community maintains two complete Quickshell
desktops for it: Caelestia and end-4 (illogical-impulse). Both are distributed
as upstream dotfiles plus AUR packages, not as distro packages. Users expect a
working Hyprland option, but the two shells have different installers and
different theming paths.

## Decision

Add `hyprland` as an installer profile, online-only. The installer asks for one
shell:

- `caelestia`: install `caelestia-cli` with `rei`, then run
  `caelestia install --noconfirm --aur-helper yay`;
- `end4`: clone end-4/dots-hyprland and run its installer with the greeting,
  system update, Plasma integration, backups and system setup step skipped.

Kawori owns the OpenRC pieces the upstream scripts expect: greetd/tuigreet,
the `kawori-hyprland-session` wrapper around `start-hyprland`, `ydotoold`,
`i2c-dev`, `uinput`, the user groups and the uv Python environment. The
Hanami rice is applied at first login. Caelestia gets a static `hanami` scheme
copied into its package data; end-4 regenerates a palette from the Hanami
wallpaper with `matugen`.

The offline ISO still installs only `none`, so this profile requires network
access.

## Consequences

- The installer grows a second prompt for Hyprland and a long post-install
  step that downloads AUR packages.
- A failed shell install is retryable with `kawori-hyprland-setup`.
- The Arch `extra` repository is mandatory for this profile (`matugen`,
  `ydotool`, Hyprland portals).
- `yay-bin` is shipped in the Kawori repo so the upstream installers do not
  compile an AUR helper from source.
- Caelestia and end-4 upgrades remain upstream concerns; the installer pins
  nothing.
