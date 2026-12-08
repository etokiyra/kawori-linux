# rei

`rei` is Kawori's small XBPS helper and opt-in Void source-package builder. It
is installed by the common profile and lives at `/usr/bin/rei`.

The name is arbitrary; it is not a replacement for XBPS. Every operation maps
to an XBPS command, and `rei` prints the command it is about to run.

## Package commands

```sh
rei install firefox
rei remove firefox
rei update
rei search editor
rei info neovim
rei list
rei autoremove
rei clean
rei hold linux
rei unhold linux
```

System-changing commands use `sudo` when `rei` is run as a normal user.

## Source packages

```sh
rei install-src example2
rei build-src example2
rei src-init
rei src-update
```

`rei install-src`:

1. finds or clones a local `void-packages` tree;
2. bootstraps `xbps-src` if needed;
3. checks `srcpkgs/<package>/template`;
4. builds the package with `xbps-src pkg`;
5. installs the resulting `.xbps` package with `xbps-install`.

The build runs as the normal user. `rei` uses `sudo` only for the final
`xbps-install`.

The source tree is chosen in this order:

- `REI_VOID_PACKAGES`
- `VOID_PACKAGES_DIR` from `/etc/rei/rei.conf` or
  `~/.config/rei/rei.conf`
- `~/void-packages`
- `~/.local/share/rei/void-packages`
- the current directory, if it is a `void-packages` checkout

If no tree exists, `rei install-src` offers to clone
`https://github.com/void-linux/void-packages.git` into
`~/.local/share/rei/void-packages`.

## Source-package warning

Source packages are community/third-party code. They are not tested by Kawori,
may download and execute arbitrary upstream code, may fail, and can take a long
time to compile. `rei` always warns before a build and asks for confirmation
unless `--yes` is supplied.

Do not run `rei install-src` as root. It refuses by design.
