# Kawori packages

Each directory is a standalone Arch/Artix `PKGBUILD`. Kawori's overlay is
deliberately small: it carries branding, the installer, the session helpers,
the rice and desktop metapackages. Everything else comes from the Artix
repositories (`system`, `world`, `galaxy`, `lib32`).

Build them with:

```sh
make packages
```

Output packages and the signed repository index land in `build/repo`.
