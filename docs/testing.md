# Testing

Kawori is pre-alpha. Test in QEMU first and on disposable hardware only. The
matrix below is work to do, not a claim that every cell has been done. Recorded
results under `docs/testing/results/` include all current desktop profiles,
UEFI and BIOS XFCE installs, ext4/XFS/Btrfs, all three kernels and LUKS2 root.
The final 2026-12-24 test image (`4099b953…b4eb805`, installer `0.1.0-51`)
passed manual-layout UEFI XFCE install and second boot, the destructive-input
rejection suite, disconnected offline LUKS2 `none`, and all desktop profiles
including Caelestia and end-4; an online-variant serial image also passed an
online install. Release-named offline (`7514a2f4…7b311e`) and online
(`61c56178…1186cf`) ISOs were built and checksum-verified but are unsigned
and have not yet been booted from the release-named files. Real hardware and
remaining failure injection remain open. See
`docs/testing/results/20261224/README.md` for exact evidence and build split.

## Test matrix

| Area | Cases |
| --- | --- |
| Firmware | UEFI (OVMF), BIOS (SeaBIOS) |
| Root filesystem | ext4, XFS, Btrfs |
| Encryption | unencrypted, LUKS2 root with separate `/boot` |
| Layout | full disk, manual partitions |
| Kernel | `linux-lts`, `linux`, `linux-zen` |
| Desktops | XFCE, Plasma, Cinnamon, MATE, LXQt, Hyprland (Caelestia/end-4), COSMIC, no-desktop |
| Display manager | LightDM (XFCE/Cinnamon/MATE/LXQt), SDDM (Plasma), greetd/tuigreet (Hyprland), greetd/cosmic-greeter (COSMIC) |
| Hardware | QEMU, one physical UEFI machine, one BIOS machine |

## Live image

- [ ] GRUB shows the Kawori menu and the Hanami background.
- [ ] The live rootfs mounts (Artix initramfs finds `label=KAWORI`).
- [ ] OpenRC reaches the `default` runlevel.
- [ ] Root login works (`root` / `kawori`).
- [ ] `kawori-install` starts and the dry-run plan is correct.
- [ ] NetworkManager, `nmcli` and `nmtui` work.
- [ ] `pacman -Sy` works against Artix mirrors.
- [ ] `artix-archlinux-support`, `archlinux-keyring` and
      `archlinux-mirrorlist` are installed.
- [ ] `pacman -Sl extra` and `pacman -Sl multilib` list packages.
- [ ] The Kawori repo is visible and trusted: `pacman -Sl kawori`.
- [ ] `kawori-install --dry-run` prints the installation plan.

## Installer

- [ ] It refuses to run without root.
- [ ] It refuses to run without network.
- [ ] It refuses a disk that contains the running root.
- [ ] It erases only after the typed confirmation (or `--yes`).
- [ ] UEFI install creates `/boot/efi` and a GRUB EFI entry.
- [ ] BIOS install writes the `i386-pc` GRUB core.
- [ ] ext4, XFS and Btrfs roots boot.
- [x] LUKS root prompts for the passphrase at boot (harness answers on serial, 2026-12-16).
- [ ] The user is in `wheel` and can `sudo`.
- [ ] The target contains `/var/db/kawori/repo` and `[kawori]` in pacman.conf.
- [ ] With Arch repos enabled, the target's pacman.conf has `[extra]` and
      `[multilib]` and `pacman -Sl extra` works.

## First boot

- [ ] GRUB shows the Kawori distributor name and background.
- [ ] The selected kernel and initramfs boot.
- [ ] OpenRC starts `dbus`, `elogind`, NetworkManager and the display manager.
- [ ] LightDM, SDDM or greetd starts and accepts the user.
- [ ] The desktop session reaches the Kawori wallpaper and theme.
- [ ] `DBUS_SESSION_BUS_ADDRESS` is non-empty inside the desktop session and
      `dbus-send --session ... ListNames` succeeds.
- [ ] LightDM starts the correct `user-session` for the profile.
- [ ] Audio works (`wpctl status`, a test sound).
- [ ] Bluetooth can be enabled (`bluetoothctl`).
- [ ] The QEMU window grabs the keyboard, so `Super` shortcuts reach the guest.
- [ ] Shutdown and reboot complete cleanly.

## Hyprland

Run both shell variants from a fresh online install:

### Caelestia - verified

Recorded 2026-12-10 in QEMU/UEFI with the online installer:

- greetd/tuigreet starts `start-hyprland` on tty7;
- the graphical session has a reachable D-Bus bus and PipeWire/WirePlumber;
- the Caelestia shell starts with the Hanami wallpaper, colours and Kawori
  branding;
- the smoke test reported no failures. The remaining warnings were AUR build
  orphans, a missing Spice channel, and the SSH shell not inheriting
  `HYPRLAND_INSTANCE_SIGNATURE` (the smoke test now discovers it).

The exact package versions from that run are not repeated here; they change
with every build. Still to verify for Caelestia: BIOS, real hardware, explicit
light/dark switching, ydotool input and the full GTK icon/cursor checks.

- [ ] greetd/tuigreet accepts the user and starts `start-hyprland` on BIOS and UEFI.
- [ ] `echo "$DBUS_SESSION_BUS_ADDRESS"` is non-empty inside the session.
- [ ] Hyprland starts the Caelestia or end-4 shell without a Lua/config error.
- [ ] `hyprctl version` responds and the compositor draws the Hanami wallpaper.
- [ ] The GTK apps use Papirus and Bibata Modern Ice (`gsettings get ...`).
- [ ] Caelestia: `caelestia scheme set -n hanami -m dark` and
      `caelestia wallpaper -f /usr/share/backgrounds/kawori/kawori-dark-3840x2160.png`
      both succeed, and the shell reloads the palette.
- [ ] end-4: `~/.config/quickshell/ii/scripts/colors/switchwall.sh --image ...
      --mode dark --type scheme-tonal-spot` updates the wallpaper and colours.
- [ ] `kawori-theme light` and `kawori-theme dark` switch wallpaper and palette.
- [ ] `ydotoold` is running and `ydotool` is usable from the session.
- [ ] `i2c-dev` and `uinput` are loaded (`lsmod`).
- [ ] Re-running `kawori-hyprland-setup` is idempotent.

## Installed-system smoke test

From the host, while the VM is running:

```sh
ssh -t -p 2222 test@127.0.0.1 'bash -s' < scripts/vm/smoke-test.sh
```

The script is read-only. It checks the base system, packages, `rei`, network,
OpenRC services, the desktop session, audio, hardware, boot files and recent
kernel errors, then prints a pass/warn/fail summary. `--json [FILE]` also
writes the same results as JSON; `make test` runs it over SSH and copies the
JSON to `build/test/smoke.json` by default. Set `KAWORI_VM_HOST`,
`KAWORI_VM_SSH_PORT`, `KAWORI_VM_USER` and `KAWORI_TEST_JSON` to change the
connection or output path. A failing `pacman -Qk`
is reported as a warning with its exit status and the offending output; it is
not counted as a pass.

Results are recorded under `docs/testing/results/YYYYMMDD/` with the
commands, logs and checksums used.

## Local lint

`make test-lint` runs the checks that do not need a VM: the voice pass, `bash
-n`/`sh -n` on every tracked shell script, ShellCheck at error level when it is
installed, and `shfmt -d`/`namcap` when those tools exist. Missing optional
tools are reported as warnings, not failures.

## Fresh-install smoke test

`make test-fresh` runs the same smoke test after an unattended XFCE install.
It needs a serial test ISO (`build/iso-serial`, see `docs/build.md`), boots it
on a blank disk, installs over the serial console, then boots the installed
disk and drives the smoke test through the QEMU guest agent because the
installed system does not enable SSH by default. The result lands in
`build/test/fresh-smoke.json`; the serial log and guest output stay in
`build/test/` for failed runs.

Set `KAWORI_TEST_PROFILE` (default `xfce`), `KAWORI_TEST_HYPR_SHELL`
(`caelestia` or `end4`), `KAWORI_TEST_DISK` and `KAWORI_TEST_ISO` to test
another profile or a specific image. `scripts/vm/e2e-install.py --luks` installs
a LUKS2 root, patches the guest GRUB config to use the serial console, answers
the passphrase during the smoke boot, then runs the normal checks. `KAWORI_TEST_FS` picks `ext4` (default), `xfs` or `btrfs`, `KAWORI_TEST_KERNEL` picks `linux-lts` (default), `linux` or `linux-zen`, and
`KAWORI_TEST_LAYOUT=manual` pre-creates existing partitions and verifies that
an existing UEFI ESP marker survives. `KAWORI_TEST_LUKS=1` selects LUKS2. `KAWORI_TEST_OFFLINE=1` selects the `none`
profile, transfers the install script over serial, and installs with no guest
NIC; the installed-system smoke boot re-enables networking.
`KAWORI_TEST_BIOS=1` uses SeaBIOS instead of OVMF, and
`KAWORI_TEST_AUTOLOGIN=1` logs the test user in before the smoke run. Autologin
also makes missing session, D-Bus and audio checks fatal. Successful runs must
also complete a guest-initiated clean power-off. Add `--autologin` when calling
`scripts/vm/e2e-install.py` directly to log `test` in before the smoke run; it
creates the `autologin` group that LightDM's PAM stack expects and starts a
graphics seat, so the session, D-Bus and audio checks run.

The test user in the scripts and these docs is `test`. `run-vm.sh` validates
`--disk`, `--share`, `--ssh-port`, `--memory` and `--cpus`, and gives each disk
its own QEMU guest-agent socket. `create-vm.sh --force` recreates the disk but
keeps `build/vm/OVMF_VARS.fd`, and warns that its UEFI boot entries may still
point at the old disk.

## ISO variants

- [ ] The offline ISO boots and exposes both online and offline modes.
- [ ] Offline mode installs the `none` profile with the network disconnected.
- [ ] The online ISO exposes only online mode.
- [ ] An offline install boots to a working NetworkManager/base system.

## Package and repo

- [ ] `make packages` produces packages and signatures.
- [ ] `make verify-repo` passes.
- [ ] `make publish` copies the repo to the website tree.
- [ ] A fresh install can `pacman -S` from the remote Kawori repo.
- [ ] `rei -i`, `rei -su`, `rei -u` and `rei -ai` behave as documented.

## Reporting

Include the ISO name, its SHA-256, the QEMU command or hardware, the installer
log (`/var/log/kawori-install.log`) and the relevant serial/kernel output.
