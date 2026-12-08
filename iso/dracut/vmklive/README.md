# Patched void-mklive dracut hooks

The upstream `void-mklive` dracut module assumes runit for the live user,
autologin, serial getty, accessibility services and display-manager disabling.
Kawori overlays these patched copies onto a disposable mklive tree in
`iso/build-iso.sh`.

| File | Change |
| --- | --- |
| `adduser.sh` | Hostname `kawori-live`; root password `kawori`; no live user by default. `live.user` or accessibility autologin creates a locked helper account and writes `/etc/conf.d/agetty.tty1`; no `/etc/sv`. |
| `getty-serial.sh` | Creates OpenRC `agetty.ttyS0`/`hvc0`/`hvsi0` service and runlevel symlink. |
| `accessibility.sh` | Enables `espeakup`/`brltty` OpenRC services if present. |
| `nomodeset.sh` | Removes display-manager services from the default runlevel instead of writing runit `down` files. |
| `locale.sh` | Writes `/etc/locale.conf`, `/etc/vconsole.conf` and `/etc/conf.d/keymaps`. |

Based on `void-mklive` at the commit pinned in `upstream/versions.env`
(BSD-2-Clause). Keep the upstream header and license when editing.

These scripts run **inside the initramfs**, not on the build host. They may only
use commands installed by `module-setup.sh` (`chroot`, `chmod`, `sed`, plus
dracut/busybox basics). Validate in QEMU with `KAWORI_SERIAL=1`.
