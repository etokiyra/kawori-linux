# Kawori installer

A prompt-driven, Alpine-`setup-*`-inspired installer. It is deliberately CLI
first, but asks for the usual decisions with sane defaults and confirms before
destroying a disk.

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

# XFS root, no encryption
sudo kawori-install --disk /dev/vda --fs xfs

# LUKS2-encrypted Btrfs root, separate unencrypted /boot
sudo kawori-install --disk /dev/vda --fs btrfs --luks

# Reuse existing partitions (advanced)
sudo kawori-install --layout manual \
  --root-part /dev/vda3 --esp-part /dev/vda1
```

In the live ISO, the image boots to a root login prompt (password `kawori`).
After login, the motd points at `https://kaworilinux.org` and tells you to run
`kawori-install`:

```sh
kawori-install
```

## Options

| Option | Meaning |
| --- | --- |
| `--profile NAME` | `xfce` (default), `plasma`, `cinnamon`, `mate`, `lxqt`, `niri`, `hyprland`, `dwm`, `dwl` |
| `--disk DEVICE` | Target disk, e.g. `/dev/vda` or `/dev/nvme0n1` |
| `--hostname NAME` | Default `kawori` |
| `--user NAME` | Create this user (prompted otherwise) |
| `--timezone TZ` | Default `UTC` |
| `--locale LOCALE` | Default `en_US.UTF-8` |
| `--keymap KEYMAP` | Default `us` |
| `--kernel stable\|lts\|mainline` | `stable` = 6.18 LTS (`linux`, default), `lts` = 6.12 LTS (`linux-lts`), `mainline` = 7.3 (`linux-mainline`, experts) |
| `--swap-size SIZE` | Default `4G` |
| `--fs ext4\|xfs\|btrfs` | Root filesystem; default `ext4` |
| `--layout full\|manual` | Whole-disk install or existing-partition layout; default `full` |
| `--luks` / `--no-luks` | Encrypt the root filesystem with LUKS2; default no |
| `--root-part DEV` | Manual layout: existing root partition |
| `--esp-part DEV` | Manual UEFI layout: existing EFI System Partition |
| `--boot-part DEV` | Manual LUKS layout: existing unencrypted `/boot` partition |
| `--format-esp` | Manual UEFI layout: format the selected ESP (otherwise keep it) |
| `--nonfree` / `--no-nonfree` | Enable/disable Void non-free repo; enabled by default |
| `--multilib` / `--no-multilib` | Enable/disable Void multilib; enabled by default |
| `--audio` / `--no-audio` | Enable/disable PipeWire/WirePlumber user sessions |
| `--bluetooth` / `--no-bluetooth` | Enable/disable the Bluetooth service |
| `--recommended` / `--no-recommended` | Install/skip the recommended CLI toolkit |
| `--vm-guest` / `--no-vm-guest` | Install `spice-vdagent` and enable `spice-vdagentd`; auto-detected in VMs |
| `--execute` | Install (default; kept for compatibility) |
| `--yes` | Skip interactive defaults and the erase confirmation |
| `--dry-run` / `--plan` | Print the plan without changing anything |

Manual layout is an advanced path. It formats the selected root and `/boot`
partitions; the ESP is kept unless `--format-esp` is given. With `--yes`,
manual layout also needs the partition arguments explicitly.

## Desktop defaults

Every desktop/WM profile pulls `kawori-rice`, which installs the Hanami
wallpapers, Arc-Dark/Papirus-Dark defaults and per-user configs under
`/etc/skel`. LightDM profiles set their matching `user-session`; niri,
Hyprland and dwl start through `kawori-session kawori-<wm>` with Waybar and
mako. See [`docs/desktop.md`](../docs/desktop.md).

## Kernels

Void packages the newest longterm kernel as `linux`; this ISO is built from
Linux 6.18.67. The installer offers:

| Choice | Meta package | Kernel line | Notes |
| --- | --- | --- | --- |
| `stable` | `linux` | 6.18 LTS | default |
| `lts` | `linux-lts` | 6.12 LTS | conservative |
| `mainline` | `linux-mainline` | 7.3 | newest, for experts |

`mainline` follows Void's mainline meta; it gets new major versions before they
become LTS. It is not the default because out-of-tree drivers and some
filesystems tend to break first there.

Kawori does not need a custom kernel to ship 7.3: Void already builds and signs
it. A Kawori-branded kernel would only be worth maintaining if it needs a
specific config fragment or patch set.

## Network

Before asking for installer options, `kawori-install` checks that
`repo-default.voidlinux.org:443` is reachable. If it is not, it offers:

- a Wi-Fi picker backed by NetworkManager (`nmcli`);
- `nmtui` for advanced wired/Wi-Fi/VPN setup;
- a retry option with diagnostics (no route, DNS failure, or blocked TCP).

The install cannot proceed without network access because Void packages come
from the online mirrors. The local Kawori repo alone is not enough.

## What it does

1. Checks internet access and offers Wi-Fi setup if needed, then validates the
   target disk/partitions, firmware mode (UEFI/BIOS) and local Kawori repo.
2. Creates either:
   - a full GPT layout: ESP (UEFI) or BIOS boot partition, optional unencrypted
     `/boot` when LUKS is enabled, and the root partition; or
   - a manual layout using existing root/ESP/boot partitions.
3. Optionally encrypts the root partition with LUKS2. LUKS installs keep
   `/boot` on a separate unencrypted ext4 partition.
4. Creates an ext4, XFS or Btrfs root filesystem and a swapfile. Btrfs uses
   `btrfs filesystem mkswapfile`; XFS uses a fully allocated file.
5. Copies XBPS keys into the target and installs `kawori-base`, the selected
   kernel (`linux` or `linux-lts`), the profile and optional recommended tools
   from the local Kawori repo + Void mirrors. VM installs also get
   `spice-vdagent` for host/guest clipboard integration.
6. Copies the signed Kawori repo to `/var/db/kawori/repo` in the target and
   configures it as a local repository.
7. Chroots and configures:
   - fstab (UUIDs), crypttab, hostname, hosts, timezone, locale, keymap
   - user, password, root password (empty locks root), sudo for `wheel`
   - D-Bus, elogind, NetworkManager, cron/chrony/ACPI, gettys
   - Bluetooth and user audio according to the chosen toggles
   - `spice-vdagentd` when the installer detects a VM
   - LightDM/SDDM/greetd and seatd for the chosen profile; greetd uses VT2 and
     `agetty.tty2` is disabled for niri/Hyprland/dwl
   - dwm/Wayland sessions through `kawori-session`
8. Re-applies Kawori branding/OpenRC defaults through the package hooks.
9. Generates the initramfs (with the `crypt` module for LUKS), installs the
   Hanami GRUB background, and installs GRUB for UEFI or BIOS.
10. Unmounts everything, closes the LUKS mapping, and reports completion.

The recommended list lives in `profiles/recommended.list`; it contains the
usual CLI quality-of-life packages (git, curl, ripgrep, fzf, btop, fastfetch,
etc.) and can be skipped with `--no-recommended`.

## Repository model

Kawori uses both a local snapshot and a remote repo:

- the ISO contains `/var/db/kawori/repo`;
- the installer copies it to `/var/db/kawori/repo` on the target;
- `/etc/xbps.d/10-kawori.conf` points XBPS at the local directory and at
  `https://kaworilinux.org/repo`;
- during install, the remote repo is used when reachable and the local
  snapshot is the fallback.

The local repo makes the Kawori overlay available offline and gives the
installer a repair path. The remote repo provides newer Kawori packages and
updates after installation:

```sh
sudo xbps-install -Su
rei update
```

Void's own packages still come from Void mirrors, so the initial desktop
install requires network access. `scripts/publish-repo.sh` copies the signed
`build/repo` into `~/Projects/etokiyra.github.io/site/repo` for Pages.

## Known limitations / next work

- No LVM or RAID.
- Single-disk installs only.
- No separate swap partition, only `/swapfile` (works on ext4, XFS and Btrfs).
- XFS is created with `exchange=0`, `parent=0` and `metadir=0` because GRUB
  2.12 cannot read those incompatible features. The root still uses CRC,
  reflink, bigtime and `nrext64`.
- Manual partitioning is an advanced path; it formats the selected root/boot
  partitions and keeps the ESP unless `--format-esp` is used.
- LUKS uses a separate unencrypted `/boot`; there is no encrypted `/boot` or
  TPM/keyfile unlock yet.
- Hyprland and dwl are built in the local repo and can be selected from the
  profile menu. Their GUI sessions still need hardware/QEMU testing.
- A full install needs a real VM/hardware test before it is trusted.
- `hwclock` is enabled on installed systems but disabled on the live ISO to
  avoid QEMU RTC timeouts.

## Test checklist in a VM

1. Create a disposable disk and boot the ISO.
2. Run the dry run first.
3. Run the interactive install with a throwaway password.
4. Let it finish, then boot the installed disk with:

   ```sh
   ./scripts/vm/run-vm.sh --disk-only --serial
   ```

5. Verify:

```sh
cat /etc/os-release
rc-status
nmcli general status
getent passwd "$USER"
sudo -l
findmnt /
```

6. Reboot, then repeat with `--no-nonfree` and a different profile.
