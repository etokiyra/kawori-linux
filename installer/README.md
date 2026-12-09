# Kawori installer

A prompt-driven, Alpine-`setup-*`-inspired installer for Artix OpenRC. It is
deliberately CLI first, but asks for the usual decisions with sane defaults and
confirms before destroying a disk.

## Status

The backend is implemented but still **pre-alpha**. Test it in a disposable VM
first. The installer supports ext4, XFS and Btrfs, full-disk or manual
partition selection, and optional LUKS2 root encryption. LVM and RAID are not
implemented yet.

## Usage

```sh
# interactive install; this is the normal command
sudo kawori-install

# show the plan without changing anything
kawori-install --dry-run

# interactive install with the disk preselected
sudo kawori-install --disk /dev/vda

# non-interactive defaults (still prompts for user/password)
sudo kawori-install --yes --profile plasma --disk /dev/vda

# rei as the main interface (pacman stays as a dependency)
sudo kawori-install --package-manager rei --disk /dev/vda

# XFS root, no encryption
sudo kawori-install --disk /dev/vda --fs xfs

# LUKS2-encrypted Btrfs root, separate unencrypted /boot
sudo kawori-install --disk /dev/vda --fs btrfs --luks

# Reuse existing partitions (advanced)
sudo kawori-install --layout manual \
  --root-part /dev/vda3 --esp-part /dev/vda1
```

The live image boots to an autologin root shell. The motd tells you to run:

```sh
kawori-install
```

## Options

| Option | Meaning |
| --- | --- |
| `--profile NAME` | `xfce` (default), `plasma`, `cinnamon`, `mate`, `lxqt`, `none` |
| `--package-manager CHOICE` | `both` (default), `rei` or `pacman` |
| `--disk DEVICE` | Target disk, e.g. `/dev/vda` or `/dev/nvme0n1` |
| `--hostname NAME` | Default `kawori` |
| `--user NAME` | Create this user (prompted otherwise) |
| `--timezone TZ` | Default `UTC` |
| `--locale LOCALE` | Default `en_US.UTF-8` |
| `--keymap KEYMAP` | Default `us` |
| `--kernel stable\|mainline\|zen` | `stable` = 6.18 LTS (`linux-lts`, default), `mainline` = 7.3 (`linux`), `zen` = 7.3 desktop (`linux-zen`) |
| `--swap-size SIZE` | Default `4G` |
| `--fs ext4\|xfs\|btrfs` | Root filesystem; default `ext4` |
| `--layout full\|manual` | Whole-disk install or existing-partition layout; default `full` |
| `--luks` / `--no-luks` | Encrypt the root filesystem with LUKS2; default no |
| `--root-part DEV` | Manual layout: existing root partition |
| `--esp-part DEV` | Manual UEFI layout: existing EFI System Partition |
| `--boot-part DEV` | Manual LUKS layout: existing unencrypted `/boot` partition |
| `--format-esp` | Manual UEFI layout: format the selected ESP (otherwise keep it) |
| `--multilib` / `--no-multilib` | Keep or disable the Artix `lib32` repository; enabled by default |
| `--arch-repos` / `--no-arch-repos` | Enable Arch `extra`/`multilib`; enabled by default |
| `--audio` / `--no-audio` | Enable/disable PipeWire/WirePlumber user sessions |
| `--bluetooth` / `--no-bluetooth` | Enable/disable the Bluetooth service |
| `--firmware` / `--no-firmware` | Install `linux-firmware`; auto-detected (on bare metal, off in a VM), no prompt |
| `--recommended` / `--no-recommended` | Install/skip the recommended CLI toolkit |
| `--vm-guest` / `--no-vm-guest` | Install `spice-vdagent` and `qemu-guest-agent`; auto-detected in VMs |
| `--execute` | Install (default; kept for compatibility) |
| `--yes` | Skip interactive defaults and the erase confirmation |
| `--dry-run` / `--plan` | Print the plan without changing anything |

Manual layout is an advanced path. It formats the selected root and `/boot`
partitions; the ESP is kept unless `--format-esp` is given. With `--yes`,
manual layout also needs the partition arguments explicitly.

## Desktop defaults

Every profile pulls `kawori-rice`, which installs the Hanami wallpapers,
Arc-Dark/Papirus-Dark defaults and per-user configs under `/etc/skel`. LightDM
profiles set their matching `user-session`; Plasma uses SDDM. See
[`docs/desktop.md`](../docs/desktop.md).

## Desktop session and D-Bus

LightDM and SDDM are pointed at Kawori's session wrappers:

- LightDM `session-wrapper=/usr/bin/kawori-lightdm-session`;
- SDDM `[X11] SessionCommand=/usr/bin/kawori-sddm-x11-session`;
- SDDM `[Wayland] SessionCommand=/usr/bin/kawori-sddm-wayland-session`.

Each wrapper starts `dbus-run-session` when `DBUS_SESSION_BUS_ADDRESS` is not
already set, then hand over to the distribution's own `Xsession` or
`wayland-session` script. The desktop therefore sees a session bus even on
OpenRC, where there is no `systemd --user` to provide one.

## Kernels

Kawori uses the kernels Artix already ships; no Kawori kernel fork is required.

| Choice | Package | Kernel line | Notes |
| --- | --- | --- | --- |
| `stable` | `linux-lts` | 6.18 LTS | default |
| `mainline` | `linux` | 7.3 | newest features |
| `zen` | `linux-zen` | 7.3 + Zen patches | desktop responsiveness |

Initramfs images are generated with `mkinitcpio`. LUKS installs add the
`encrypt` hook and boot with
`cryptdevice=UUID=...:kawori-root` on the kernel command line.

## Network

Before asking for installer options, `kawori-install` checks that
`artixlinux.org:443` is reachable. If it is not, it offers:

- a Wi-Fi picker backed by NetworkManager (`nmcli`);
- `nmtui` for advanced wired/Wi-Fi/VPN setup;
- a retry option with diagnostics (no route, DNS failure, or blocked TCP).

The install cannot proceed without network access because Artix packages come
from the online mirrors. The local Kawori repo alone is not enough.

## What the installer does

1. Checks root, network, host tools and the target disk.
2. Partitions a GPT disk (ESP + root, or ESP + `/boot` + LUKS root), or uses
   the partitions you selected.
3. Formats the filesystems, creates the swapfile, and opens the LUKS container.
4. Copies the Artix keyring and mirrorlist into the target and adds the Kawori
   repository (local snapshot plus `https://kaworilinux.org/repo`). Arch's
   `extra`/`multilib` are enabled through `artix-archlinux-support` unless
   `--no-arch-repos` is used.
5. Installs `base`, `kawori-base`, the selected kernel and profile with
   pacman, using the local package cache layout of a normal Artix install.
6. Creates the user, sets passwords, enables OpenRC services, and writes
   locale, keymap, timezone and hostname configuration.
7. Generates the initramfs with `mkinitcpio` and installs GRUB for UEFI or BIOS.

## Logs

The installer tees its output to `/tmp/kawori-install.log` and copies the log to
`/var/log/kawori-install.log` on the target for post-mortem debugging.
