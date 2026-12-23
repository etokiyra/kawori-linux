# Packaging

Kawori uses ordinary **PKGBUILDs**. There is no XBPS template layer and no
source rebuild of the Artix package set. If a package can be a file list and a
`package()` function, it should be.

## Layout

```
packages/
  kawori-branding/PKGBUILD
  kawori-base/PKGBUILD
  kawori-session/PKGBUILD
  kawori-rice/PKGBUILD
  kawori-desktop-common/PKGBUILD
  kawori-desktop-xfce/PKGBUILD
  ...
```

Most packages are file-only packages or metapackages, but not all of them.
`rei` compiles Rust from a git source and needs `rust`, `cargo`, `pkgconf` and
`git`; `rias` and `yay-bin` ship prebuilt binaries. A full build therefore
needs `base-devel` plus that toolchain. `scripts/build-packages.sh` calls
`makepkg --nodeps`, so it does not install missing build dependencies for you;
run `make check` first.

Each `PKGBUILD` declares its own `license=` SPDX identifier. They are not all
the same: the branding assets are CC0-1.0, the rice mixes CC0-1.0 and
LGPL-2.0-or-later, the cursors are GPL-3.0-or-later, and `rei`, `rias` and
`yay-bin` are GPL-3.0-or-later. Read the package you are installing.

## Rules

- Follow Arch packaging conventions (`pkgname`, `pkgver`, `pkgrel`, `arch`,
  `depends`, `package()`).
- Do not depend on package **groups** in `depends=`; enumerate members instead.
  Pacman cannot resolve a group name as a dependency.
- Do not ship files owned by another package (`/usr/lib/os-release`,
  `/etc/pacman.conf`, init scripts). Use an install script or a libalpm hook.
- Prefer Artix packages over new Kawori packages. The overlay exists for
  identity, integration and metapackages, not for forking upstream.
- `kawori-desktop-*` packages are metapackages: their dependency list is the
  payload.
- Keep `install=` scripts short and idempotent.

## Desktop dependency split

`kawori-desktop-common` carries what every graphical profile needs:
`kawori-base`, `kawori-session`, `kawori-rice`, Mesa, the XDG portals,
`xdg-utils`, `blueman`, `pavucontrol` and the DejaVu/Noto fonts.

`kawori-desktop-x11` adds the X11-only layer: `xorg-server`, `xorg-xinit` and
`xf86-input-libinput`. XFCE, Plasma, Cinnamon, MATE and LXQt depend on it.
Plasma keeps Xorg because it still ships an X11 session. Hyprland does not use
`kawori-desktop-common` or `kawori-desktop-x11`; it pulls Wayland packages and
`xorg-xwayland` for X11 applications.

## Signing and the repository

`scripts/build-packages.sh`:

1. generates a development GPG key in `build/keys/gnupg` if needed;
2. runs `makepkg` for every package with `PKGDEST=build/repo.new`;
3. creates a detached signature for each package;
4. runs `repo-add --sign --key <fpr>`;
5. exports the public key as `build/repo.new/kawori.asc` and `.gpg`;
6. swaps `build/repo.new` into `build/repo` only after all of the above worked.

A failed build leaves the previous `build/repo` untouched.

`scripts/verify-repo.sh` checks every package signature, the database
signatures, that every package has a database entry, and that the fingerprint
in `kawori.asc` matches the signing key. `scripts/build-offline-repo.sh` also
verifies every package signature before it signs the offline index.

The ISO carries the repository at `/var/db/kawori/repo`. Installation uses
that snapshot first so the package set matches the image. After the last package
transaction, the installer leaves this remote-first configuration on the
target:

```ini
[kawori]
SigLevel = Required DatabaseOptional
Server = https://kaworilinux.org/repo
Server = file:///var/db/kawori/repo
```

Installed systems import the Kawori key with `pacman-key --add` and
`pacman-key --lsign-key`. The key fingerprint is shipped as
`/usr/share/kawori/kawori-keyid`. Missing keys or trust failures abort the
install; package verification never falls back to `TrustAll`.

## Versioning

- Use `pkgver=0.1.0` for Kawori's own pre-alpha packages. Packages derived from
  upstream keep the upstream version (`rei`, `rias`, `yay-bin`,
  `kawori-cursors`).
- Bump `pkgrel` for packaging changes that do not change content semantics.
- Bump `pkgver` when the user-visible payload changes.

## Adding a package

```sh
mkdir -p packages/kawori-example
$EDITOR packages/kawori-example/PKGBUILD
make packages
make verify-repo
```

Add the name to `packages/BUILD_ORDER` for documentation and to
`packages/README.md` if it needs explanation.

## Local testing

```sh
cd packages/kawori-rice
makepkg -f
bsdtar -tf kawori-rice-*.pkg.tar.zst | head
```

`makepkg -f` checks dependencies. `--nodeps` skips that check, which is what
the build script does; use it only when you know the toolchain is already
installed. Install a locally built package with `sudo pacman -U <file>`. Do
not test Kawori packages on a production system; use the VM. If a package installs but
the desktop or service does not work, that is a packaging bug you have found
early.
