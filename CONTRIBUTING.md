# Contributing to Kawori

Kawori is pre-alpha. Small, focused changes with a clear test story are much
more useful than large speculative rewrites.

## Ground rules

- **Do not add systemd.** This includes units, `systemctl` calls, sd-bus
  assumptions, and packages that hard-require systemd user sessions.
- **Keep the overlay small.** If a package works unmodified from Void's binary
  repo, do not rebuild it just to remove `/etc/sv` files. Handle runit leftovers
  in one place (see `packages/kawori-services` and the installer) until a
  package genuinely needs patching.
- **Use GPL-2.0-compatible code.** Artix/Gentoo service scripts are GPL-2.0;
  Alpine's `alpine-conf` is MIT. Keep copyright headers when adapting scripts.
- **Never put destructive installer code behind a default path.** The installer
  must default to a dry-run/plan. Destructive steps require an explicit flag and
  a confirmation.
- **Test in QEMU.** A change to init, services or the installer is not done until
  it has been booted in a VM.

## Development flow

```sh
./scripts/check-host.sh
./scripts/fetch-upstream.sh
./scripts/bootstrap.sh
./scripts/build-packages.sh
sudo ./iso/build-iso.sh
./scripts/vm/run-vm.sh
```

## Package conventions

- Put overlay packages in `packages/<pkgname>/`.
- The directory name must match `pkgname` in `template`.
- Use `metapackage=yes` for dependency-only packages.
- Add a short comment at the top explaining why the package exists in Kawori.
- Pin versions and checksums; never build from an unpinned branch.
- Keep service scripts in `kawori-services` until a package needs its own
  private service unit.

## Commit messages

Use a conventional-ish subject:

```
openrc: add initial xbps template
services: add elogind and NetworkManager scripts
installer: add disk plan and profile loader
docs: record void-mklive runit assumptions
```

## License

By contributing, you agree your changes are licensed under GPL-2.0 (code) and
CC-BY-SA-4.0 (documentation), unless a file says otherwise.
