# Architecture

## Goals

Kawori is a glibc, x86_64, Artix-based distribution. The design goals are
narrow on purpose:

1. run **OpenRC** with no systemd;
2. use **pacman** and the Artix binary repositories;
3. make NetworkManager, PipeWire/WirePlumber, BlueZ, elogind, polkit and udev
   work out of the box;
4. ship a prompt-driven installer that can be read in one sitting; and
5. offer preconfigured desktop profiles without forcing one desktop.

The point is not to build a distro from scratch. The point is to make Artix
usable for people who do not want to assemble it themselves. Artix is a good
base with real sharp edges: uneven service coverage, AUR packages that assume
systemd, GRUB scripts that break in a chroot, XFS defaults that GRUB cannot
read, and package-set gaps. The installer, the session wrappers and the
packaging work around those instead of pretending they do not exist.

## Non-goals (v1)

- musl, aarch64, i686 or ARM images;
- systemd compatibility;
- forking Artix or rebuilding its package set;
- every window manager as an installer profile (Hyprland is the exception);
- secure boot signing and reproducible builds (tracked later).

GNOME and a Kawori kernel are not v1 blockers, but they are active post-1.0
tracks. See `ROADMAP.md` for the patched GNOME-on-OpenRC plan and the
`linux-kawori` kernel plan.

## Layers

### 1. Upstream Artix repositories

The ISO and installed system consume Artix's signed `system`, `world`,
`galaxy` and `lib32` repositories. This provides the kernel, Mesa, Xorg,
Plasma, XFCE, Cinnamon, MATE, LXQt, PipeWire, BlueZ, OpenRC and the per-daemon
`*-openrc` service packages without rebuilding them. Letting Artix maintain
that stack is the main reason Kawori exists as a small overlay instead of a
full-time packaging project.

Kawori also installs `artix-archlinux-support` (with `archlinux-keyring` and
`archlinux-mirrorlist`) and enables Arch's `extra` and `multilib` repositories
from the first sync. Artix repositories stay ahead of them in `pacman.conf`, so
an Artix package wins whenever both provide one; Arch fills the gaps that
Artix does not package. `--no-arch-repos` disables them for a target.

### 2. Kawori overlay repository

A small pacman repository built from `packages/`:

| Package | Role |
| --- | --- |
| `kawori-branding` | `os-release`, issue/motd, logos, splash and a libalpm hook that re-applies branding. |
| `kawori-base` | Base metapackage: services, networking, audio, Bluetooth, filesystem and boot tools. |
| `kawori-session` | User-session wrapper plus portable PipeWire autostart for full desktops. |
| `kawori-cursors` | Bibata Modern Ice cursor theme. |
| `kawori-rice` | Hanami wallpapers, Plasma/GTK palettes, fonts, first-login hook and `/etc/skel` config. |
| `kawori-desktop-common` | Shared desktop, Xorg, portal, font and audio dependencies. |
| `kawori-desktop-*` | XFCE, Plasma, Cinnamon, MATE, LXQt, Hyprland, COSMIC and no-desktop metapackages. |
| `kawori-installer` | The installer and the tools it needs in the live environment. |
| `rei` | libalpm-backed package manager with an AUR workflow. |
| `rias` | Imperative nixpkgs package manager, installed only with `--rias`. |
| `yay-bin` | Prebuilt AUR helper used only by the upstream Caelestia/end-4 installers. |

`packages/BUILD_ORDER` is the build order reference. With `makepkg` the order is
documentation rather than a requirement: packages build independently and
`scripts/build-packages.sh` signs and indexes them at the end.

The overlay is deliberately small. If an unmodified Artix binary works, we use
it. Every package here exists because it carries Kawori identity, installer
logic or session glue that a stock Artix install does not have.

`kawori-installer` is not a clean-chroot package yet. Its PKGBUILD copies the
installer tree from `../../installer`, so it needs the full repository
checkout, not just its own directory.

### Local + remote repo distribution

The ISO carries the signed overlay at `/var/db/kawori/repo`. The offline ISO
also carries a self-contained no-desktop bundle at `/var/db/kawori/offline`.
The installer copies the overlay and the Kawori public key into the target and
configures both the local snapshot and `https://kaworilinux.org/repo` in the
target's `/etc/pacman.conf`. The snapshot is first during installation; the
finished target uses the remote repository first so updates are not pinned to
the ISO. Artix packages come from the offline bundle or from the Artix mirrors,
depending on the selected install mode.

### File ownership and branding

`/usr/lib/os-release` is owned by Artix's `filesystem` package, so
`kawori-branding` installs its copy under `/usr/share/kawori/` and writes the
real file in place from `/usr/bin/kawori-apply-branding`. A libalpm hook reruns
that helper after `filesystem` or Artix branding is upgraded. The package never
ships a conflicting `/usr/lib/os-release` file.

### Licensing

Repository code is GPL-2.0 under the root `LICENSE`. Per-package SPDX licenses
vary and each PKGBUILD declares its own: `kawori-branding`, `kawori-rice` and
`kawori-cursors` carry asset or theme licenses (`kawori-rice` is CC0-1.0 plus
LGPL-2.0-or-later for Breeze-derived colours), the metapackages declare Public
Domain, `kawori-session` and `kawori-installer` are GPL-2.0-or-later, and `rei`
and `rias` are GPL-3.0-or-later. Do not assume one license covers everything;
check the PKGBUILD.

### 3. ISO

Kawori builds two ISOs from the same pinned base: an **offline** image (main)
with the no-desktop bundle and both install modes, and an **online** image with
online mode only. Both are **remasters of the pinned Artix base image**, not
from-scratch archiso builds:

- `xorriso` extracts the ISO tree;
- `unsquashfs` or `fsck.erofs` unpacks `LiveOS/rootfs.img`;
- `iso/rootfs-setup.sh` runs in a chroot and installs/configures Kawori;
- the rootfs is repacked with `mksquashfs` (zstd) or `mkfs.erofs`;
- a small Kawori `grub.cfg` is written;
- `xorriso -as mkisofs` rebuilds the image with the original El Torito pair
  (BIOS GRUB + UEFI FAT image) and the volume label `KAWORI`.

The build also initialises and populates the Artix pacman keyring, imports the
Kawori signing key, and disables Artix's boot-time `pacman-init` service so the
keyring (and the Kawori key) survives into the live system.

The Artix kernel, initramfs, live-boot hooks and boot machinery are kept. The
volume label must stay in sync with `label=KAWORI` on the kernel command line,
because Artix's initramfs finds the live medium by label. Change one without the
other and the live rootfs will not mount.

## Boot chain (live)

```
UEFI/BIOS
  └─ GRUB (Kawori menu)
      └─ Artix live initramfs
          ├─ finds the medium by label=KAWORI
          ├─ mounts LiveOS/rootfs.img (squashfs) as an overlay root
          └─ OpenRC init
              ├─ sysinit (udev, cgroups, ...)
              ├─ boot (elogind, keymaps, localmount, ...)
              └─ default (dbus, NetworkManager, gettys)
```

## Installed system

`kawori-install` is a pacman bootstrap:

1. partition/format the target;
2. copy the live keyring and mirrorlist, write `[kawori]` into `pacman.conf`;
3. `pacman --root ... -Sy base kawori-base <kernel> <profile>`;
4. write locale/keymap/hostname/users/services;
5. `mkinitcpio -P` and `grub-install`/`grub-mkconfig`.

OpenRC's `openrc` package ships the complete `sysinit`, `boot`, `default` and
`shutdown` runlevel skeleton, including `agetty.tty1..6`, so the installer only
adds the services Kawori promises.

Kernels are Artix's `linux-lts` (default), `linux` and `linux-zen`. LUKS
installs add the `encrypt` mkinitcpio hook and
`cryptdevice=UUID=...:kawori-root` to the kernel command line.

The installer also enables Arch's `extra`/`multilib` repositories through
`artix-archlinux-support`, and points LightDM/SDDM/greetd at the Kawori
session wrappers that start `dbus-run-session` for the desktop.

## Known risks and open work

1. **Installer validation.** UEFI/BIOS, ext4/XFS/Btrfs and LUKS2 have recorded
   QEMU results. Manual partitioning, alternate kernels, failure injection and
   real-hardware tests remain open.
2. **Live remaster.** The rootfs repack and chroot provisioning require a full
   build on every Artix base update. There is no shortcut that avoids testing
   the rebuilt image.
3. **AUR assumptions.** AUR packages frequently assume systemd. Artix provides
   elogind shims, but some builds will fail and cannot be fixed from here.
4. **Hybrid USB boot.** A BIOS-bootable USB image needs `syslinux`'s
   `isohdpfx.bin` on the build host; otherwise the ISO boots from CD/UEFI only.
5. **Signing.** Development keys are generated automatically, without a
   passphrase or offline custody. Production needs an offline,
   passphrase-protected key and a revocation plan.
6. **Trademark/name.** "Artix", "Arch" and "Kawori" usage should be reviewed
   before a public release.
