# Kawori desktop defaults

Every Kawori desktop and WM profile ships with a small, consistent first rice
instead of a bare upstream session.

## Shared assets

`kawori-rice` installs:

```text
/usr/share/backgrounds/kawori/kawori-dark-1920x1080.png
/usr/share/backgrounds/kawori/kawori-dark-2560x1440.png
/usr/share/backgrounds/kawori/kawori-dark-3840x2160.png
```

and per-user defaults under `/etc/skel`:

```text
~/.config/gtk-3.0/settings.ini
~/.config/gtk-4.0/settings.ini
~/.gtkrc-2.0
~/.Xresources
~/.config/foot/foot.ini
~/.config/waybar/
~/.config/wofi/
~/.config/rofi/
~/.config/dunst/
~/.config/mako/
~/.config/niri/
~/.config/hypr/
~/.config/lxqt/
~/.config/pcmanfm-qt/
```

`/etc/skel` is copied when the installer creates the first user, so a new
install gets the defaults automatically. Existing users can copy the files
manually or edit their own configuration.

## Theme

The shared GTK/Qt defaults are:

- GTK theme: `Arc-Dark`
- icon theme: `Papirus-Dark`
- cursor: `Adwaita`
- font: `Noto Sans 10`
- terminal: `foot`, dark Hanami colors

## Desktop environments

`kawori-rice-apply` runs once from XDG autostart and applies:

| Desktop | Wallpaper | Theme |
| --- | --- | --- |
| XFCE | `xfconf-query` backdrop | Arc-Dark + Papirus-Dark |
| Cinnamon | `gsettings` background | Arc-Dark + Papirus-Dark |
| MATE | `gsettings` background | Arc-Dark + Papirus-Dark |
| LXQt | `pcmanfm-qt --set-wallpaper` | skel `lxqt.conf` |
| Plasma | `plasma-apply-wallpaperimage` | Breeze Dark |

A marker at `~/.config/kawori/rice-applied` prevents it from overwriting the
user's choices on every login. Remove the marker to reapply the defaults.

The wallpaper defaults to dark. Choose the light version with:

```sh
kawori-wallpaper light
kawori-wallpaper dark
```

The setting is stored in `~/.config/kawori/wallpaper` and is used by the DE
helper and the niri/Hyprland/dwl/dwm session wrappers.

## Window managers

Wayland sessions are started through a small wrapper. niri and Hyprland launch
the wallpaper, bar and notification daemon from their own configs; the dwl
wrapper starts them shortly after the compositor comes up:

| WM | Session command | Bar | Notifications |
| --- | --- | --- | --- |
| niri | `kawori-session kawori-niri` | Waybar (`config-niri`) | mako |
| Hyprland | `kawori-session kawori-hyprland` | Waybar (`config-hyprland`) | mako |
| dwl | `kawori-session kawori-dwl` | Waybar (`config-dwl`) | mako |
| dwm | `kawori-session kawori-dwm` | dwm bar | dunst |

niri and Hyprland defaults:

- `Mod+Return` — `foot`
- `Mod+D` — `wofi --show drun`
- `Mod+Q` — close window
- `Mod+Shift+E` — exit
- `Mod+H/J/K/L` — focus
- `Mod+Shift+H/J/K/L` — move
- `Mod+1..6` — switch workspace
- `Mod+Shift+1..6` — move window to workspace

dwm uses the Kawori overlay build, not Void's default: Hanami bar colours,
`Super` as the modifier, `Super+Return` for `st`, `Super+D` for rofi,
`Super+W` for Firefox, and the usual dwm tag/layout bindings. `feh`, `dunst`,
`picom` and Xresources colors are started by the wrapper.

## Manual launch

```sh
kawori-session kawori-niri
kawori-session kawori-hyprland
kawori-session kawori-dwl
kawori-session kawori-dwm
```

## Hyprland and dwl packaging

Hyprland 0.49.0 is built from the `hyprland-void` templates against Void's
current `hyprutils`; dwl 0.9 is built against `wlroots-0.20`. Both profiles
are included in the local Kawori repo and can be selected in `kawori-install`.
The remaining work is GUI/hardware testing; their configs and session wrappers
are already installed by `kawori-rice`.
