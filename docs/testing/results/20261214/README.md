# 2026-12-14 fresh XFCE install

First fresh install from the serial test image, driven end to end by
`make test-fresh`.

- Image: `out/kawori-test-offline-x86_64-20261213.iso`
  SHA-256 `f4fe3830a89a86981672e28b4c55ff35bff98192314c2900127ece332f3bcf31`
- VM: QEMU/KVM q35, 4 CPUs, 4 GiB RAM, UEFI/OVMF, blank 24 GiB virtio disk
- Network: QEMU user networking
- Install:
  `kawori-install --yes --online --disk /dev/vda --profile xfce --fs ext4 --layout full --kernel linux-lts --no-recommended`
- Packages from the ISO snapshot: `kawori-rice 0.3.1-2`,
  `kawori-desktop-xfce 0.1.0-2`
- Result: installer printed `KAWORI-INSTALL-OK`, the disk booted to LightDM
  under UEFI, and the smoke test reported **35 pass, 6 warn, 0 fail**
  (`kawori-smoke-v1`).

The installer used the signed Kawori snapshot inside the image, not the
published repository. The ESP mounted as vfat, the XFCE transaction completed,
and the installed disk booted on its own EFI entry.

Warnings, all expected for an unattended run that stops at the login screen:

- `sshd` is stopped; the installer does not enable it.
- `spice-vdagentd` is stopped; the VM has no Spice channel.
- There is no login session for `test`, so there is no user D-Bus address, no
  `/run/user/1000` and the audio checks are skipped.

Not covered by this run: logging in and using the desktop, session audio,
BIOS/SeaBIOS, XFS, Btrfs, LUKS, manual partitioning, other profiles, Hyprland,
real hardware, and the online ISO variant.

Reproduce:

```sh
touch build/iso-serial
make packages
sudo make iso-offline
make test-fresh
```

The JSON result is written to `build/test/fresh-smoke.json`; the serial log and
guest output stay next to it.

## End-4 service fixes on an existing disk

This is not a fresh install. The existing end-4 disk (`build/vm/kawori.qcow2`,
UEFI) was booted after restoring its removable-media EFI loader, and the two
changed packages were upgraded from the signed local repository:

- `kawori-desktop-hyprland` 0.1.0-12 → 0.1.0-16
- `kawori-rice` 0.3.0-2 → 0.3.1-3

Checks:

- `/etc/modules` has no `i2c-dev` or `uinput` lines; only
  `/etc/modules-load.d/uinput.conf` and the files from `i2c-tools` and
  `ddcutil` request those modules.
- `rc-service ydotoold restart` starts the service and creates
  `/run/ydotoold/ydotoold.sock` with mode `660 root:input`.
- `runuser -u test -- env YDOTOOL_SOCKET=/run/ydotoold/ydotoold.sock ydotool debug`
  connects and exits 0.
- `kawori-theme --check` reports every asset present.
- Smoke test: **45 pass, 5 warn, 0 fail**.

Warnings: 11 AUR build orphans, `sshd` stopped, no Spice channel, no logged-in
Hyprland session (greetd waits at tuigreet), and `hyprctl` cannot reach a
compositor. `i2c-tools` and `ddcutil` both request `i2c-dev`; the second load
prints "Module already in kernel", which is upstream duplication and does not
fail the modules service.

The fresh end-4 install did not finish: two runs were ended by the install
timeout while the Artix mirrors were still delivering the desktop package set.
The package fixes above were validated on the existing disk instead. A fresh
end-4 install remains open.

## XFCE session check

The installed XFCE disk was booted with `virtio-vga` and LightDM autologin.
LightDM's PAM stack only skips the password prompt for users in the
`autologin` group, so the test added `test` to that group first. The session
started (`xfce4-session`, panel, power manager, notifyd) and
`kawori-theme --check` passed inside it, including the GTK settings.

Smoke test with the session running: **42 pass, 2 warn, 0 fail**. The two
warnings are `sshd` (not enabled by the installer) and the missing Spice
channel. The D-Bus check found the bus from the `xfce4-session` environment and
reported it reachable.

## Release images

Built from the same tree after `kawori-rice 0.3.1-8`,
`kawori-desktop-x11 0.1.0-2`, `kawori-greeter 0.1.0-2` and
`kawori-installer 0.1.0-33`, without the serial test marker:

```text
out/kawori-offline-x86_64-20261214.iso
5a2d1b9f83fc6fb41734587cf49f8b07f98cd0ef9f246103ce4ded24faed8a04

out/kawori-online-x86_64-20261214.iso
13f1acde4b8652aa1f8cb95b8b029039ccec9ece40082327d63a19ac7b8e8876
```

## Fresh install with a desktop session

The final run uses the serial test image built from the same tree as the
release images:

- Image: `out/kawori-test-offline-x86_64-20261214.iso`
  SHA-256 `816534cf52b2b16846dbe62a4e1eca1737950d0908fed72a0e13c9a0b3d9e4d0`
- Install: XFCE, online mode, ext4, full disk, `linux-lts`
- Installed from the ISO snapshot: `kawori-rice 0.3.1-3`,
  `kawori-desktop-xfce 0.1.0-2`
- Smoke with autologin: **42 pass, 2 warn, 0 fail**

The session checks pass this time: `login session for test`, `Hanami rice
assets present`, `graphical session bus address found` and `session bus
reachable`. The two warnings are the stopped `sshd` (not enabled by the
installer) and the missing Spice channel.

This is the first run where the same image installs, boots, logs in, applies
the rice and reports a reachable user bus without hand-editing the disk
afterwards.

## Fresh install on BIOS

The same serial test image, installed under SeaBIOS on a blank 24 GiB disk
with XFCE and autologin:

- Installer wrote the GPT BIOS boot partition and GRUB `i386-pc`.
- The installed disk booted and started a real XFCE session.
- Smoke: **41 pass, 3 warn, 0 fail**.

The warnings are `booted via BIOS/legacy` (expected on this firmware),
`sshd` stopped, and the missing Spice channel. This is the first recorded BIOS
install.

## Fresh install on XFS

Same serial test image and UEFI/autologin path, with an XFS root:

- Root: `/dev/vda2` on XFS, 23.4 GiB.
- The 4 GiB swapfile was created and active.
- The installed disk booted and started an XFCE session.
- Smoke: **42 pass, 2 warn, 0 fail** (`sshd` stopped, no Spice channel).

This covers the XFS cell for the XFCE/UEFI path.

## Fresh install on Btrfs

Same serial test image and UEFI/autologin path, with a Btrfs root:

- Root: `/dev/vda2` on Btrfs, 23.5 GiB.
- The swapfile was created and active.
- The installed disk booted and started an XFCE session.
- Smoke: **42 pass, 2 warn, 0 fail** (`sshd` stopped, no Spice channel).

This covers the Btrfs cell for the XFCE/UEFI path.

## Fresh install on Cinnamon

Same serial test image and UEFI/autologin path, Cinnamon profile:

- Session: Cinnamon reached the desktop as `test`.
- Hanami rice assets present.
- Smoke: **42 pass, 2 warn, 0 fail** (`sshd` stopped, no Spice channel).

The first Cinnamon run warned that it could not find the session bus because
the smoke looked for `cinnamon-session`; Cinnamon's process is `cinnamon`. With
that name added, the bus and session checks pass.

## Rice verification

`kawori-theme --check` was run as `test` inside the actual sessions, not just
as root at the login screen:

- XFCE: GTK theme, icon theme, cursor theme, window theme and wallpaper all
  reported `ok` from the xfconf channel files.
- Cinnamon: `gsettings` read back `Arc-Dark`, `Papirus-Dark`,
  `Bibata-Modern-Ice`, `Inter 10` and the Hanami wallpaper URI.
- MATE: the first check found the cursor theme unset. `kawori-theme` wrote it
  to `org.mate.interface`, which MATE does not use. After changing the key to
  `org.mate.peripherals-mouse cursor-theme` and rerunning with the session bus,
  the value read back as `Bibata-Modern-Ice` and every MATE check passed.

The MATE failure is why the check now reads the desktop's own settings instead
of trusting the GTK file alone.

## Fresh install on LXQt

Same serial test image and UEFI/autologin path, LXQt profile:

- Installed `kawori-rice 0.3.1-5` from the ISO snapshot.
- Session reached the desktop as `test`.
- Smoke: **42 pass, 2 warn, 0 fail** (`sshd` stopped, no Spice channel).
- `kawori-theme --check` read the LXQt config back: icon theme, cursor theme
  and wallpaper all `ok`.

`pcmanfm-qt --set-wallpaper` aborts when run without the session bus, so the
harness relies on the written `settings.conf`; the check confirms that value.

## Fresh install on Plasma

Same serial test image and UEFI path, Plasma profile with SDDM autologin:

- SDDM logged `test` into `startplasma-wayland`; the session bus is reachable.
- Smoke: **42 pass, 2 warn, 0 fail** (`sshd` stopped, no Spice channel).
- `kawori-theme --check` read `kdeglobals` and reported the Plasma icon theme
  and colour scheme (`KaworiHanami`) as `ok`.

The `--force` path in the harness still probes for a MATE session, which fails
harmlessly on Plasma; the installed autostart had already applied the rice.

## Fresh install with the none profile

Same serial test image and UEFI path, `none` profile (base system, no desktop):

- The installer produced a bootable base system with no display manager.
- Smoke: **35 pass, 6 warn, 0 fail**.

The warnings are the expected missing login session, D-Bus address, user
runtime directory and audio checks, plus stopped `sshd` and the absent Spice
channel. The first run failed because the smoke required `kawori-rice`; that
package is intentionally absent here. The check now skips rice when the
package is not installed.

## Not tested in this record

- **LUKS2 root:** the installed system has no serial console, and the harness
  cannot enter the boot passphrase.
- **Manual partitioning:** the harness only performs full-disk installs.
- **Fresh Hyprland/end-4:** earlier runs were stopped by the install timeout
  while the Artix mirrors were still delivering the desktop set. The package
  fixes were validated on the existing end-4 disk; a longer fresh run is in
  progress and will be recorded separately.
- **Real hardware**, and combinations not listed above such as BIOS with XFS
  or Btrfs.
- **Installing from the release-named images:** the matrix used the serial test
  image, which carries the same package set.

These are open cells, not failures.

## Fresh install on Hyprland with end-4

The same serial test image, UEFI, `hyprland` profile with `--hypr-shell end4`:

- `kawori-desktop-hyprland 0.1.0-16`, `kawori-rice 0.3.1-5`.
- `ydotoold` is running and its socket is usable.
- The installed disk contains `/usr/bin/quickshell`, `~/.config/quickshell/ii`,
  `hyprland.lua`, the uv venv, and the `illogical-impulse-*` packages.
- Smoke at tuigreet: **41 pass, 8 warn, 0 fail**. The warnings are the missing
  login session/D-Bus/audio at the greeter, stopped `sshd`, no Spice channel,
  11 AUR orphans, and `hyprctl` without a compositor.

The installer printed an "incomplete" warning even though the shell was
present. `/usr/bin/qs` is a symlink to `/usr/bin/quickshell`; the check tested
it from outside the chroot, so it resolved against the live image. The check
now runs inside the chroot. A session-level end-4 check still needs a greetd
autologin path.

## End-4 session check

The installed end-4 disk was booted through greetd's `[initial_session]` with
`/usr/bin/kawori-hyprland-session`, then the smoke test ran with the session
live:

- **48 pass, 3 warn, 0 fail**
- `ydotoold` running, `Hyprland compositor responding`, login session for
  `test`, graphical session bus reachable.
- The only warnings are 11 AUR build orphans, `sshd` stopped and the missing
  Spice channel.

This is the session-level end-4 result that the earlier greeter-only run could
not provide.

## Fresh install on COSMIC

Same serial test image, UEFI, `cosmic` profile:

- `kawori-desktop-cosmic 0.1.0-1` with `cosmic-session`, `cosmic-greeter`
  under greetd and `openrc-settingsd`.
- The session started as `test`: `cosmic-settings-daemon`, the portal and
  BlueMan were running, and PipeWire/PulseAudio responded.
- Smoke: **43 pass, 2 warn, 0 fail** (`sshd` stopped, no Spice channel).

The first run warned that the session bus was not found because the smoke did
not know `cosmic-session`; adding that process fixed it.

COSMIC theming is not applied yet. The profile installs and logs in, but the
Hanami palette needs COSMIC's config/wallpaper tooling; that remains open.

## Greeter themes

`kawori-greeter` was installed on the Plasma and XFCE disks and rendered with
the session autologin disabled.

- **SDDM:** the theme loads and the greeter connects. The screen shows the
  Hanami wallpaper, `Kawori Linux`, `Hanami`, the user, clock, date and the
  power actions. Artix's `/usr/bin/sddm-greeter` is a Qt5 binary; the Plasma
  profile now depends on `qt5-declarative` and `qt5-quickcontrols2`. Without
  them SDDM exits 127 before showing the greeter.
- **LightDM:** `lightdm-gtk-greeter` starts with the installer's
  `lightdm-gtk-greeter.conf`, showing the Hanami wallpaper and the login
  panel with Arc-Dark, Papirus-Dark and Inter.

Both screens were captured with QEMU `screendump` and checked with OCR.

## COSMIC theme check

`kawori-theme --force` and `--check` were run as `test` in the installed
COSMIC session with the current rice script:

```text
ok COSMIC mode
ok COSMIC wallpaper
```

The mode file `CosmicTheme.Mode/v1/is_dark` and the background
`CosmicBackground/v1/all` RON file both read back correctly. The Hanami
palette/accent is not generated into COSMIC's theme bundle yet; mode and
wallpaper are the applied part.

## Release-image XFCE wallpaper regression

Installing XFCE from the release image showed the LightDM theme and the GTK
settings but left XFCE's default blue wallpaper on screen.

Cause: the skel file and `kawori-theme` wrote `monitor0`, while XFCE keys
wallpapers by the connected output name. On QEMU that is `Virtual-1`, so the
value landed on `/backdrop/screen0/monitor0/workspace0/last-image` and xfdesktop
ignored it. `--check` only looked for the path somewhere in the XML, so it
reported a false pass. The X11 profile also lacked `xorg-xrandr`.

Fix: `kawori-theme` queries connected outputs with `xrandr`, sets
`monitor<output>/workspace0/last-image` and `image-style`, and `--check`
verifies the connected output. `xorg-xrandr` is now an X11 profile dependency.

Verified on the installed release-image disk: `xrandr` reports `Virtual-1`,
`monitorVirtual-1` contains the Hanami wallpaper, the screenshot is near-black
Hanami colours instead of XFCE blue, and the check prints
`ok XFCE wallpaper (Virtual-1)`.

### Release-image retest

The rebuilt release image (`5a2d1b9f…`, with `kawori-rice 0.3.1-8` and
`xorg-xrandr`) was installed with the XFCE profile and tested by the user:
the theme and the Hanami wallpaper applied correctly on first login.

## LightDM Kawori-Greeter theme

`kawori-greeter 0.1.0-4` adds the `Kawori-Greeter` GTK theme for
`lightdm-gtk-greeter`: a translucent login card over the Hanami wallpaper,
rounded fields, a muted `#D8A7A0` accent button and dark panels. The installer
writes `/etc/lightdm/lightdm-gtk-greeter.conf.d/10-kawori.conf` with mode
`644` in a `755` directory instead of owning the package's config file.

Verified on the XFCE disk: the greeter reads the drop-in
(`[Configuration] Reading file .../10-kawori.conf`), renders the Hanami
wallpaper with the `test` login window, and the screenshot contains the
accent button (`76x33`, 2142 exact `#D8A7A0` pixels). Two issues were fixed
during testing: the drop-in directory needed `755` for the `lightdm` user, and
`#login_window .button` outranked `#login_button`, hiding the accent fill.
