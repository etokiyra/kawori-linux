# 2026-12-16 results

## Release-image XFCE retest

Installed from `out/kawori-offline-x86_64-20261216.iso` (and the preceding
`20261214` rebuild with `kawori-rice 0.3.1-8` and `xorg-xrandr`). The XFCE
theme and Hanami wallpaper applied on first login. Confirmed by the user.

## Custom LightDM theme

`kawori-greeter 0.1.0-4` adds `Kawori-Greeter`, a GTK theme for
`lightdm-gtk-greeter` with a translucent Hanami login card, rounded fields and
a muted `#D8A7A0` accent button. The installer writes a readable
`/etc/lightdm/lightdm-gtk-greeter.conf.d/10-kawori.conf` drop-in.

Verified on the XFCE test disk: the greeter reads the drop-in, renders the
Hanami wallpaper with the `test` login window, and the screenshot contains the
accent button (`2142` exact `#D8A7A0` pixels).

## Release images

```text
out/kawori-offline-x86_64-20261216.iso
25546bc6a54a6c7fb316321292e3f92c0fa8cedcd1e0a1763d8984a7063021f4

out/kawori-online-x86_64-20261216.iso
1eb87dc13833dfe12f99ee4b3d12307c039c6586c6428802742995e8f3bb9048
```

Built with `kawori-rice 0.3.1-8`, `kawori-desktop-x11 0.1.0-2`,
`kawori-greeter 0.1.0-4` and `kawori-installer 0.1.0-34`. Both `sha256sum -c`
checks pass.

## Fresh XFCE install on LUKS2

Installed from the serial test image with `--profile xfce --luks --autologin`:

- Layout: `vda1` ESP, `vda2` ext4 `/boot`, `vda3` `crypto_LUKS` 2 mapped to
  `/dev/mapper/kawori-root` (ext4 root).
- The harness patched the installed GRUB config from the live guest to add
  the serial console and `console=ttyS0`, then answered
  `Enter passphrase for /dev/vda3:` with the test passphrase on boot.
- Installed system booted, LightDM logged `test` in, and smoke reported
  **42 pass, 2 warn, 0 fail** (`sshd` stopped, no Spice channel).

Confirmed from the guest cmdline and mounts:

```text
cryptdevice=UUID=d202668a-...:kawori-root ... console=tty0 console=ttyS0,115200
/dev/mapper/kawori-root ext4 22G
/dev/vda2 ext4 973.4M /boot
/dev/vda3 crypto_LUKS 2
```
