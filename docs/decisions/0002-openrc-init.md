# ADR 0002: Use openrc-init as PID 1

- **Status:** accepted
- **Date:** 2026-11-30

## Context

OpenRC is not a PID 1 by itself in the traditional model; it normally runs under
SysVinit or busybox init. OpenRC 0.44+ ships `openrc-init`, a small PID 1 that
starts OpenRC's runlevels and handles shutdown/reboot via `openrc-shutdown`.

Void's base is glibc + dash + merged `/usr`; Artix Linux already demonstrates
`/sbin/init -> openrc-init` with no `/etc/inittab` and gettys as OpenRC services.

Options:

1. `openrc-init` as PID 1 (Artix model);
2. busybox init + `/etc/inittab` (Alpine model);
3. SysVinit + inittab running OpenRC.

## Decision

Use **`openrc-init` as PID 1**. The `openrc` package installs
`/usr/bin/openrc-init` and a `/usr/bin/init` symlink; `/sbin/init` resolves via
Void's `/sbin -> /usr/bin` symlink. Gettys are OpenRC services
(`agetty.tty1..6`), not inittab entries.

## Consequences

- No busybox or SysVinit dependency.
- Shutdown/reboot uses `openrc-shutdown`; dracut's shutdown path must be tested.
- Autologin is a `/etc/conf.d/agetty.ttyN` change, not an inittab edit.
- We must ship agetty symlinks/`conf.d` files ourselves because OpenRC only
  creates them when built with `-Dsysvinit=true` (which we do not want).
