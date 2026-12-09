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
`kawori-rice`. The rice provides:

- Hanami wallpapers in light and dark variants at 1920x1080, 2560x1440 and
  3840x2160 under `/usr/share/backgrounds/kawori`;
- Arc-Dark and Papirus-Dark as the default GTK/icon themes;
- Adwaita and Noto/DejaVu font defaults;
- `/etc/skel` defaults for GTK 3/4, LXQt, PCManFM-Qt and `.Xresources`;
- `/etc/xdg/xfce4/...` defaults for XFCE;
- `/etc/xdg/kdeglobals` for Plasma;
- `/usr/bin/kawori-rice-apply`, run once per user from XDG autostart.

`kawori-rice-apply` detects the desktop and applies the wallpaper and theme:

- XFCE: `xfconf-query`;
- Cinnamon/MATE: `gsettings`;
- LXQt: `pcmanfm-qt --set-wallpaper`;
- Plasma: `plasma-apply-wallpaperimage`.

It writes `~/.config/kawori/rice-applied` so later logins do not overwrite the
user's changes. Delete that marker to re-apply the defaults.

## Light and dark wallpapers

```sh
kawori-wallpaper dark
kawori-wallpaper light
```

The preference is stored in `~/.config/kawori/wallpaper` and the rice marker is
removed so the next login applies it. Full desktops apply the change
immediately; log out and back in if the desktop does not.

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
