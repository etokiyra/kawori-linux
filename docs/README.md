# Kawori documentation

The docs are split by what you are trying to do. This file is the index; the
project README is [`../README.md`](../README.md).

## Using Kawori

- [`commands.md`](commands.md) — the command cheat sheet for the live image,
  installer and installed system.
- [`desktop.md`](desktop.md) — desktop profiles, the Hanami rice, light/dark and
  the session wrappers.
- [`rei.md`](rei.md) — the `rei` package manager, its shortcuts and the AUR
  workflow.
- [`services.md`](services.md) — which OpenRC services the installer enables and
  which ones stay manual.
- [`branding.md`](branding.md) — the Hanami mark, palette, console identity and
  boot splash.

## Building

- [`build.md`](build.md) — host requirements and the ISO build.
- [`packaging.md`](packaging.md) — building and signing the Kawori package
  repository.
- [`testing.md`](testing.md) — the test checklist and VM helpers.
- [`upstream-assets.md`](upstream-assets.md) — the pinned Artix base image and
  upstream assets.

## Internals and reference

- [`architecture.md`](architecture.md) — layers, boot chain, installed system
  and known risks.
- [`voice.md`](voice.md) — how Kawori writes for the website, docs and terminal.

## Decisions

- [`decisions/0001-artix-overlay.md`](decisions/0001-artix-overlay.md) — build on
  Artix with a small Kawori overlay.
- [`decisions/0002-openrc-init.md`](decisions/0002-openrc-init.md) — use Artix
  OpenRC as the init system.
- [`decisions/0003-installer-alpine-style.md`](decisions/0003-installer-alpine-style.md)
  — keep the prompt-driven installer CLI and port the backend.
- [`decisions/0004-desktop-profiles.md`](decisions/0004-desktop-profiles.md) —
  the desktop profile set.
- [`decisions/0005-networking-audio-bluetooth.md`](decisions/0005-networking-audio-bluetooth.md)
  — networking, audio and Bluetooth from Artix packages.
- [`decisions/0006-arch-repos.md`](decisions/0006-arch-repos.md) — enable Arch
  `extra`/`multilib` through `artix-archlinux-support`.
- [`decisions/0007-dbus-session.md`](decisions/0007-dbus-session.md) — guarantee a
  D-Bus session for every desktop.
- [`decisions/0008-hyprland-profile.md`](decisions/0008-hyprland-profile.md) — the
  Hyprland profile with Caelestia and end-4.
- [`decisions/0010-gnome-openrc.md`](decisions/0010-gnome-openrc.md) — why GNOME
  is not shipped in the current OpenRC profile set.

## Roadmap and changelog

- [`roadmap.md`](roadmap.md) — a pointer to the canonical roadmap.
- [`../ROADMAP.md`](../ROADMAP.md) — the full plan.
- [`../CHANGELOG.md`](../CHANGELOG.md) — what changed.
