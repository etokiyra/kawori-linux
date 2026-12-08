# Testing

Kawori is only "working" when it boots in QEMU, reaches a shell, brings up the
network, and starts a graphical session. Test in that order.

## Build smoke checks

```sh
./scripts/check-host.sh
./scripts/fetch-upstream.sh
./scripts/bootstrap.sh
./scripts/build-packages.sh
```

Expected:

- `build/repo/*.xbps` contains `openrc`, `kawori-base`, `kawori-services`,
  `kawori-branding`, `kawori-session`, `base-system`, and the desktop metas.
- `xbps-query --repository=build/repo -s openrc` lists the package.
- No template copies remain uncommitted in `vendor/void-packages` (it is a
  disposable clone).

## ISO smoke checks

```sh
sudo ./iso/build-iso.sh
file out/kawori-*.iso
xorriso -indev out/kawori-*.iso -find / -name openrc-init
```

Boot the ISO with serial console:

```sh
KAWORI_SERIAL=1 ./scripts/vm/run-vm.sh --serial
```

Check, in order:

1. GRUB/Syslinux menu appears.
2. Kernel and initramfs load; dracut reaches `switch_root`.
3. OpenRC starts `sysinit` and `boot` without failed services.
4. `udev` populated `/dev`; `/dev/kvm` is not required in the guest.
5. `dbus` starts; `elogind` starts after it.
6. `NetworkManager` starts; `nmcli general status` works.
7. `bluetoothd` starts (may report no adapter in a VM).
8. An `agetty` getty appears on tty1 and on `ttyS0` when serial is enabled.
9. `rc-status` shows no `crashed` services (some may be `stopped` by design).
10. `poweroff`/`reboot` via `openrc-shutdown` works.

### Commands inside the live system

```sh
rc-status
rc-service --list
rc-service dbus status
rc-service elogind status
rc-service NetworkManager status
rc-service bluetoothd status
nmcli general status
bluetoothctl show
pgrep -a pipewire
pgrep -a wireplumber
wpctl status
ls -l /sbin/init /usr/bin/openrc-init
test ! -d /etc/runit && echo "no runit"
test ! -d /etc/sv && echo "no /etc/sv"
```

## Host/guest copy-paste and file sharing

`run-vm.sh` now gives you three ways to move text and files between the host and
the guest:

- **SSH:** host port `2222` is forwarded to guest port `22`:
  ```sh
  ssh -p 2222 test@127.0.0.1
  ```
  Enable `sshd` once in the guest:
  ```sh
  sudo rc-update add sshd default
  sudo rc-service sshd start
  ```
  SSH gives normal host-terminal copy/paste and `scp`.

- **9p shared folder:** the host directory `build/vm/share` is exposed with the
  mount tag `hostshare`. Mount it in the guest:
  ```sh
  sudo mkdir -p /mnt/host
  sudo mount -t 9p -o trans=virtio,version=9p2000.L hostshare /mnt/host
  ```
  Override the host directory with `--share DIR`.

- **QEMU clipboard:** when qemu-vdagent is available, the GTK clipboard channel
  is enabled automatically. VM installs get `spice-vdagent` and
  `spice-vdagentd` automatically from the installer. On an existing VM or the
  live image, install and start it manually:
  ```sh
  sudo xbps-install -S spice-vdagent
  sudo rc-update add spice-vdagentd default
  sudo rc-service spice-vdagentd start
  ```
  Log out and back in so the user-side `spice-vdagent` starts.

If the clipboard channel does not work, SSH is the reliable fallback.

## Installer test

Run the plan first:

```sh
sudo kawori-install --profile xfce --disk /dev/vda
```

Then execute against the disposable VM disk:

```sh
sudo kawori-install --execute --disk /dev/vda
```

Choose the desktop/WM and kernel interactively, then set the first user and
root passwords. The installer now checks that each password hash was actually
written. To inspect the target manually from the live session after the
installer unmounts it:

```sh
sudo mount <root-partition> /mnt
sudo chroot /mnt getent shadow <username> | cut -d: -f2 | cut -c1-3
sudo umount /mnt
```

For LUKS, mount `/dev/mapper/kawori-root` instead.

It must print `$6$`. A `!`, `x`, `*`, or empty field means the password was
not stored and the display manager will reject the login.

Expected:

- GPT with a 512 MiB ESP, optional unencrypted `/boot` for LUKS, and the chosen
  root filesystem;
- `/var/db/kawori/repo` and `/etc/xbps.d/10-kawori.conf` on the target;
- the internal disk boots to a graphical login with
  `./scripts/vm/run-vm.sh --disk-only --serial`;
- `rc-status` shows D-Bus, elogind, NetworkManager, Bluetooth and the display
  manager;
- the user is in `wheel` and `sudo -l` works.

Test the installer variants explicitly:

```sh
# ext4 default
sudo kawori-install --execute --disk /dev/vda

# XFS
sudo kawori-install --execute --disk /dev/vda --fs xfs

# Btrfs
sudo kawori-install --execute --disk /dev/vda --fs btrfs

# LUKS2 + Btrfs, separate unencrypted /boot
sudo kawori-install --execute --disk /dev/vda --fs btrfs --luks

# manual layout: reuse existing partitions
sudo kawori-install --execute --layout manual \
  --root-part /dev/vda3 --esp-part /dev/vda1
```

For LUKS, verify the passphrase is requested at boot, `/boot` is unencrypted,
the root mapper is active, and shutdown/reboot still work:

```sh
findmnt /
lsblk -f
sudo cryptsetup status kawori-root
sudo cat /etc/crypttab
```

## `rei` test

After a normal install:

```sh
rei --help
rei search firefox
rei info firefox
rei update
```

For the source workflow, use a small package and confirm the warning and
source-tree setup before building:

```sh
rei src-init
rei install-src <small-package>
```

Expected:

- `rei` warns that the package is community/third-party code;
- the default answer is **no**;
- the build runs as the normal user, not root;
- the final `xbps-install` uses sudo;
- a successful build installs the package from `hostdir/binpkgs`.

## Installed-system matrix

| Test | UEFI | BIOS |
| --- | --- | --- |
| ext4 root, swapfile | required | required |
| XFS root, swapfile | required | required |
| Btrfs root, swapfile | required | required |
| LUKS2 root + ext4 `/boot` | required | required |
| Manual partition layout | required | best effort |
| Bootloader install | GRUB EFI | GRUB BIOS |
| First boot to getty | required | required |
| NetworkManager DHCP | required | required |
| Audio (PipeWire) | required | required |
| Bluetooth | best effort in VM | best effort |
| Shutdown/reboot | required | required |

## Desktop smoke tests

For each profile, at minimum:

- display manager starts and accepts the user;
- session starts with `kawori-session`;
- `wpctl status` shows a sink;
- `nm-applet`/`plasma-nm`/`nm-tray` can see the network;
- `blueman`/`bluedevil` starts;
- polkit authentication works (`pkexec` or a settings dialog);
- no systemd errors in the session log.

## Regression tests to add

- A scripted QEMU boot that waits for a serial console marker and fails on
  `crashed` services.
- A package-content test: no `/etc/sv`, `/etc/runit` or `/var/service` in the
  installed rootfs.
- An installer dry-run test for every profile.
- A repo-signature verification test.

## Reporting bugs

Include:

- ISO filename and SHA-256;
- QEMU command line (or `run-vm.sh` flags);
- `rc-status`, `dmesg`, `journal`-equivalent (OpenRC logs: `/var/log/rc.log` if
  `rc_logger=YES`);
- `xbps-query -l` output;
- whether the test was live or installed.
