# Building Kawori

The build is a remaster of the pinned Artix OpenRC image plus a signed PKGBUILD
overlay. It is not a from-scratch archiso build, and it will not hold your hand.
Read the steps once before running them.

## Host requirements

The reference build host is **Artix Linux**, but any Arch-derived host with the
same tools works. Install:

```sh
sudo pacman -S --needed base-devel git curl xorriso squashfs-tools erofs-utils \
  rust cargo pkgconf syslinux qemu-desktop edk2-ovmf swtpm libvirt \
  libvirt-openrc virt-manager dnsmasq openbsd-netcat
sudo rc-update add libvirtd default
sudo rc-service libvirtd start
sudo usermod -aG libvirt,kvm "$USER"
```

The ISO remaster needs `xorriso` plus one complete rootfs tool pair:
`unsquashfs` and `mksquashfs` from `squashfs-tools`, or `fsck.erofs` and
`mkfs.erofs` from `erofs-utils`. A half-installed pair fails `make check`.
`rust`, `cargo` and `pkgconf` build the Rust `rei` package, and `git` fetches
its source. `syslinux` is only needed for BIOS-bootable USB images. Log out and
back in after the group change. Check the host without changing anything:

```sh
make check
```

If that reports missing tools, fix them before running the ISO build. The build
will not install them for you.

## 1. Fetch the Artix base image

```sh
make fetch
```

This downloads the pinned image from `upstream/versions.env` into `build/iso/`.
The download goes to a `.part` file and is only moved into place after its
SHA-256 matches. The Artix release signature is checked when the Artix release
key is in your GPG keyring: a bad signature is fatal, a missing key is a
warning because the pinned SHA-256 still matched. The ISO build re-verifies the
base image hash before it starts.

## 2. Build and sign the overlay

```sh
make packages
```

`makepkg` builds every `packages/*/PKGBUILD` into `build/repo.new`. On first use
a development GPG key is generated in `build/keys/gnupg`; its fingerprint is
kept in `build/keys/kawori-keyid`. Every package gets a detached `.sig`, and
`repo-add --sign` creates `kawori.db`, `kawori.files` and their signatures. The
public key is exported as `build/repo.new/kawori.asc` and `kawori.gpg`. Only
after all of that succeeds does the script swap `build/repo.new` into
`build/repo`, so a failed build leaves the previous repo in place.

`makepkg` runs with `--nodeps`, so missing build tools are not installed for
you. Most packages are file-only, but `rei` compiles Rust and needs
`rust`/`cargo`/`pkgconf`/`git`; `rias` and `yay-bin` unpack prebuilt binaries.

Never run this target as root: `makepkg` refuses to build as root by design.

## 3. Build the offline package bundle (offline ISO only)

```sh
make offline-repo
```

This downloads the complete no-desktop dependency closure (Artix base,
`linux-lts`, GRUB, `kawori-base`, `kawori-desktop-none`, the common CLI tools
and, by default, `linux-firmware`) into `build/offline`, verifies every package
signature, then signs `kawori-offline.db`. It is roughly 800 MiB with firmware
and 380 MiB without:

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
directly. Put environment variables after `sudo`; `sudo`'s default `env_reset`
drops the ones set before it:

```sh
sudo KAWORI_ISO_VARIANT=offline ./iso/build-iso.sh
sudo KAWORI_ISO_VARIANT=online  ./iso/build-iso.sh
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

Output is `out/kawori-<variant>-x86_64-YYYYMMDD.iso` plus a `.sha256` file
written next to it. The image is unsigned. Signing is release work; see
`ROADMAP.md`.

The ISO is not bit-for-bit reproducible yet. `SOURCE_DATE_EPOCH` is applied to
the repacked squashfs rootfs only when `mksquashfs` supports `-all-time`;
erofs and `xorriso` still record their own timestamps. The `.sha256` is for
checking a download, not for proving two builds are identical.

Useful environment variables:

| Variable | Effect |
| --- | --- |
| `KAWORI_ISO_VARIANT` | `offline` (default) or `online`. |
| `KAWORI_OUT` | Output ISO path. |
| `KAWORI_BASE_ISO` | Use a different Artix base image. Its hash is checked like the pinned one. |
| `KAWORI_ALLOW_UNVERIFIED_ISO` | `1` allows a custom `KAWORI_BASE_ISO` whose hash does not match the pinned value. |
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

To build an unattended install image without replacing the release ISO, create
a `build/iso-serial` marker first:

```sh
touch build/iso-serial
sudo make iso-offline   # out/kawori-test-offline-x86_64-YYYYMMDD.iso
sudo make iso-online    # out/kawori-test-online-x86_64-YYYYMMDD.iso
```

The marker sets `KAWORI_SERIAL=1`, adds `console=ttyS0` to the kernel command
line and writes the image as `kawori-test-*`. Remove the marker before building
a release image. `KAWORI_ISO_TEST_OUT` and `KAWORI_ONLINE_TEST_OUT` override the
serial test paths.

`make test-fresh` (`scripts/vm/e2e-install.py`) uses that image: it installs
XFCE on a blank disk over the serial console, boots the installed disk, and
runs `scripts/vm/smoke-test.sh --json` through the QEMU guest agent. It writes
`build/test/fresh-smoke.json`, the guest output and the serial log.

## 6. Publish the package repo

```sh
make publish
```

This verifies `build/repo`, copies it to
`~/Projects/etokiyra.github.io/site/repo` and writes an `index.html`. Review
and push the website repository separately. Set `KAWORI_SITE_REPO` to publish
somewhere else; the target directory must be named `repo` unless you also set
`KAWORI_ALLOW_SITE_PATH=1`, because the old tree is replaced as part of the
publish step.

## Cleaning

```sh
make clean       # build outputs; keeps build/iso, build/keys, build/vm
make distclean   # removes build/ and out/
```

`make clean` keeps the downloaded base image, the signing key and the VM
disks. `make distclean` removes all of them.

## Troubleshooting

- **`missing offline repo`.** The offline ISO needs `build/offline`; run
  `make offline-repo` before `sudo make iso`, or build the online variant with
  `sudo make iso-online`.
- **`base image checksum mismatch`.** Delete the file in `build/iso/` and run
  `make fetch` again. A custom `KAWORI_BASE_ISO` is not pinned: set
  `KAWORI_ALLOW_UNVERIFIED_ISO=1` only if you trust where it came from.
- **`missing command: rustc`/`cargo`/`pkgconf`.** Install the Rust toolchain;
  `make packages` will not pull it in. `make check` lists what is missing.
- **Environment variables seem ignored.** `sudo` drops them when they are set
  before the command. Use `sudo KAWORI_SERIAL=1 ./iso/build-iso.sh`, or
  `sudo -E` if your sudoers keeps the environment.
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
