# 0001 — Build on Artix and keep a small Kawori overlay

## Status

Accepted. Replaces the earlier Void/XBPS overlay decision.

## Context

The Void-based design required Kawori to package OpenRC itself, ship its own
PID 1 wrapper and maintain OpenRC service scripts for every daemon. Void has no
OpenRC service set, so that maintenance cost grew with every package Kawori
wanted to support. It also left Kawori with Void's smaller package set and no
AUR access.

## Decision

Kawori uses **Artix Linux** as its base:

- Artix `system`, `world`, `galaxy` and `lib32` repositories;
- pacman and makepkg;
- Artix's native OpenRC service packages;
- a small signed Kawori pacman repository for branding, the installer, session
  helpers, the rice and desktop metapackages.

Kawori does not fork Artix or rebuild its package set.

## Consequences

- The OpenRC fork and the hand-written service scripts are gone.
- Most packaging work disappears; Artix and the AUR cover the long tail.
- Kawori inherits Artix's rolling-release breakage and AUR/systemd edge cases.
- The installer, repo tooling and ISO builder had to be ported from
  XBPS/Void-mklive to pacman/Artix.
