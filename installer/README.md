# Kawori installer

A prompt-driven installer for Artix OpenRC. It stays in the terminal, asks the
questions that matter, and confirms before it destroys a disk. If you want a
GUI, that is future work; the backend will be reused.

## Status

The backend is implemented but still **pre-alpha**. Test it in a disposable VM
first. It supports ext4, XFS and Btrfs, full-disk or manual partition
selection, and optional LUKS2 root encryption. LVM and RAID are not implemented
yet. The installer log lands in `/var/log/kawori-install.log`.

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

# XFS root, no encryption
sudo kawori-install --disk /dev/vda --fs xfs

# LUKS2-encrypted Btrfs root, separate unencrypted /boot
sudo kawori-install --disk /dev/vda --fs btrfs --luks

# Reuse existing partitions (advanced)
sudo kawori-install --layout manual \
  --root-part /dev/vda3 --esp-part /dev/vda1
```

The live image boots to a login prompt. Log in as `root` with password
`kawori`; there is no autologin. The motd tells you to run:

```sh
kawori-install
```

## Options

| Option | Meaning |
| --- | --- |
| `--profile NAME` | `xfce` (default), `plasma`, `cinnamon`, `mate`, `lxqt`, `hyprland`, `cosmic`, `none` |
| `--online` / `--offline` | Installation source; offline is no-desktop only and needs the offline ISO |
| `--disk DEVICE` | Target disk, e.g. `/dev/vda`, `/dev/nvme0n1` or a `/dev/disk/by-id/...` path |
| `--hostname NAME` | Default `kawori` |
| `--user NAME` | Create this user (prompted otherwise) |
| `--timezone TZ` | Default `UTC` |
| `--locale LOCALE` | Default `en_US.UTF-8` |
| `--keymap KEYMAP` | Default `us` |
| `--kernel linux-lts\|linux\|linux-zen` | `linux-lts` (default), `linux`, or `linux-zen` |
| `--swap-size SIZE` | Default `4G` |
| `--fs ext4\|xfs\|btrfs` | Root filesystem; default `ext4` |
| `--layout full\|manual` | Whole-disk install or existing-partition layout; default `full` |
| `--luks` / `--no-luks` | Encrypt the root filesystem with LUKS2; default no |
| `--root-part DEV` | Manual layout: existing root partition |
| `--esp-part DEV` | Manual UEFI layout: existing EFI System Partition |
| `--boot-part DEV` | Manual LUKS layout: existing unencrypted `/boot` partition |
| `--format-esp` | Manual UEFI layout: format the selected ESP (otherwise keep it). On a BIOS install it warns and has no effect. |
| `--multilib` / `--no-multilib` | Keep or disable the Artix `lib32` repository; enabled by default |
| `--arch-repos` / `--no-arch-repos` | Enable Arch `extra`/`multilib`; enabled by default |
| `--audio` / `--no-audio` | Enable/disable PipeWire/WirePlumber user sessions |
| `--bluetooth` / `--no-bluetooth` | Enable/disable the Bluetooth service |
| `--firmware` / `--no-firmware` | Install `linux-firmware`; auto-detected (on bare metal, off in a VM), no prompt |
| `--recommended` / `--no-recommended` | Install/skip the recommended CLI toolkit |
| `--vm-guest` / `--no-vm-guest` | Install `spice-vdagent` and `qemu-guest-agent`; auto-detected in VMs |
| `--rias` / `--no-rias` | Install `rias` and run `rias setup`; default no, online only |
| `--execute` | Install (default; kept for compatibility) |
| `--yes` | Skip interactive defaults and the erase confirmation |
| `--dry-run` / `--plan` | Print the plan without changing anything |

Manual layout is an advanced path. It formats the selected root and `/boot`
partitions; a FAT ESP is kept unless `--format-esp` is given. A non-FAT ESP must
be formatted explicitly. Partition paths are canonicalized before duplicate
selections are checked. With `--yes`, manual layout also needs the partition
arguments explicitly. `--disk` resolves `/dev/disk/by-id/...` symlinks before it
builds partition paths or compares the target against the running root disk.

`--timezone`, `--locale` and `--keymap` are validated before anything is
written; an invalid value stops the install with the accepted examples. The
`none` profile installs no desktop and no display manager.

## Desktop defaults

Every profile pulls `kawori-rice` and `kawori-cursors`, which install the
Hanami wallpapers, Plasma/GTK colour schemes, Papirus icons, Arc themes, Inter
and JetBrains Mono fonts, Bibata Modern Ice cursors and per-user configs under
`/etc/skel`. LightDM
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

Kawori uses the kernels Artix ships today. A Kawori-maintained kernel is
planned after 1.0 (see [`ROADMAP.md`](../ROADMAP.md)) and is not an installer
option yet; the three choices below all come from Artix.

| Choice | Notes |
| --- | --- |
| `linux-lts` | Long-term support; default |
| `linux` | Latest mainline; newest features |
| `linux-zen` | Zen-tuned; desktop responsiveness |

`stable`/`lts`, `mainline`/`latest` and `zen` are accepted as aliases.

Initramfs images are generated with `mkinitcpio`. LUKS installs add the
`encrypt` hook and boot with
`cryptdevice=UUID=...:kawori-root` on the kernel command line.

## Network and installation modes

The installer offers two modes on the offline ISO and only the online mode on
the online ISO:

- **online** — all desktop profiles; Artix packages come from the network.
- **offline** — no-desktop profile only; packages come from the signed
  `kawori-offline` bundle on the ISO.

In online mode, `kawori-install` checks `kaworilinux.org:443`, then
`dl.kaworilinux.org` and `github.com` as fallbacks. It does not require a
specific mirror; it only proves the live image has DNS and routing. If all
three fail, the installer reports whether the default route, DNS or TCP/443
is the problem. Set `KAWORI_NET_CHECK_HOSTS` to test a different list.
If it is not, it offers:

- a Wi-Fi picker backed by NetworkManager (`nmcli`);
- `nmtui` for advanced wired/Wi-Fi/VPN setup;
- a retry option with diagnostics (no route, DNS failure, or blocked TCP).

The offline ISO can install without any network and defaults to offline mode;
choose online in the menu, or pass `--online`, to install a desktop. The
offline bundle contains the full no-desktop dependency closure; desktop
profiles still require the online mode. After an offline install, the target
gets the normal online repository configuration for future updates, plus a copy
of the offline snapshot under `/var/db/kawori/offline`. During installation the
local Kawori snapshot is preferred so packages match the image. The finished
target prefers `https://kaworilinux.org/repo`, with the local snapshot as a
fallback, so later updates are not pinned to the ISO.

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

The installer tees its output to `/tmp/kawori-install.log` on the live image.
The file is created with mode `0600`. At the end it copies the log to
`/var/log/kawori-install.log` on the target for post-mortem debugging.
