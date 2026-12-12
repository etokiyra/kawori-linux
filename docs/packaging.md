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

Every package is either a file-only package or a metapackage. None of them
compile code, so `makepkg` needs no `base-devel` at build time for the overlay
itself.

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

## Signing and the repository

`scripts/build-packages.sh`:

1. generates a development GPG key in `build/keys/gnupg` if needed;
2. runs `makepkg` for every package with `PKGDEST=build/repo`;
3. creates a detached signature for each package;
4. runs `repo-add --sign --key <fpr>`;
5. exports the public key as `build/repo/kawori.asc` and `.gpg`.

`scripts/verify-repo.sh` checks every package signature, the database
signatures, the database entries and the public key.

The ISO carries the repository at `/var/db/kawori/repo`. The installer writes
this into the target's `/etc/pacman.conf`:

```ini
[kawori]
SigLevel = Required DatabaseOptional
Server = file:///var/db/kawori/repo
Server = https://kaworilinux.org/repo
```

Installed systems import the Kawori key with `pacman-key --add` and
`pacman-key --lsign-key`. The key fingerprint is shipped as
`/usr/share/kawori/kawori-keyid`.

## Versioning

- Use `pkgver=0.1.0` for the pre-alpha packages.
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

Install a locally built package with `sudo pacman -U <file>`. Do not test
Kawori packages on a production system; use the VM. If a package installs but
the desktop or service does not work, that is a packaging bug you have found
early.
