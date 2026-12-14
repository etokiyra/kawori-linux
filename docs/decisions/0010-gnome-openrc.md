# 0010 — GNOME on OpenRC: spike Artix's libelogind packages

## Status

Rejected for now. The spike ran; Artix's GNOME 51 packages cannot start a
session, so the profile is not shipped.

## Context

Artix removed GNOME desktop support in September 2025. `gnome-session` 49
removed its non-systemd fallback, which is why the roadmap assumed a fork or a
pin to GNOME 48.

Current Artix `world` packages tell a different story:

- `gnome-session` 51.0, `gnome-shell` 51.2, `mutter` 51.2 and
  `gnome-settings-daemon` 51.1 depend on `libelogind`, not systemd.
- The AUR name `gnome-session-openrc` does not exist (AUR RPC returned
  `resultcount: 0` on 2026-12-14). A patch set would be ours to maintain.
- `gdm` also links elogind, but GDM is not required: LightDM can start a
  GNOME session.

## Decision

The spike used Artix `world` GNOME 51 with LightDM and
`lightdm-gtk-greeter`, no GDM, to test whether the libelogind packages work:

- `kawori-desktop-gnome` metapackage, online-only because the apps come from
  Arch `extra`;
- `/usr/bin/kawori-gnome-session` sets `XDG_CURRENT_DESKTOP=GNOME` and starts
  `gnome-session` through `kawori-session`, which provides the user D-Bus bus
  and PipeWire;
- the Hanami rice applies the GTK theme, icons, cursor, font and wallpaper
  through `gsettings`.

Result: the installed system reaches LightDM, but `gnome-session` fails with
`Failed to exec gnome-session-init-worker: No such file or directory`. Arch's
package ships that worker; Artix's `world` package does not. Providing an
`exit 0` shim removes that error, but the session then fails with
`A connection to the bus can't be made` and no `gnome-shell` starts.

Do not ship the profile. The next honest options are the roadmap's pin to
GNOME 48 or a maintained patch set; both are larger decisions and need owners.

## Consequences

- No GNOME profile is exposed in the installer.
- The research package and session wrapper were removed rather than shipped
  broken.
- Revisit only with a pin to GNOME 48 or a patch set with a named owner.
