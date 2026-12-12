# Building Kawori

The build is a remaster of the pinned Artix OpenRC image plus a signed PKGBUILD
overlay. It is not a from-scratch archiso build, and it will not hold your hand.
Read the steps once before running them.

## Host requirements

The reference build host is **Artix Linux**, but any Arch-derived host with the
same tools works. Install:

```sh
sudo pacman -S --needed base-devel git curl xorriso squashfs-tools erofs-utils \
  syslinux qemu-desktop edk2-ovmf swtpm libvirt libvirt-openrc virt-manager \
  dnsmasq openbsd-netcat
sudo rc-update add libvirtd default
sudo rc-service libvirtd start
sudo usermod -aG libvirt,kvm "$USER"
```

`syslinux` is only needed for BIOS-bootable USB images. Log out and back in
after the group change. Check the host without changing anything:

```sh
make check
```

If that reports missing tools, fix them before running the ISO build. The build
will not install them for you.

## 1. Fetch the Artix base image

```sh
make fetch
```

This downloads the pinned image from `upstream/versions.env` into `build/iso/`,
verifies its SHA-256 and, when the Artix keyring is installed, checks the Artix
release signature.

## 2. Build and sign the overlay

```sh
make packages
```

`makepkg` builds every `packages/*/PKGBUILD` into `build/repo`. On first use a
development GPG key is generated in `build/keys/gnupg`; its fingerprint is kept
in `build/keys/kawori-keyid`. Every package gets a detached `.sig`, and
`repo-add --sign` creates `kawori.db`, `kawori.files` and their signatures.
The public key is exported as `build/repo/kawori.asc` and `kawori.gpg`.

Never run this target as root: `makepkg` refuses to build as root by design.

## 3. Build the offline package bundle (offline ISO only)

```sh
make offline-repo
```

This downloads the complete no-desktop dependency closure (Artix base,
`linux-lts`, GRUB, `kawori-base`, `kawori-desktop-none`, the common CLI tools
and, by default, `linux-firmware`) into `build/offline`, then signs
`kawori-offline.db`. It is roughly 800 MiB with firmware and 380 MiB without:

```sh
KAWORI_OFFLINE_FIRMWARE=0 make offline-repo
```

This target is only needed for the offline ISO.

## 4. Build the ISO

Kawori has two ISO variants:

| Variant | Contains | Installer modes |
| --- | --- | --- |
| `offline` (main) | Kawori repo + the no-desktop offline package bundle | online and offline |
| `online` | Kawori repo only | online only |

```sh
# main ISO: offline bundle included
sudo make iso-offline

# network-only ISO
sudo make iso-online
```

`make iso` is an alias for `make iso-offline`. You can also call the script
directly:

```sh
KAWORI_ISO_VARIANT=offline sudo ./iso/build-iso.sh
KAWORI_ISO_VARIANT=online  sudo ./iso/build-iso.sh
```

The script:

1. extracts the Artix ISO with `xorriso`;
2. unpacks `LiveOS/rootfs.img` (squashfs or erofs);
3. copies `build/repo`, the Kawori key and, for the offline variant,
   `build/offline` into the live rootfs;
4. runs `iso/rootfs-setup.sh` in a chroot (this needs network access for Artix
   packages);
5. repacks the rootfs;
6. writes the Kawori GRUB menu;
7. rebuilds the ISO with the Artix BIOS/UEFI El Torito images.

Output is `out/kawori-<variant>-x86_64-YYYYMMDD.iso` plus a `.sha256` file. The
image is unsigned. Signing is release work; see `ROADMAP.md`.

Useful environment variables:

| Variable | Effect |
| --- | --- |
| `KAWORI_ISO_VARIANT` | `offline` (default) or `online`. |
| `KAWORI_OUT` | Output ISO path. |
| `KAWORI_BASE_ISO` | Use a different Artix base image. |
| `KAWORI_SERIAL` | `1` adds a serial console to GRUB and enables `agetty.ttyS0`. |
| `KAWORI_KEEP_BUILD` | `1` keeps `build/iso-work` for debugging. |
| `KAWORI_OFFLINE_FIRMWARE` | `0` omits firmware from the offline bundle. |

## 5. Test in QEMU

```sh
./scripts/vm/run-vm.sh --iso          # newest offline ISO (main)
./scripts/vm/run-vm.sh --iso online   # newest online ISO
./scripts/vm/run-vm.sh --iso PATH     # specific ISO
./scripts/vm/run-vm.sh --bios
./scripts/vm/run-vm.sh --disk-only    # boot the installed disk, no ISO
```

`make vm` is the same as `run-vm.sh --iso`: it boots the newest offline ISO.

The helper uses KVM when available, q35, OVMF by default, virtio disk/net/vga,
a 9p share and host SSH forwarding on port 2222. The GTK window grabs the
keyboard on hover; `Ctrl+Alt+G` toggles the grab.

Serial is written to `build/vm/serial.log`. `--serial` attaches it to stdio,
but only produces kernel/OpenRC output when the ISO was built with
`KAWORI_SERIAL=1`.

## 6. Publish the package repo

```sh
make publish
```

This verifies `build/repo`, copies it to
`~/Projects/etokiyra.github.io/site/repo` and writes an `index.html`. Review
and push the website repository separately.

## Troubleshooting

- **`repo-add`/GPG errors.** Remove `build/keys/gnupg` and rebuild to generate a
  fresh development key, or set `KAWORI_SIGN_KEY_FPR` to an existing key.
- **`pacman -Sy` fails inside the chroot.** The build host has no network, or
  `/etc/resolv.conf` was not copied. Check the `build/iso-work` tree and rerun
  with `KAWORI_KEEP_BUILD=1`.
- **The ISO boots to a GRUB prompt.** The volume label and `label=` on the
  kernel command line no longer match. Both must be `KAWORI`.
- **The live rootfs does not mount.** The repacked image is not a valid
  squashfs/erofs, or the build used a different format than the base image.
- **No serial output.** Build with `KAWORI_SERIAL=1`.
