# Kawori packages

Each directory is an Arch/Artix `PKGBUILD`, built with makepkg and published
into the signed Kawori repository. The overlay is deliberately small:
branding, the installer, the session helpers, the rice, the desktop
metapackages and a few package helpers. Everything else comes from the Artix
repositories (`system`, `world`, `galaxy`, `lib32`).

Build them from the repository root:

```sh
make packages
```

Output packages and the signed repository index land in `build/repo`.

`packages/BUILD_ORDER` lists the intended order. With makepkg that order is
documentation, not a requirement: packages build independently, and
`scripts/build-packages.sh` signs and indexes them at the end.

## Layout

- `kawori-branding` — `os-release`, console identity, logos and the boot
  splash.
- `kawori-session` — the LightDM/SDDM session wrappers and the PipeWire
  autostart.
- `kawori-cursors` — Bibata Modern Ice.
- `kawori-rice` — Hanami wallpapers, colours, fonts and the GTK/KDE/XFCE
  defaults.
- `kawori-base` — the base metapackage plus the NetworkManager drop-in.
- `kawori-desktop-common` — shared desktop, portal, audio and font packages.
- `kawori-desktop-x11` — Xorg server, xinit and the X11 input driver.
- `kawori-desktop-{xfce,plasma,cinnamon,mate,lxqt,hyprland,cosmic,none}` —
  desktop profile metapackages.
- `kawori-installer` — the installer and its live-environment dependencies.
- `rei`, `rias`, `yay-bin` — package helpers built from upstream git or
  release tarballs.

## Backup files

Config files a user may edit belong in `backup=()`. pacman then keeps the local
version on upgrade and writes the new one as `.pacnew` instead of overwriting
it. Today that covers:

- `kawori-base`: `/etc/NetworkManager/conf.d/20-kawori.conf`;
- `kawori-rice`: the fontconfig, `kdeglobals`, three XFCE XML files and the
  rice autostart entry;
- `rei`: `/etc/rei/rei.conf`.

Add a path there when you start shipping a config file that users are expected
to change.

## Licenses

The repository's own code is GPL-2.0; see the root `LICENSE`. The PKGBUILDs
declare `GPL-2.0-or-later` for `kawori-installer` and `kawori-session`. The
desktop and base metapackages are `Public Domain`, branding and rice assets are
`CC0-1.0`, and bundled upstream files keep their own terms: Bibata cursors
`GPL-3.0-or-later`, the rice's LGPL pieces `LGPL-2.0-or-later`, and
`rei`/`rias`/`yay-bin` `GPL-3.0-or-later`. Read the `license=` line of the
PKGBUILD before reusing a file.

## Versions and pkgrel

Bump `pkgrel` for packaging-only changes: dependencies, install paths, build
flags. Reset it to 1 when `pkgver` changes, and bump `pkgver` when the payload
changes. `docs/packaging.md` has the full convention.

## Special build inputs

- `kawori-installer` copies `../../installer` into the package. Build it from
  a full checkout; copying only the PKGBUILD directory into a clean build root
  is not enough.
- `rei` builds from a pinned git commit with `cargo build --release --locked`.
  It needs `rust` (which provides cargo), `pkgconf` and `git`, and sets
  `options=('!lto')` because makepkg's global LTO breaks ring's assembly during
  the final link.
