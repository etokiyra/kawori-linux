# Kawori XBPS overlay

These are source packages for the small Kawori repository. They are built
against the pinned `void-packages` tree in `vendor/void-packages`; the build
script copies each directory into `srcpkgs/` before invoking `xbps-src`.

## Rules

- Directory name == `pkgname`.
- Keep the overlay minimal. Only package what must differ from Void.
- Pin `version`, `distfiles`, and `checksum`. No branch builds.
- `metapackage=yes` for dependency-only packages.
- Service scripts live in `kawori-services` unless a package needs a private
  unit.
- Do not ship enabled runlevel symlinks; the installer/ISO enables services.
- Keep GPL-2.0 compatibility and preserve upstream copyright headers.

## Build order

See [`BUILD_ORDER`](BUILD_ORDER). Experimental packages are excluded unless
`KAWORI_EXPERIMENTAL=1` is set.

## Replacing an upstream package

`base-system/` intentionally has the same `pkgname` as Void's metapackage. The
build script overwrites the upstream template in the disposable clone. Keep our
version higher than upstream's (currently `0.200.0` vs `0.114`) so XBPS prefers
it.

## Adding a package

Use the helper to import an upstream Void template:

```sh
./scripts/kawori-src.sh import foo
$EDITOR packages/foo/template
./scripts/kawori-src.sh build foo
```

Or create a new template from scratch:

```sh
mkdir -p packages/foo
$EDITOR packages/foo/template
echo foo >> packages/BUILD_ORDER
./scripts/build-packages.sh
```

See [`docs/packaging.md`](../docs/packaging.md) for the full workflow.
