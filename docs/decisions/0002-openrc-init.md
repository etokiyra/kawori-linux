# 0002 — Use Artix OpenRC as the init system

## Status

Accepted.

## Context

Kawori's identity is "no systemd, OpenRC by default". Artix already ships
`openrc` as PID 1 (`openrc-init`), a complete runlevel skeleton and a
per-daemon `*-openrc` service package for every package that needs one. The
previous design reimplemented this on Void and could never keep up.

## Decision

Use Artix's OpenRC packages unchanged:

- `/sbin/init` is `openrc-init`;
- services are enabled with `rc-update`;
- Kawori ships **no** init scripts;
- PipeWire and WirePlumber start in the user session, not as system services.

## Consequences

- Boot ordering and service coverage follow Artix, not Kawori.
- The `openrc` package provides `sysinit`, `boot`, `default` and `shutdown`,
  including `agetty.tty1..6`, so the installer only adds Kawori's services.
- Debugging uses `rc-status`, `rc-service` and `/var/log/rc.log`.

## Status update (2026-12)

Still OpenRC, and Kawori still ships no init system of its own. One service
script has been added: `packages/kawori-desktop-hyprland/files/ydotoold.initd`,
because the Arch `ydotool` package only ships a systemd user unit. PipeWire and
WirePlumber remain user-session services.
