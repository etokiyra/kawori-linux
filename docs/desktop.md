# Desktops and the rice

## Supported profiles

| Profile | Desktop | Session | Display manager |
| --- | --- | --- | --- |
| `xfce` (default) | XFCE 4.20 | X11 | LightDM |
| `plasma` | KDE Plasma 6 | Wayland/X11 | SDDM |
| `cinnamon` | Cinnamon | X11 | LightDM |
| `mate` | MATE | X11 | LightDM |
| `lxqt` | LXQt + Openbox | X11 | LightDM |
| `none` | No desktop | — | — |

The installer writes `/etc/lightdm/lightdm.conf.d/10-kawori.conf` with the
matching `user-session` for the four LightDM profiles. Plasma is selected in
SDDM. `none` installs the configured base system only: no desktop, no window
manager and no display manager.

## Window managers

Window managers are **not** installer profiles in v1. Artix packages Hyprland,
niri, sway, dwm and dwl, and `pacman -S` installs them, but Kawori does not ship
a tested rice, session wrapper or display-manager configuration for them. This
keeps the test matrix to five desktops plus the no-desktop profile.

## The rice

Every desktop profile depends on `kawori-desktop-common`, which depends on
`kawori-rice` and `kawori-cursors`. The rice provides:

- Hanami wallpapers in light and dark variants at 1920x1080, 2560x1440 and
  3840x2160 under `/usr/share/backgrounds/kawori`;
- Hanami colour schemes for Plasma (`KaworiHanami` and
  `KaworiHanamiLight`) and GTK overrides for the same palette;
- Papirus / Papirus-Dark icons and Arc / Arc-Dark GTK and window themes;
- Inter as the UI font and JetBrains Mono as the monospace font;
- Bibata Modern Ice cursors from `kawori-cursors`;
- `/etc/skel` defaults for GTK 3/4, LXQt, PCManFM-Qt and `.Xresources`;
- `/etc/xdg/xfce4/...` defaults for XFCE;
- `/etc/xdg/kdeglobals` for Plasma;
- `/usr/bin/kawori-rice-apply`, run from XDG autostart.

`kawori-rice-apply` calls `kawori-theme`, which detects the desktop and applies
the matching palette, wallpaper, icons, cursor and fonts:

- XFCE: `xfconf-query`;
- Cinnamon/MATE: `gsettings`;
- LXQt: `pcmanfm-qt` plus the LXQt configuration files;
- Plasma: `plasma-apply-lookandfeel`, `plasma-apply-colorscheme`,
  `plasma-apply-cursortheme`, `kwriteconfig6` and the wallpaper last.

It writes `~/.config/kawori/rice-applied` with a rice version so a new rice
release can re-apply once without overwriting later user changes.

## Light and dark

```sh
kawori-theme light
kawori-theme dark
kawori-theme auto
```

`auto` follows the desktop portal / GSettings / KDE colour-scheme preference.
`kawori-theme-watch` runs from the session and reapplies the Hanami palette and
wallpaper when the desktop switches between light and dark mode.

The older wallpaper command is still available:

```sh
kawori-wallpaper light
kawori-wallpaper dark
kawori-wallpaper auto
```

## Audio

`kawori-session` starts D-Bus, PipeWire and WirePlumber and then execs a
command. Full desktops use `/etc/xdg/autostart/kawori-audio.desktop` instead.
Create `/etc/kawori/no-audio` to opt out; the installer does this for
`--no-audio`.

## Desktop session and D-Bus

OpenRC has no `systemd --user` to provide a session bus, so Kawori's display
manager wrappers start one explicitly:

- LightDM: `session-wrapper=/usr/bin/kawori-lightdm-session`;
- SDDM X11: `SessionCommand=/usr/bin/kawori-sddm-x11-session`;
- SDDM Wayland: `SessionCommand=/usr/bin/kawori-sddm-wayland-session`.

The wrapper runs `dbus-run-session` when `DBUS_SESSION_BUS_ADDRESS` is empty,
then delegates to the distribution's `Xsession`/`wayland-session`. This keeps
the normal profile and `xinitrc.d` handling while guaranteeing that the desktop
gets `DBUS_SESSION_BUS_ADDRESS`.

Check it inside a desktop terminal:

```sh
echo "$DBUS_SESSION_BUS_ADDRESS"
dbus-send --session --print-reply --dest=org.freedesktop.DBus \
  / org.freedesktop.DBus.ListNames >/dev/null && echo dbus-ok
```

## Repositories

The installed system uses the Artix repositories plus Arch's `extra` and
`multilib`, which are enabled through `artix-archlinux-support`. Artix
repositories are listed first in `pacman.conf`, so an Artix package wins when
both provide one.
