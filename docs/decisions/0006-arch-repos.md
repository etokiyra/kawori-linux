# 0006 — Enable Arch `extra`/`multilib` through artix-archlinux-support

## Status

Accepted.

## Context

Artix's own repositories are smaller than Arch's. Some packages Kawori users
expect are only in Arch `extra` or `multilib`. Artix provides
`artix-archlinux-support` for exactly this: it installs the Arch keyring and
mirrorlist and supplies dummy `systemd`/`libsystemd` providers so Arch packages
can be installed.

## Decision

- Install `artix-archlinux-support`, `archlinux-keyring` and
  `archlinux-mirrorlist` in the live image and in the target.
- Add `[extra]` and `[multilib]` to `pacman.conf` **after** the Artix
  repositories, so Artix packages win when both provide one.
- Populate the Arch keyring during the ISO build and again in the target.
- Keep `--no-arch-repos` as an escape hatch for a target that should stay
  Artix-only.

## Consequences

- Package availability improves without forking Artix.
- Arch packages that genuinely require systemd may install but not work; they
  are best-effort.
- The package set and keyring grow, and repository conflicts must be resolved
  with normal pacman rules (Artix first).
