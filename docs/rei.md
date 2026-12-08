# rei

`rei` is Kawori's small pacman front-end and opt-in AUR builder. It is
installed by the common profile and lives at `/usr/bin/rei`.

The name is arbitrary; it is not a replacement for pacman. Every operation maps
to a pacman or makepkg command, and `rei` prints the command it runs.

## Package commands

```sh
rei install firefox
rei remove firefox
rei update
rei search editor
rei info neovim
rei list
rei files neovim
rei owns /usr/bin/neovim
rei orphans
rei autoremove
rei clean
```

System-changing commands use `sudo` when `rei` is run as a normal user.

## AUR packages

```sh
rei aur install example
rei aur build example
rei build ./some-pkgbuild-dir
```

`rei aur install`:

1. clones `https://aur.archlinux.org/<package>.git` into
   `~/.cache/rei/aur/<package>` (override with `REI_AUR_DIR`);
2. runs `makepkg -s` as the calling user;
3. installs the resulting package with `pacman -U`.

`rei build <dir>` builds a local PKGBUILD directory and installs the result.

## AUR warning

AUR packages are community/third-party code. They are not tested by Kawori,
may download and execute arbitrary upstream code, may assume systemd, may fail,
and can take a long time to compile. `rei` warns before a build.

Do not run AUR builds as root. `rei` refuses by design.

## Configuration

- `/etc/rei/rei.conf` — system defaults.
- `~/.config/rei/rei.conf` — per-user defaults.

The only supported setting is `REI_AUR_DIR`, the AUR build directory.
