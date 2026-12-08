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

Boot the ISO. For a serial console, build a serial image once and attach the
serial port:

```sh
KAWORI_SERIAL=1 sudo ./iso/build-iso.sh
./scripts/vm/run-vm.sh --serial
```

Also boot once **without** a serial console. A normal GUI boot must reach the
getty; a dracut "Signal caught!" debug shell here means a sourced pre-pivot
hook called `exit`.

Check, in order:

1. GRUB/Syslinux menu appears on the centered Hanami black splash with
   monochrome menu text (no Void art, no plain black-only screen).
2. Kernel and initramfs load; dracut reaches `switch_root`.
3. OpenRC starts `sysinit` and `boot` without failed services.
4. `udev` populated `/dev`; `/dev/kvm` is not required in the guest.
5. `dbus` starts; `elogind` starts after it.
6. `NetworkManager` starts; `nmcli general status` works.
7. `bluetoothd` starts (may report no adapter in a VM).
8. An `agetty` getty appears on tty1 and on `ttyS0` when serial is enabled.
   The pre-login screen shows "Welcome to Kawori Linux!", the block logo, and
   "Username: root / Password: kawori".
9. Log in as `root` with password `kawori`. The motd welcomes you, points at
   `https://kaworilinux.org`, and says to run `kawori-install`. It must not
   repeat the logo or auto-start the installer.
10. `rc-status` shows no `crashed` services (some may be `stopped` by design).
11. `poweroff`/`reboot` via `openrc-shutdown` works.

### Commands inside the live system

```sh
cat /etc/issue
cat /etc/motd
test -f /etc/kawori-live && echo "live marker present"
getent passwd root
getent passwd kawori || echo "no default live user"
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

## Installer network check

The installer must handle an offline live image before it touches a disk.

1. In the live system, simulate no connectivity:

   ```sh
   nmcli networking off
   ```

2. Start an interactive install and verify that it prints "No internet
   connection detected", offers Wi-Fi / nmtui / retry / abort, and does not
   reach the disk menu until a connection works:

   ```sh
   kawori-install
   ```

3. Bring networking back:

   ```sh
   nmcli networking on
   ```

4. Run `kawori-install` again and confirm it reports "Network is online" before
   the desktop menu.

## SSH into the installed system

`kawori-base` installs OpenSSH, but `sshd` is not enabled by the installer. On
the installed system's console, log in as the first user and run:

```sh
sudo rc-update add sshd default
sudo rc-service sshd start
rc-service sshd status
```

Then from the host, while `run-vm.sh` is running:

```sh
ssh -p 2222 <your-user>@127.0.0.1
```

The QEMU helper forwards host port `2222` to guest port `22`. To make SSH
permanent, keep the `rc-update add sshd default` line; `rc-service sshd start`
is only needed for the current boot.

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
kawori-install --dry-run --disk /dev/vda
```

Then install against the disposable VM disk:

```sh
sudo kawori-install --disk /dev/vda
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
- the internal disk boots to the Hanami splash and then a graphical login with
  `./scripts/vm/run-vm.sh --disk-only --serial`;
- `/etc/default/grub` has `GRUB_BACKGROUND="/boot/grub/kawori-splash.png"` and
  `/boot/grub/kawori-splash.png` exists;
- for niri/Hyprland/dwl, greetd is on VT2 and `agetty.tty2` is not in the
  default runlevel; tty1 still gives a recovery getty;
- `rc-status` shows D-Bus, elogind, NetworkManager, Bluetooth and the display
  manager;
- the user is in `wheel` and `sudo -l` works.

### Expected `xbps-pkgdb` noise

`sudo xbps-pkgdb -a` is not a clean check on Kawori yet. It reports:

- missing `/etc/sv/...` files, because Kawori deliberately removes the runit
  service directories;
- a `base-files` hash mismatch for `/usr/lib/os-release`, because
  `kawori-branding` intentionally overrides the Void file;
- a dangling `/etc/runlevels/boot/hwclock` symlink on VMs, where `hwclock` is
  deliberately disabled.

These are not install failures. For a useful database check, skip file hashes:

```sh
sudo xbps-pkgdb -a --checks dependencies,alternatives,pkgdb
```

Test the installer variants explicitly:

```sh
# ext4 default
sudo kawori-install --disk /dev/vda

# XFS
sudo kawori-install --disk /dev/vda --fs xfs

# Btrfs
sudo kawori-install --disk /dev/vda --fs btrfs

# latest 7.3 kernel (expert)
sudo kawori-install --disk /dev/vda --kernel mainline

# LUKS2 + Btrfs, separate unencrypted /boot
sudo kawori-install --disk /dev/vda --fs btrfs --luks

# manual layout: reuse existing partitions
sudo kawori-install --layout manual \
  --root-part /dev/vda3 --esp-part /dev/vda1
```

For Wayland profiles, verify greetd gets clean input:

```sh
cat /etc/greetd/config.toml
rc-update show default | grep -E 'greetd|agetty.tty2'
```

`vt = 2` should be set and `agetty.tty2` should not appear. Press
`Ctrl+Alt+F2` to reach greetd; `Ctrl+Alt+F1` returns to the recovery getty.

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

## Desktop rice checks

Every profile should come up with a usable first rice:

```sh
ls /usr/share/backgrounds/kawori
ls ~/.config/waybar ~/.config/wofi ~/.config/rofi ~/.config/dunst ~/.config/mako
```

- XFCE, Cinnamon, MATE, LXQt and Plasma: wallpaper applied on first login,
  Arc-Dark / Papirus-Dark where supported.
- niri/Hyprland/dwl: Waybar visible, wallpaper visible, mako notifications.
- dwm: feh wallpaper, dunst notifications, dwm bar.
- `kawori-rice-apply` marker exists after first login:

  ```sh
  ls ~/.config/kawori/rice-applied
  ```

Remove the marker and log out/in to reapply the defaults.

## Desktop smoke tests

For each profile, at minimum:

- display manager starts and accepts the user;
- the QEMU window grabs the keyboard, so `Super` shortcuts reach the guest;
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
