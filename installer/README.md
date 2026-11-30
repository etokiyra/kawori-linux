# Kawori installer

A prompt-driven installer in the spirit of Alpine's `setup-alpine` family, not
Void's `void-installer`. It is split into small libraries so a TUI frontend can
be added later.

## Safety model

- **Default is a dry-run.** `kawori-install` prints the disk plan and package
  selection, then exits.
- Destructive steps require `--execute` **and** typing `ERASE <disk>`.
- The destructive backend functions are still stubs in this scaffold; they fail
  closed with a clear message. Do not point this at a real disk yet.

## Usage

```sh
kawori-install --profile xfce --disk /dev/vda
kawori-install --profile plasma --disk /dev/nvme0n1 --hostname kawori --user kiyra
kawori-install --execute --profile xfce --disk /dev/vda
```

Options:

```
--profile NAME     xfce (default), plasma, cinnamon, mate, lxqt,
                   niri, hyprland, dwm, dwl
--disk DEVICE      target block device (required for a real install)
--hostname NAME    default: kawori
--user NAME        create this user (prompted if omitted)
--timezone TZ      default: UTC
--locale LOCALE    default: en_US.UTF-8
--keymap KEYMAP    default: us
--execute          actually perform destructive steps
--yes              skip the interactive confirmation (dangerous)
--dry-run          force plan mode (default)
--help
```

## v1 storage layout

- **UEFI:** GPT, 512 MiB EFI System Partition (FAT32), ext4 root, 4 GiB swapfile.
- **BIOS:** GPT, 1 MiB BIOS boot partition, ext4 root, 4 GiB swapfile.

LUKS, LVM, RAID and btrfs are intentionally deferred (ADR 0003).

## Profile lists

`profiles/*.list` contain one package per line (`#` comments allowed). The
installer installs `profiles/common.list` plus `profiles/<profile>.list`. The
desktop lists install the corresponding `kawori-desktop-*` metapackage, which
pulls the actual desktop packages.

## Backend layout

| File | Purpose |
| --- | --- |
| `kawori-install` | argument parsing, prompts, plan, orchestration |
| `lib/common.sh` | logging, prompts, validation, disk listing |
| `lib/disk.sh` | partitioning/format/mount backend (stubs) |
| `lib/packages.sh` | xbps install into target (stubs) |
| `lib/system.sh` | chroot config, initramfs, bootloader (stubs) |

## TODO before it can install

1. Implement GPT partitioning with `sgdisk`/`parted` and verify in QEMU.
2. Format ESP/root, mount target, create swapfile.
3. `xbps-install -r /mnt -S kawori-base ...` with the Kawori + Void repos.
4. Copy DNS config, chroot, set hostname/timezone/locale/keymap/user/password.
5. Enable OpenRC services with `rc-update add` in the target.
6. Generate initramfs (`dracut`) and install GRUB for UEFI/BIOS.
7. Remove runit leftovers and verify no `/etc/sv`, `/etc/runit`, `/var/service`.
8. Add LUKS after the simple path is reliable.
