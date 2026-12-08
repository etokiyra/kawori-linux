# Building Kawori

The reference build host is Artix Linux (OpenRC) on x86_64. Other glibc distros
with user namespaces should work; xbps-src's supported path is "any recent Linux"
with the static XBPS tools.

## 1. Host prerequisites

```sh
sudo pacman -S --needed qemu-desktop edk2-ovmf swtpm libvirt libvirt-openrc \
  virt-manager dnsmasq openbsd-netcat podman
sudo rc-update add libvirtd default
sudo rc-service libvirtd start
sudo usermod -aG libvirt,kvm "$USER"
```

Log out/in after the group change. For BIOS-only VM testing, QEMU alone is
enough; OVMF is for UEFI tests.

`./scripts/check-host.sh` verifies the essentials without changing anything.

## 2. Fetch and pin upstreams

```sh
./scripts/fetch-upstream.sh
```

This creates `vendor/` (git-ignored) with:

- `void-packages` at the pinned commit;
- `void-mklive` at the pinned commit;
- `alpine-conf` at the pinned commit (reference only);
- static XBPS tools;
- optionally, the Void ROOTFS/ISO if `KAWORI_FETCH_IMAGES=1`.

All versions and checksums are in `upstream/versions.env`.

## 3. Bootstrap xbps-src

```sh
./scripts/bootstrap.sh
```

This puts `vendor/xbps-static/usr/bin` on `PATH` and runs:

```sh
cd vendor/void-packages
./xbps-src binary-bootstrap
```

xbps-src builds as your user (not root) using user namespaces. If your kernel
disables unprivileged user namespaces, enable them or use `bwrap`.

## 4. Build the overlay

```sh
./scripts/build-packages.sh
```

The script:

1. copies `packages/*/template` into `vendor/void-packages/srcpkgs/`
   (overwriting upstream `base-system`);
2. runs `./xbps-src pkg` for the packages in `packages/BUILD_ORDER`;
3. copies the resulting `.xbps` files into `build/repo`;
4. indexes the repo with `xbps-rindex -a`.

Verify the result:

```sh
./scripts/verify-repo.sh
```

Default build order:

```
openrc
kawori-services
kawori-branding
kawori-session
kawori-base
base-system
kawori-desktop-common
kawori-desktop-xfce
kawori-desktop-plasma
kawori-desktop-cinnamon
kawori-desktop-mate
kawori-desktop-lxqt
kawori-desktop-niri
kawori-desktop-dwm
```

All desktop profiles, including Hyprland and dwl, are built by default. The
Hyprland stack takes significantly longer to compile than the rest of the
overlay.

### Signing the repo

XBPS ignores unsigned repositories, so `build-packages.sh` always signs:

- if `KAWORI_SIGN_KEY` is set, it uses that RSA key;
- otherwise it generates a dev key at `build/keys/kawori-dev.pem`.

It also extracts the public key as `build/keys/<fingerprint>.plist` by doing a
throwaway `xbps-install -S` key import. `iso/build-iso.sh` copies that key into
the mklive keyring before installing packages, so the live rootfs trusts the
Kawori repo.

For production:

```sh
export KAWORI_SIGN_KEY="$HOME/.ssh/kawori-repo"
export XBPS_PASSPHRASE='...'   # or enter it interactively
./scripts/build-packages.sh
```

Keep the private key offline and publish only the `<fingerprint>.plist` public
key. The installer copies the live keyring and the local Kawori repo into the
target before the first target-side `xbps-install`.

### Publishing the remote repo

The installer and installed systems also use the signed repo at
`https://kaworilinux.org/repo`. Publish the current `build/repo` with:

```sh
./scripts/publish-repo.sh
cd ~/Projects/etokiyra.github.io
git add site/repo
git commit -m "repo: update Kawori packages"
git push
```

The script verifies the repo, replaces `site/repo`, copies the public key and
writes a small index page. The GitHub Pages workflow deploys it.

## 5. Build the ISO

```sh
sudo ./iso/build-iso.sh
```

Root is required for loop devices, mounts and mksquashfs. The script:

1. copies `vendor/void-mklive` to a disposable `build/mklive`;
2. installs the Hanami boot splash from `iso/assets/splash.png` and keeps the
   GRUB/Syslinux background enabled with black/white menu text;
3. overlays `iso/dracut/vmklive/` (OpenRC, root live login and serial patches);
4. creates a temporary include tree with `installer/` and the signed
   `build/repo` at `/var/db/kawori/repo`;
5. runs `mklive.sh` with:
   - `-b kawori-base`
   - `-r $PWD/build/repo`
   - `DEFAULT_SERVICE_LIST=" "` (disables runit service enabling; mklive's
     `:=` default means an empty string would not work)
   - `-x iso/postsetup.sh` (enables OpenRC services in the live rootfs)
6. writes `out/kawori-x86_64-<date>.iso`.

The live image finishes at a getty login prompt. Log in as `root` with password
`kawori`; the motd then points at `https://kaworilinux.org` and tells you to run
`kawori-install`. There is no default `kawori` live user, no autologin on the
normal boot entry, and the installer is not started automatically.

Useful environment variables:

| Variable | Meaning |
| --- | --- |
| `KAWORI_SERIAL=1` | Add `console=ttyS0,115200` to the kernel command line. |
| `KAWORI_KEEP_BUILD=1` | Keep mklive's build directory for debugging. |
| `KAWORI_OUT=path.iso` | Override output path. |
| `KAWORI_EXPERIMENTAL=1` | Kept for compatibility; all supported profiles are built by default. |

## 6. Run in QEMU

```sh
./scripts/vm/create-vm.sh          # creates build/vm/kawori.qcow2
./scripts/vm/run-vm.sh             # uses the newest out/*.iso
```

Useful options:

```sh
./scripts/vm/run-vm.sh --bios      # SeaBIOS instead of UEFI
./scripts/vm/run-vm.sh --serial    # serial console on stdio
./scripts/vm/run-vm.sh --iso path  # explicit ISO
```

The first boot should be tested with the serial console enabled; OpenRC output
is much easier to diagnose there. The live login is `root` / `kawori`.

## Debugging checklist

- **No `/sbin/init`:** confirm `openrc` installed `/usr/bin/openrc-init` and the
  `init` symlink; `/sbin` is a symlink to `/usr/bin` on Void.
- **Kernel panic after switch_root:** check dracut's `--omit systemd` path and
  that the rootfs actually contains `/usr/bin/openrc-init`.
- **No getty:** check `/etc/init.d/agetty.tty1` symlink and
  `/etc/runlevels/default/agetty.tty1`.
- **udev not running:** check `rc-status sysinit`; `udev` must be in `sysinit`.
- **D-Bus failures:** `/run/dbus` permissions, `/etc/machine-id`, and whether
  `dbus` is in `default` before `elogind`/`NetworkManager`.
- **NetworkManager inactive:** NM marks itself inactive until a connection
  exists; `nmcli` should still work. Check `rc-service NetworkManager status`.
- **Audio:** PipeWire is a *user* service; check `pgrep -a pipewire`,
  `wpctl status`, and `kawori-session` usage.
- **Runit leftovers:** `/etc/sv` and `/etc/runit` should be absent after the ISO
  postsetup/installer cleanup.

## Offline builds

xbps-src needs network for distfiles and official binary dependencies on the
first build. Cache them with `XBPS_CACHEDIR`/`hostdir` and reuse `vendor/`.
