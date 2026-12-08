# Kawori installer

A prompt-driven, Alpine-`setup-*`-inspired installer. It is deliberately CLI
first, but asks for the usual decisions with sane defaults and confirms before
destroying a disk.

## Status

The backend is implemented but still **pre-alpha**. Test it in a disposable VM
first. LUKS, LVM, RAID and btrfs are not implemented yet.

## Usage

```sh
# safe plan/dry run (default)
kawori-install --disk /dev/vda

# interactive install; the profile menu appears automatically
sudo kawori-install --execute --disk /dev/vda

# non-interactive defaults (still prompts for user/password)
sudo kawori-install --execute --yes --profile plasma --disk /dev/vda
```

In the live ISO:

```sh
sudo kawori-install --execute --profile xfce --disk /dev/vda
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
| `--kernel stable\|lts` | Kernel meta-package; default `stable` (`linux`), `lts` uses `linux-lts` |
| `--swap-size SIZE` | Default `4G` |
| `--nonfree` / `--no-nonfree` | Enable/disable Void non-free repo; enabled by default |
| `--multilib` / `--no-multilib` | Enable/disable Void multilib; enabled by default |
| `--audio` / `--no-audio` | Enable/disable PipeWire/WirePlumber user sessions |
| `--bluetooth` / `--no-bluetooth` | Enable/disable the Bluetooth service |
| `--recommended` / `--no-recommended` | Install/skip the recommended CLI toolkit |
| `--vm-guest` / `--no-vm-guest` | Install `spice-vdagent` and enable `spice-vdagentd`; auto-detected in VMs |
| `--execute` | Actually partition and install |
| `--yes` | Skip the `ERASE <disk>` confirmation |
| `--dry-run` | Force plan mode |

## What it does

1. Validates the target disk, firmware mode (UEFI/BIOS), local Kawori repo and
   network.
2. Partitions GPT:
   - UEFI: 512 MiB ESP + ext4 root
   - BIOS: 1 MiB BIOS boot + ext4 root
3. Creates a 4 GiB swapfile and mounts the target at `/mnt`.
4. Copies XBPS keys into the target and installs `kawori-base`, the selected
   kernel (`linux` or `linux-lts`), the profile and optional recommended tools
   from the local Kawori repo + Void mirrors. VM installs also get
   `spice-vdagent` for host/guest clipboard integration.
5. Copies the signed Kawori repo to `/var/db/kawori/repo` in the target and
   configures it as a local repository.
6. Chroots and configures:
   - fstab (UUIDs), hostname, hosts, timezone, locale, keymap
   - user, password, root password (empty locks root), sudo for `wheel`
   - D-Bus, elogind, NetworkManager, cron/chrony/ACPI, gettys
   - Bluetooth and user audio according to the chosen toggles
   - `spice-vdagentd` when the installer detects a VM
   - LightDM/SDDM/greetd and seatd for the chosen profile
   - dwm/Wayland sessions through `kawori-session`
7. Re-applies Kawori branding/OpenRC defaults through the package hooks.
8. Generates dracut initramfs and installs GRUB for UEFI or BIOS.
9. Unmounts everything and reports completion.

The recommended list lives in `profiles/recommended.list`; it contains the
usual CLI quality-of-life packages (git, curl, ripgrep, fzf, btop, fastfetch,
etc.) and can be skipped with `--no-recommended`.

## Repository model

Kawori currently uses a **local-only repo**:

- the ISO contains `/var/db/kawori/repo`;
- the installer copies it to `/var/db/kawori/repo` on the target;
- `/etc/xbps.d/10-kawori.conf` points XBPS at that directory.

This means Kawori overlay packages install and reinstall offline. Void's own
packages still come from Void mirrors, so a network connection is required for
the initial desktop install. The local repo is a snapshot; rebuild the ISO to
carry newer Kawori packages.

## Known limitations / next work

- No LUKS, LVM, RAID or btrfs.
- Single-disk installs only.
- No separate swap partition, only `/swapfile`.
- Experimental `hyprland`/`dwl` profiles require their overlay packages to be
  built first.
- `--execute` needs a real VM/hardware test before it is trusted.
- `hwclock` is enabled on installed systems but disabled on the live ISO to
  avoid QEMU RTC timeouts.

## Test checklist in a VM

1. Create a disposable disk and boot the ISO.
2. Run the dry run first.
3. Run `--execute` with a throwaway password.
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
