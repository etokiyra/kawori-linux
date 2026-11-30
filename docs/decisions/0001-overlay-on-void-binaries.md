# ADR 0001: Overlay on Void binaries, not a full fork

- **Status:** accepted
- **Date:** 2026-11-30

## Context

Void does not package OpenRC, and `base-system` hard-depends on `runit-void`.
Kawori needs OpenRC, service scripts, branding, an installer and desktop
metapackages. Two broad strategies exist:

1. fork `void-packages` and rebuild the world with runit removed at package
   level;
2. consume Void's signed binary repos and maintain a small overlay repo.

A full fork gives maximum control but requires building and maintaining ~20k
templates, a large build farm, and constant merge work. The first bootable ISO
would be far away.

## Decision

Use **Void's glibc binary repositories as upstream** and maintain a small Kawori
XBPS overlay containing only:

- `openrc` and `base-system` replacement;
- `kawori-base`, `kawori-services`, `kawori-branding`, `kawori-session`;
- desktop metapackages;
- packages we must patch (starting with Hyprland/dwl).

Runit service directories installed by upstream packages are removed centrally
by the ISO/installer cleanup. Package-level removal is deferred until there is a
concrete reason to rebuild a package.

## Consequences

- Fast iteration and a realistic path to a first ISO.
- The installed system is binary-compatible with Void.
- Some `/etc/sv` files exist transiently until cleanup; package upgrades can
  reintroduce them (a trigger/cleanup service will handle this later).
- A future full fork remains possible: the overlay layout and pinned upstream
  commits make migration incremental.
