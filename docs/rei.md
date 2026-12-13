# rei

`rei` is Kawori's libalpm-backed package manager. It lives at `/usr/bin/rei`
and ships in the Kawori repository. The live image installs it alongside
pacman; on an installed system, install it with `pacman -S rei`.

It is **not** a wrapper around the `pacman` binary. `rei` talks to `libalpm`
directly, reads `/etc/pacman.conf` and mirrorlists itself, and shares pacman's
database (`/var/lib/pacman`) and package cache (`/var/cache/pacman/pkg`). Both
tools can be used on the same system.

## Commands

```sh
rei install firefox
rei remove firefox
rei sync
rei upgrade
rei update
rei search editor
rei info neovim
rei list
rei files neovim
rei owns /usr/bin/neovim
rei orphans
rei autoremove
rei clean
rei doctor
```

`rei sync` forces a full refresh of every configured repository. `rei update`
does that and then upgrades; `rei upgrade` upgrades from the databases already
on disk without touching them.

`rei install` also accepts local package files and the `--download-only`,
`--reinstall` and `--asdeps` flags. `--json` works on `search`, `info`, `list`,
`aur search` and `aur info`.

Every transaction prints a summary (installs, upgrades, reinstalls, removals and
total download size) before committing.

## Shortcuts

All shortcuts are lowercase, and one letter has one meaning:

```text
-i  install       -r  remove        -s  sync
-u  upgrade       -su update        -f  search
-q  info          -l  list          -p  files
-w  owns          -o  orphans       -or autoremove
-c  clean         -d  doctor

-ai aur install   -ab aur build
-af aur search    -aq aur info
```

Global flags: `-y/--yes`, `-n/--no-color`, `-v/--version`. AUR builds also
take `--no-sandbox` and `--skip-deps`.

## AUR packages

```sh
rei aur search example
rei aur info example
rei aur build example
rei aur install example
```

`rei aur install` resolves the whole plan first, including AUR-only
dependencies:

1. prints repository dependencies and AUR builds in dependency order;
2. clones and reviews every PKGBUILD in the plan;
3. installs the repository dependencies with one libalpm transaction;
4. builds each AUR dependency as the calling user and installs it with a small
   `sudo` handoff;
5. builds and installs the package you asked for.

Dependencies are marked `--asdeps`; only the requested package stays explicit.

AUR packages are community code. They are not tested by Kawori, may download
and execute arbitrary upstream code, may assume systemd, may fail, and can take
a long time to compile. `rei` shows the PKGBUILD and a risk report before every
build, and requires the package name for high-risk cases.

Do not run AUR builds as root. `rei` refuses by design. It builds with
`makepkg` as your user and elevates only the final libalpm installs.

The live image only checks `rei -n -v` and `rei -n -f bash` (see
`iso/rootfs-setup.sh`). The AUR path is not covered by that smoke test, so
treat the workflow above as untested on any given ISO.

## Elevation

System-changing commands self-elevate through `sudo` when run from an
interactive terminal:

```sh
rei -su
```

Set `REI_NO_ELEVATE=1` to disable this and run the command with `sudo`
yourself. AUR installs never run `makepkg` as root.

## Configuration

`rei` reads `/etc/pacman.conf` for repositories, mirrors, signature levels,
cache directories and `ParallelDownloads`. Optional rei settings live in
`/etc/rei/rei.conf` or `~/.config/rei/rei.conf`:

```toml
[downloads]
# parallel = 8

[aur]
# dir = "~/.cache/rei/aur"
# sandbox = true

[ui]
# color = "auto"   # auto, always, never
```

The AUR sandbox uses bubblewrap when it is installed and `sandbox = true`
(the default). If the sandbox cannot run, rei falls back to a normal user
build and says so.

## Troubleshooting

If rei reports `database is locked` (or `unable to lock database`), another
pacman or rei process may still be running. Check first:

```sh
pgrep -a -x pacman
pgrep -a -x rei
```

If neither is running, the lock is stale and can be removed:

```sh
sudo rm -f /var/lib/pacman/db.lck
```

`rei doctor` shows whether the lock file is present.

## Files

- `/usr/bin/rei` — the binary.
- `/etc/rei/rei.conf` — system defaults.
- `~/.config/rei/rei.conf` — per-user defaults.
- `/var/lib/pacman` — the shared libalpm database.
- `/var/cache/pacman/pkg` — the shared package cache.

`/etc/rei/rei.conf` is in `backup=()`, so pacman keeps local edits on upgrade.
The Kawori package is built from a pinned upstream commit; see
`packages/rei/PKGBUILD` for the current version and commit.

See the upstream project at <https://github.com/etokiyra/rei> for the full
documentation.
