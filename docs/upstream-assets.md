# Upstream assets

Kawori pins one upstream image and otherwise consumes the live Artix
repositories. Pinning the base is what makes a rebuild reproducible enough to
debug.

## Pinned Artix base image

The live ISO is a remaster of a specific Artix OpenRC image:

| Field | Value |
| --- | --- |
| Name | `artix-base-openrc-20261102-x86_64.iso` |
| URL | `https://download.artixlinux.org/iso/` |
| SHA-256 | `073d206b69c92cb3cb12848dce9886873fc868137b6cc2d9a724f4e14121dbc8` |
| Signature | `artix-base-openrc-20261102-x86_64.iso.sig` |

`upstream/versions.env` is the single source of truth; the scripts source it
instead of hardcoding these values. If the table and that file disagree, the
file wins.

`make fetch` downloads the image into `build/iso/` as a `.part` file and only
moves it into place after the SHA-256 matches. It checks the Artix GPG
signature when the Artix release key is in your GPG keyring: a bad signature is
fatal, a missing key is a warning because the pinned SHA-256 still matched.
`iso/build-iso.sh` re-verifies the base image hash before building. A custom `KAWORI_BASE_ISO`
is not pinned by `versions.env`, so it needs `KAWORI_ALLOW_UNVERIFIED_ISO=1`
when its hash differs from the pinned one.

Why remaster instead of building an archiso profile:

- the Artix kernel, initramfs, live-boot hooks and El Torito/hybrid boot layout
  are used unchanged;
- the build needs no full package download of the base system;
- the same image can be rebuilt offline after the first fetch, apart from the
  small set of packages installed in the chroot.

## Artix repositories

Kawori uses Artix's `system`, `world`, `galaxy` and `lib32` repositories from
whatever mirror `/etc/pacman.d/mirrorlist` selects. Kernels, Mesa, Xorg, the
desktops, PipeWire, BlueZ and the OpenRC service packages all come from there.

`artix-archlinux-support`, `archlinux-keyring` and `archlinux-mirrorlist` are
installed from the start, and Arch's `extra` and `multilib` repositories are
enabled in `pacman.conf` (Artix repos first). This gives access to packages
Artix does not carry. Arch packages that assume systemd are satisfied by
`artix-archlinux-support`'s dummy provider, but they may still not work
correctly without systemd; treat them as best-effort. `kawori-install
--no-arch-repos` disables the Arch repositories for a target.

## Kawori repository

The overlay is built from `packages/` and signed with a Kawori GPG key. The ISO
carries a local snapshot at `/var/db/kawori/repo`; the remote copy lives at
`https://kaworilinux.org/repo`.

## Reference build host

The build scripts assume an Artix/Arch host with pacman, makepkg, repo-add,
GPG, xorriso, one complete rootfs tool pair (`unsquashfs` and `mksquashfs`, or
`fsck.erofs` and `mkfs.erofs`), rust/cargo/pkgconf for `rei`, git, and QEMU.
See [`build.md`](build.md) for the package list.

## Licenses

Kawori distribution code is GPL-2.0 (see `LICENSE`). Package licenses vary
and each `PKGBUILD` declares them in `license=`; check the package before you
redistribute it. Documentation is CC-BY-SA-4.0 unless otherwise stated.
Upstream components retain their own licenses. Kawori is not affiliated with
Artix Linux, Arch Linux or Void Linux.
