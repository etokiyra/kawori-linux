# Contributing to Kawori

Kawori is pre-alpha and maintained in spare time. Small, focused changes with a
clear test story are worth more than large speculative rewrites. If you are
unsure whether something is in scope, open an issue before writing a thousand
lines.

Read [`docs/voice.md`](docs/voice.md) before changing user-facing text. The
short version: write like a person, not a product page.

## Ground rules

- **Do not add systemd.** This includes units, `systemctl` calls and packages
  that hard-require a systemd user session.
- **Keep the overlay small.** If a package works unmodified from the Artix
  repositories, use it instead of packaging a copy. The overlay exists for
  branding, the installer, session helpers, the rice and metapackages.
- **Use Artix service packages.** Do not write new OpenRC init scripts unless
  the daemon has no `*-openrc` package; prefer `*-openrc` from Artix.
- **Use GPL-2.0-compatible code.** Keep copyright headers when adapting
  scripts.
- **Confirm before destroying data.** The normal installer is interactive and
  must not format anything before its explicit erase confirmation. `--dry-run`
  changes nothing; unattended erasure requires the explicit `--yes` flag.
- **Test in QEMU.** A change to the installer, services or ISO is not done
  until it has booted in a VM.

## Development flow

```sh
make check
make fetch
make packages
make offline-repo      # offline ISO only
sudo make iso          # or: sudo make iso-online
./scripts/vm/run-vm.sh
```

`make check` covers the host toolchain, including `rustc`, `cargo` and
`pkgconf` for the `rei` package. `make packages` runs `makepkg --nodeps`, so it
does not install missing build dependencies for you. Put environment variables
after `sudo`, not before it: `sudo KAWORI_SERIAL=1 ./iso/build-iso.sh`.

## Package conventions

- Put overlay packages in `packages/<pkgname>/` with a `PKGBUILD`.
- The directory name must match `pkgname`.
- Use a metapackage (`package() { :; }`) for dependency-only packages.
- Do not depend on package groups in `depends=`; enumerate members.
- Add a short comment at the top explaining why the package exists in Kawori.
- Never ship a file owned by another package. Use an install script or a
  libalpm hook.
- Pin external downloads and checksums; do not build from an unpinned branch.

## Testing

At minimum:

```sh
bash -n scripts/*.sh installer/kawori-install installer/lib/*.sh iso/*.sh
cd packages/<pkg> && makepkg -f
make verify-repo
```

Then boot the ISO in QEMU and run the relevant parts of
[`docs/testing.md`](docs/testing.md). "It built" is not a test. "It booted and
the smoke test passed" is closer.

## Commit messages

Use a conventional-ish subject:

```
packages: port kawori-rice to PKGBUILD
installer: bootstrap the target with pacman
iso: remaster the Artix base image
docs: describe the Artix base
```

Explain the why in the body if the diff does not make it obvious. Do not commit
generated build output.

## License

By contributing, you agree your changes are licensed under GPL-2.0 (code) and
CC-BY-SA-4.0 (documentation), unless a file says otherwise.
