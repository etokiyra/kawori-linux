# Packaging and Void source integration

Kawori's overlay is deliberately small. If an unmodified Void binary works, use
it. Patch or rebuild a package only when there is a concrete reason.

## The `kawori-src` helper

`scripts/kawori-src.sh` bridges the pinned `void-packages` tree and the Kawori
overlay.

```sh
./scripts/kawori-src.sh list
./scripts/kawori-src.sh import NetworkManager
$EDITOR packages/NetworkManager/template
./scripts/kawori-src.sh build NetworkManager
```

Commands:

| Command | Purpose |
| --- | --- |
| `import <pkg> [--force]` | Copy `vendor/void-packages/srcpkgs/<pkg>` into `packages/<pkg>` so you can patch it. |
| `build <pkg>...` | Build selected package(s) with xbps-src, refresh and sign the local repo. |
| `all` | Build the normal `packages/BUILD_ORDER`. |
| `shell` | Enter the xbps-src chroot. |
| `update` | Fetch/check out the pinned upstreams and bootstrap xbps-src. |
| `list` | List Kawori overlay packages. |

`build` forces a repo re-index (`xbps-rindex -a -f`) and re-signs packages, so
the ISO installer cannot see a stale SHA-256.

## Workflow: patch an upstream package

```sh
./scripts/kawori-src.sh import NetworkManager
# edit packages/NetworkManager/template and files/
./scripts/kawori-src.sh build NetworkManager
./scripts/verify-repo.sh
sudo env KAWORI_SERIAL=1 ./iso/build-iso.sh
```

The build script copies every `packages/*/template` into the disposable
`vendor/void-packages/srcpkgs/` tree before building. The vendored tree is
git-ignored; only `packages/` is versioned.

## Template rules

- Directory name must equal `pkgname`.
- Use `${FILESDIR}/...` in `do_install`; relative `files/...` paths are not
  reliable from the build directory.
- xbps-src disables globbing in templates. List files explicitly instead of
  `for f in files/init.d/*`.
- Do not use `replaces=` for per-file overrides. XBPS treats it as whole-package
  replacement. Stage files under `/usr/share/kawori/` and apply them from an
  `INSTALL` hook if they conflict with `base-files`/`openrc`.
- Keep `conf_files` limited to files the package actually owns.
- Pin `version`, `distfiles` and `checksum`.
- Keep GPL-2.0 compatibility and preserve upstream copyright headers.

## Local repo and signing

`build-packages.sh` produces `build/repo/` with:

- `*.xbps` packages
- `*.xbps.sig2` signatures
- `x86_64-repodata`
- a `<fingerprint>.plist` public key in `build/keys/`

The repo is signed with `KAWORI_SIGN_KEY` if set, otherwise a generated dev key
at `build/keys/kawori-dev.pem`. The ISO carries the repo and key; the installer
copies both into the target.

## When to rebuild vs patch

Use a Void binary unchanged when:

- it works under OpenRC/elogind;
- its `/etc/sv` leftovers are removed by the installer/ISO cleanup;
- its init script is supplied by `kawori-services`.

Patch/rebuild when:

- it hard-depends on runit or systemd;
- it needs a non-default compile-time option;
- its service cannot be represented by a wrapper script;
- it is a Kawori-only package (Hyprland, dwl, waybar, etc.).

## Remote repo

The remote repo is static files served from the website:

```conf
repository=https://kaworilinux.org/repo
```

Publish it with:

```sh
./scripts/publish-repo.sh
```

The script verifies and copies `build/repo` into
`~/Projects/etokiyra.github.io/site/repo`, including the public key and a small
index page. Commit and push the website repo to deploy it.

The target gets both:

```conf
repository=/var/db/kawori/repo
repository=https://kaworilinux.org/repo
```

so the local snapshot works offline and the remote repo handles updates. The
installer checks whether the remote host is reachable and falls back to the ISO
snapshot if it is not.
