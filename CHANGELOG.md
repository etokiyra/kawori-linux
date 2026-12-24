# Changelog

All notable changes to Kawori are recorded here. The project is pre-alpha; the
format may change before the first release.

## Unreleased

### Added

- `kawori-greeter`: a neutral Hanami greeter theme for SDDM (QML) and a
  matching `Kawori-Greeter` GTK theme for LightDM (translucent card, rounded
  fields, muted accent button). The installer writes a
  `lightdm-gtk-greeter.conf.d` drop-in and selects the SDDM theme for Plasma.
- COSMIC gets the Hanami wallpaper and light/dark mode through its config
  files (`CosmicBackground/v1/all`, `CosmicTheme.Mode/v1/is_dark`), and
  `kawori-theme --check` reads them back.
- An experimental COSMIC profile (`kawori-desktop-cosmic`): `cosmic-session`,
  `cosmic-greeter` under greetd, the COSMIC apps, `openrc-settingsd`, and
  `/usr/bin/kawori-cosmic-session`, which starts a D-Bus/PipeWire session.
  It is online-only because the terminal, editor and monitor packages come
  from Arch `extra`.
- `kawori-theme --check` verifies the Hanami wallpaper, themes, cursor, font
  and GTK settings, plus the desktop's own XFCE, Cinnamon, MATE, LXQt or Plasma
  settings where the session is detectable. It fails on a missing asset or a
  stale setting.
- `rias` 0.1.0, an imperative nixpkgs package manager, packaged from the
  upstream static musl release and published in the signed repository.
- A complete Hanami rice for every desktop profile: Kawori light/dark Plasma
  colour schemes, GTK palette overrides, Papirus icons, Arc window themes,
  Inter/JetBrains Mono fonts and Bibata Modern Ice cursors (`kawori-cursors`).
- `kawori-theme` and `kawori-theme-watch` follow the desktop light/dark
  preference and reapply the matching Hanami wallpaper and palette.
- Hyprland profile with Caelestia and end-4 shells. The installer deploys the
  upstream dotfiles, provides the OpenRC services they expect, and applies the
  Hanami wallpaper, palette, icons, cursor and fonts to both.
- Hyprland uses greetd with tuigreet. `kawori-hyprland-session` supplies a
  D-Bus session and starts Hyprland through `start-hyprland`; `ydotoold` and
  the i2c/uinput modules are enabled from OpenRC.
- `yay-bin` is shipped for the upstream Caelestia/end-4 installers instead of
  compiling paru inside the installer.
- Caelestia gets a static `hanami` scheme generated from the Kawori palette;
  end-4 derives its palette from the Hanami wallpaper with `matugen`.
- The installer can optionally install `rias` and run `rias setup` as the
  target user (`--rias`, default no). It bootstraps a single-user Nix store
  under `/nix` and indexes nixpkgs.
- `os-release` now advertises `ID_LIKE=arch`.
- Two ISO variants: an offline image (main) carrying a signed no-desktop
  package bundle, and a network-only online image. The offline image supports
  both online and offline install modes; the online image supports online
  only.
- `make offline-repo` builds the self-contained no-desktop bundle. It is about
  800 MiB with `linux-firmware` and 380 MiB without.
- A `none` installer profile: a configured base system with no desktop, window
  manager or display manager. It is the offline-install target.
- `linux-firmware` is an installer option, auto-detected: enabled on bare
  metal, skipped in a VM, with `--firmware`/`--no-firmware` overrides.
- `artix-archlinux-support`, `archlinux-keyring` and `archlinux-mirrorlist`
  are installed from the first sync, and Arch's `extra`/`multilib`
  repositories are enabled in `pacman.conf` (Arch repos after the Artix ones).
  The installer has `--arch-repos`/`--no-arch-repos` (enabled by default).
- LightDM and SDDM are pointed at Kawori session wrappers that start
  `dbus-run-session` when needed, so every desktop gets a user
  `DBUS_SESSION_BUS_ADDRESS` without `systemd --user`.
- A libalpm hook (`95-kawori-branding.hook`) that re-applies Kawori branding
  after `filesystem` or Artix branding upgrades, so Kawori can own
  `/usr/lib/os-release` without shipping a conflicting file.
- `spice-vdagent` and `qemu-guest-agent` are installed together for VM guests.
- `kawori-desktop-hyprland` depends on `ydotool` and `i2c-tools`, and ships
  the `/etc/modules-load.d` entry for `uinput`. `i2c-tools` already provides
  the `i2c-dev` file, so the package no longer duplicates it. OpenRC's modules
  service reads that directory instead of `/etc/modules`.

### Changed

- **Kawori is now an Artix OpenRC distribution.** The Void/XBPS base, the
  custom OpenRC build and the hand-written service layer are gone. Kawori uses
  pacman, Artix's `system`/`world`/`galaxy`/`lib32` repositories and Artix's
  native `*-openrc` service packages.
- All overlay packages are now PKGBUILDs built with `makepkg` and published as
  a signed pacman repository (`repo-add --sign`, per-package `.sig`, GPG key in
  `build/keys`).
- The installer bootstraps the target with pacman (`pacman --root ... -Sy
  --needed`, the pacstrap layout), copies the live Artix keyring and
  mirrorlist, and writes the `[kawori]` repository into the target's
  `/etc/pacman.conf`.
- Installed systems use `mkinitcpio` and GRUB instead of dracut. LUKS installs
  add the `encrypt` hook and `cryptdevice=UUID=...:kawori-root`; GRUB's
  `GRUB_DEVICE` and `GRUB_DEVICE_UUID` are pinned for the chroot install.
- Kernels are Artix's `linux-lts` (stable, default), `linux` (mainline) and
  `linux-zen`; there is no Kawori kernel fork.
- The live ISO is a remaster of the pinned Artix OpenRC base image. `xorriso`
  extracts it, the `LiveOS/rootfs.img` squashfs is unpacked and repopulated in
  a chroot, repacked, and the ISO is rebuilt with the original BIOS/UEFI El
  Torito images and the volume label `KAWORI`.
- The build initialises the Artix keyring, imports the Kawori key and disables
  Artix's boot-time `pacman-init` (which would move the keyring to a tmpfs and
  drop the Kawori key), and disables `hwclock` in the live image to avoid the
  ~50 second RTC wait in QEMU.
- The installer profiles are now XFCE (default), KDE Plasma 6, Cinnamon,
  MATE, LXQt, Hyprland and experimental COSMIC, plus the no-desktop profile.
  Hyprland is online-only and asks for Caelestia or end-4.
- `rei` is now a Rust package manager backed directly by `libalpm`, not a
  wrapper around the pacman binary. It adds a transaction summary, parallel
  prefetching, lowercase shortcuts, recursive AUR dependency builds, a PKGBUILD
  safety review and optional bubblewrap sandboxing.
- `kawori-base` is a metapackage over Artix packages. The Void-era `openrc`,
  `kawori-services` and `base-system` packages were removed.
- PipeWire/WirePlumber start from a portable XDG autostart entry
  (`kawori-audio`) or `kawori-session`, not from a system service.
- The installer's online check now targets `kaworilinux.org:443` instead of
  an Artix host, and the kernel choices use the real package names
  (`linux-lts`, `linux`, `linux-zen`). The old `stable`/`mainline`/`zen`
  values remain accepted as aliases.
- Documentation, the README, the command cheat sheet and the ADRs were
  rewritten for the Artix base.
- The installer validates missing option values, timezone, locale and keymap;
  canonicalizes the target disk through `by-id`/`by-path` symlinks; uses
  `read -s` for secret prompts; keeps the Hyprland askpass helper in a private
  directory; writes Wi-Fi PSKs to a private keyfile; and cleans up sudoers
  drop-ins, askpass files and the copied resolver config on exit. `--profile
  none` installs no display manager.
- The ISO build re-verifies the pinned Artix base image at build time; a
  custom `KAWORI_BASE_ISO` needs `KAWORI_ALLOW_UNVERIFIED_ISO=1`. Downloads go
  to a `.part` file and are checksum-verified before rename.
- The package repository is built in `build/repo.new` and swapped in only
  after every package, signature and index step succeeds. `verify-repo.sh`
  checks package and index signatures and that `kawori.asc` matches the
  signing key fingerprint; the offline bundle verifies every package signature
  before signing its index.
- Build scripts use `pipefail`, and the squashfs rootfs timestamps follow
  `SOURCE_DATE_EPOCH`. The ISO is still not bit-for-bit reproducible because
  xorriso records its own timestamps.
- CI lints every tracked file with a shell shebang, plus `*.initd`, instead of
  only `*.sh`.
- `run-vm.sh` validates `--disk`, `--share`, `--ssh-port`, `--memory` and
  `--cpus`, and gives each disk its own QEMU guest-agent socket.
  `create-vm.sh --force` keeps `OVMF_VARS.fd` instead of deleting it.
- The smoke test no longer counts a failing `pacman -Qk` as a pass; it reports
  the exit status and the offending output as a warning.
- Rice skeleton files moved from `/etc/skel/gtk-*`, `/etc/skel/lxqt` and
  `/etc/skel/pcmanfm-qt` to their `.config` paths, so they land where the
  desktops look.
- Live-only console text moved out of `kawori-branding` and into the ISO: the
  installed `motd` and `issue` no longer say the system is a live image or
  print the live root password.
- Packages declare `backup=()` for files users are expected to edit, including
  the NetworkManager config, the rice configs and `/etc/rei/rei.conf`.
- `ydotoold` uses `/run/ydotoold` instead of `/tmp`, and
  `kawori-hyprland-session` moves a generated `hyprland.lua` to
  `.kawori-backup` instead of deleting it.
- `rei` lists `git` as a makedepend, and `kawori-rice` declares
  `LGPL-2.0-or-later` alongside `CC0-1.0`.
- pkgrel bumped for `kawori-base`, `kawori-branding`,
  `kawori-desktop-hyprland`, `kawori-rice`, `kawori-session` and `rei`.
- The README, installer README and several docs pages were refreshed for the
  current status: testing ISOs are public and there is no signed release.

### Removed

- `openrc`, `kawori-services`, `base-system`, the Hyprland stack packages, dwl,
  dwm and the niri/Hyprland/dwl/dwm profiles.
- `void-mklive`, `xbps-src`, `kawori-src.sh` and the static XBPS tooling.

### Fixed

- Manual partition validation returns success for a safe partition instead of
  leaking the running-root check's false status and aborting under `set -e`.
  This previously stopped every manual install before its first validation
  error or confirmation.
- `make test-lint` now has a recipe and actually runs `scripts/test-lint.sh`.
- The installer requires the Kawori public key and mandatory package
  signatures instead of falling back to `Optional TrustAll`. The ISO snapshot
  is preferred only during installation; the finished target prefers the
  remote repository so updates are not pinned to the image. Offline installs
  seed the target's configured repository sync databases from the ISO snapshot
  and copied Kawori repo, so package queries work before the first online sync.
- Manual layouts canonicalize every selected partition, reject aliases for the
  same partition, require FAT for a preserved ESP, refuse `/` or an already
  mounted target, and check swap capacity before formatting.
- Missing required services, system accounts and live-image provisioning steps
  now fail instead of producing a false-success install or ISO. The VM service
  uses the packaged name `spice-vdagent` (not `spice-vdagentd`), and target
  pacman GPG agents—including ones launched by package scriptlets inside the
  target chroot—are stopped before unmounting; remaining target-rooted
  processes are also terminated before final unmount. Build signals stop the ISO
  build after cleanup rather than letting it resume.
- Installer logs are refreshed on the target on success and failure, including
  late shell and bootloader stages. Final success also requires clean target
  unmounting and LUKS closure; cleanup errors are no longer discarded. Exit
  cleanup tracks ownership and cannot unmount the live root or close a LUKS
  mapping that this installer run did not open.
- COSMIC appears in the interactive profile menu, and internal package lists
  are no longer advertised as profiles.
- Wi-Fi password fallback uses `nmcli --ask` over stdin rather than exposing
  the PSK in process arguments; escaped colons and backslashes in SSIDs are
  parsed correctly.
- Hyprland shell setup relaxes sudo `verifypw` for its temporary NOPASSWD
  rule, so `rei`'s `sudo -v` succeeds even though the wheel rule requires a
  password; Caelestia's AUR build dependencies can now be installed. Caelestia
  completion checks run inside the target chroot so the absolute `qs` symlink
  resolves correctly.
- The VM smoke test fails on stopped required services/display managers and,
  with autologin, on a missing login session, D-Bus bus or audio. The install
  harness requires an explicit success marker, verifies a guest-initiated clean
  power-off, and can install offline with no guest NIC, transferring its script
  over serial instead of HTTP.

- XFCE wallpapers are set on the real connected output (`monitorVirtual-1`,
  `monitorHDMI-1`, ...) from `xrandr`, not only `monitor0`. XFCE ignored the
  skel `monitor0` entry and showed its default blue wallpaper.
  `kawori-theme --check` verifies the connected output. The X11 profile now
  depends on `xorg-xrandr` so the output can be queried.
- Artix's SDDM ships `/usr/bin/sddm-greeter` as a Qt5 binary, so the Plasma
  profile now depends on `qt5-declarative` and `qt5-quickcontrols2`. Without
  them SDDM exits 127 and never shows the greeter.
- The end-4 completion check tested `/usr/bin/qs` from outside the target
  chroot. `qs` is a symlink to `/usr/bin/quickshell`, so it resolved against
  the live system and looked missing even when the shell was installed.
- A failed pacman transaction is retried up to three times. Artix mirrors
  sometimes drop below the default 1 B/s watchdog during a large desktop
  transaction, which aborted the install with "failed to commit transaction
  (unexpected error)" instead of giving another mirror a chance.
- MATE applied the cursor theme to `org.mate.interface`, which MATE does not
  use. Set and check `org.mate.peripherals-mouse cursor-theme` instead.
- `kawori-theme` detects the running desktop from the session processes when
  `XDG_CURRENT_DESKTOP` is empty, so `--force` works from a tty or test
  harness as well as from autostart.
- `kawori-hyprland-session` exports `YDOTOOL_SOCKET`, so `ydotool` clients in
  the session use the system `ydotoold` socket instead of a missing per-user
  path.
- `ydotoold` starts again: `checkpath` takes `-o user:group`, not `-o user -g
  group`, so the service no longer aborts before creating `/run/ydotoold`. The
  socket owner is passed as a numeric UID:GID, which is what `ydotoold`
  accepts, so the input group can actually open it.
- `i2c-dev` and `uinput` are loaded once from `/etc/modules-load.d`. The
  package hook and installer no longer add the same modules to `/etc/modules`,
  which made `modprobe --first-time` print "Module already in kernel".
- UEFI installs mount the ESP as `vfat` explicitly. Auto-probing could fall
  through to `squashfs` when the live image had not loaded the `vfat` module,
  aborting with "Can't find a SQUASHFS superblock on vda1".
- Online installs read the ISO's signed Kawori snapshot before the remote
  repository, matching the documented order. The snapshot is copied into the
  target before the first pacman transaction, so the install uses the packages
  shipped on the image instead of whatever the website has at that moment.
- XFCE rice defaults moved from `/etc/xdg/xfce4/xfconf` to `/etc/skel/.config`.
  `kawori-rice` and `xfce4-settings` both shipped `xsettings.xml`, so a fresh
  XFCE install aborted with a file conflict.
- The installer used an undefined `ok` helper, so a successful Hyprland or
  `rias` install aborted before the bootloader. `ok` is now defined in
  `installer/lib/common.sh`.
- The Hyprland askpass helper now lives in a private `0700` directory owned by
  the target user, and is removed on every exit path together with the
  sudoers drop-ins.
- The target disk is resolved through `by-id`/`by-path` symlinks before
  partition paths are built or the running root disk is compared. The running
  root check also walks LUKS/LVM stacks and strips Btrfs subvolume suffixes.
- Missing option arguments and invalid timezone, locale or keymap values are
  rejected instead of reaching paths or generated config.
- Secret prompts use `read -s`, so an interrupt cannot leave terminal echo
  disabled.
- Wi-Fi PSKs are written to a private keyfile instead of the `nmcli` command
  line.
- The disk menu parses `lsblk` output with `read`, so a model name with spaces
  no longer shifts the fields.
- `kawori-session` and `kawori-audio` now start `pipewire-pulse`, so
  PulseAudio-compatible applications work alongside native PipeWire.
- The installed system lists `https://kaworilinux.org/repo` before the local
  ISO snapshot in `[kawori]`, so `pacman -Syu` sees new Kawori packages.
- `grub-mkconfig` no longer runs Artix's `31_efi_bootnext` or
  `60_memtest86+` inside the installer chroot; they can abort the generated
  GRUB configuration after `grub-install` has already succeeded.
- `install_bootloader` disables `30_uefi-firmware`, `40_custom` and
  `41_custom` while running `grub-mkconfig`, then restores them. Those scripts
  are optional and `30_uefi-firmware` can abort `grub-mkconfig` inside a
  chroot before it writes `/boot/grub/grub.cfg`.
- The installer requests `openrc`, `elogind-openrc` and `dbus-openrc`
  explicitly in the base transaction. Artix's `base` only requires the virtual
  `init-logind`, and pacman could otherwise choose `elogind-dinit` for it and
  then conflict with the `elogind-openrc` that `kawori-base` needs.
- The ISO builder no longer bind-mounts the host `/dev`. It creates a minimal
  `/dev` inside the live rootfs, unmounts lazily, and refuses to delete
  `build/iso-work` while anything is still mounted under it. A failed unmount
  followed by `rm -rf` previously deleted the host's device nodes.
- The ISO build creates `/var/cache/pacman/pkg` and disables pacman's
  `CheckSpace` inside the chroot (mountinfo paths do not match in a chroot),
  fixing "could not determine cachedir mount point" and the false "not enough
  free disk space" error.
- The ISO build excludes `system.posix_acl_*` xattrs when repacking (mksquashfs
  does not support them) and aborts if `kawori-install` was not installed into
  the live rootfs.

## Void-era development (historical, pre-migration)

The entries below describe the original Void/XBPS/OpenRC-fork design. They are
kept for history and no longer describe Kawori's base.

- Final combined Hanami wallpapers: light and dark versions at 1080p, 1440p and
  4K, with a flowing petal trail, oversized mark, sun ring and wordmark.
  `kawori-wallpaper light|dark` selects the variant for all DE/WM sessions.
- The ISO now carries a local signed Kawori repo for offline installs, while
  the target also gets `https://kaworilinux.org/repo` for online installs and
  updates. `scripts/publish-repo.sh` publishes the signed repo to the website.
- Every desktop and WM profile now installs a Kawori rice: Hanami wallpapers,
  Arc-Dark/Papirus-Dark defaults, `kawori-rice-apply` first-login setup, Waybar
  configurations for niri/Hyprland/dwl, wofi, rofi, dunst, mako, foot and
  session wrappers for niri, Hyprland, dwl and dwm.
- Hyprland 0.49.0 and its runtime stack are packaged from templates adapted
  from `hyprland-void` and built against Void's current `hyprutils`.
- dwl 0.9 is packaged against `wlroots-0.20` with a Kawori `config.h`.
- Both Hyprland and dwl profiles are now built by default, included in the
  local repo and selectable from `kawori-install` instead of being disabled
  experiments.

- Initial repository scaffold: architecture docs, ADRs, roadmap and upstream
  asset research.
- XBPS overlay with `openrc`, `base-system` replacement, `kawori-base`,
  `kawori-services`, `kawori-branding`, `kawori-session`, shared desktop
  dependencies and nine desktop/WM metapackages.
- OpenRC init scripts for udev, D-Bus, elogind, NetworkManager, BlueZ, iwd,
  lightdm, sddm, greetd, seatd, acpid, cronie and chrony.
- Alpine-style installer CLI with an interactive install default, explicit
  dry-run/plan mode, and profile lists.
- Full installer backend: GPT/ESP/ext4/swapfile, xbps target install, local
  repo/key copy, chroot configuration, users/passwords, OpenRC services,
  dracut and GRUB for UEFI/BIOS, plus opt-in non-free/multilib repos.
- Installer now supports ext4, XFS and Btrfs roots, full-disk or manual
  partition layouts, and optional LUKS2 root encryption with a separate
  unencrypted `/boot`. Btrfs and XFS swapfiles use their filesystem-specific
  creation paths.
- `rei` package helper: friendly XBPS commands plus opt-in Void source-package
  build/install via `xbps-src`, with a clear community-code warning.
- Fix `rei install-src` capturing `xbps-src` build output into the local
  repository path; build logs now go to stderr and only the built package path
  is captured.
- `kawori-base` now pulls `cryptsetup` so LUKS installs can format and unlock
  the target.
- `kawori-src` helper for importing and building Void source templates.
- `kawori-base` now depends on XBPS, so the live image actually has
  `xbps-install`/`xbps-query` for the installer.
- Installer now offers a desktop/WM menu, stable or LTS kernel, audio and
  Bluetooth toggles, multilib by default, and a recommended CLI toolkit.
- Kawori ASCII installer banner, colored installer UI, and a rewritten live motd.
- The live ISO boots on the Hanami splash: a black background with the
  magenta/purple/red mark and wordmark, centered, with black/white menu text.
  Installed systems get the same splash as their GRUB background.
- Fix profile-menu output capture, accept lowercase timezone abbreviations, and
  add `poweroff`/`reboot`/`halt` wrappers plus ncurses/terminfo and a dracut
  install item so initramfs shutdown tools are present.
- Fix installer passwords being silently discarded: Void's PAM-enabled
  `chpasswd` only writes `/etc/shadow` when given a crypt method. Use
  `chpasswd -c SHA512`, verify the resulting `$6$` hash, and fail loudly if it
  was not stored.
- Keep the GRUB/Syslinux background directives enabled so the Hanami splash
  is visible behind the boot menu.
- `/usr/bin/init` is a wrapper that ignores dracut/kernel argv (except OpenRC's
  `reexec` handshake), fixing "loglevel=4 is an invalid runlevel".
- Patched void-mklive dracut hooks for OpenRC autologin/serial/accessibility.
- Static-XBPS build scripts, ISO wrapper and QEMU/KVM VM helpers.
- VM helpers now forward host port 2222 to guest SSH, share
  `build/vm/share` over 9p, enable the QEMU/SPICE clipboard channel when
  available, and clear stale OVMF variables when a test disk is recreated.
- `kawori-services` now ships an OpenRC `sshd` service, so SSH can be enabled
  in the installed system and in the live image.
- Added OpenRC units and a documented service matrix for `polkitd`, `smartd`,
  `rsyncd`, `fancontrol`, `dmeventd`, `uuidd`, `cupsd`, `avahi-daemon`,
  `spice-vdagentd` and `qemu-ga`; none of the optional units are enabled by
  default.
- VM installs now install `spice-vdagent` and enable `spice-vdagentd`
  automatically; SSH remains opt-in.
- `kawori-install` alone now performs the interactive install; `--dry-run`
  and `--plan` keep the non-destructive plan mode.
- Final Kawori logo: **Hanami**, a three-arm interlocking fork with a central
  octagonal negative space, in magenta/purple/red. Includes light, dark, mono,
  wordmark and lockup assets.
- Hanami terminal art in `/etc/issue` and `/usr/share/kawori/`
  (`logo.txt`, `logo-small.txt`, `logo-medium.txt`, `logo-large.txt`).
- The live image now logs in as `root` with password `kawori`; the normal boot
  entry has no autologin and no default `kawori` live user. The live motd points
  at the website and tells you to run `kawori-install`; nothing is auto-started.
- The installer checks internet access before asking for disk options and
  offers a NetworkManager Wi-Fi picker, `nmtui`, retry diagnostics and abort.
- Branding URLs now point at `https://kaworilinux.org`. Void's binary mirrors
  still provide the packages, so the installer network check remains required.

### Fixed

- All graphical profiles now pull `mesa-dri`, so Wayland compositors and X11
  desktops have working Mesa/EGL/GBM drivers on new installs.
- greetd no longer shares VT1 with `agetty.tty1`. Wayland profiles run greetd
  on VT2 and disable `agetty.tty2`; tty1 remains a recovery console.
- dwl is built with XWayland support, and the profile installs
  `xorg-server-xwayland`.
- The dwl session wrapper no longer exports `WAYLAND_DISPLAY` to dwl itself,
  which made wlroots choose the nested Wayland backend and fail. Only the
  helper clients get `WAYLAND_DISPLAY=wayland-0`.
- `run-vm.sh` now uses `grab-on-hover=on` so `Super` shortcuts reach the guest
  instead of the host window manager; `Ctrl+Alt+G` toggles the grab.
- The installer kernel menu now distinguishes 6.18 LTS (`stable`, default),
  6.12 LTS (`lts`) and 7.3 (`mainline`). Void already packages all three; no
  Kawori kernel fork is required for 7.3.
- XFS installs no longer fail at `grub-install` with "unknown filesystem".
  `mkfs.xfs` now disables the `exchange`, `parent` and `metadir` incompatible
  features that GRUB 2.12 cannot read.
- Live ISO no longer drops to the dracut debug shell on a normal, non-serial
  boot. The patched `getty-serial.sh` pre-pivot hook used `exit 0`; dracut
  sources hooks into PID 1, so that exit fired dracut's EXIT trap. It now
  returns from the hook.

### Verified

- `xbps-src binary-bootstrap` succeeds on Artix Linux with user namespaces.
- `openrc-0.64.4_1.x86_64` builds as a Void package and installs
  `/usr/bin/openrc-init` with a `/usr/bin/init` symlink.
- The full stable overlay builds: 15 signed packages (OpenRC, base, services,
  branding, session, `rei` and seven desktop metas).
- The signed local repo is queryable by XBPS with the generated dev public key.
- Branding and OpenRC config overrides use `INSTALL` hooks instead of
  `replaces`; file ownership conflicts with `base-files`/`openrc` are gone.
- A throwaway-root install of `base-files` + `kawori-branding` applies the
  Kawori `os-release` correctly.
- Live ISO postsetup re-runs package configuration after all tools exist,
  explicitly applies branding/OpenRC defaults, and creates the D-Bus, BlueZ,
  polkit, seatd and chrony system accounts.

### First boot

- The Kawori live ISO boots on OpenRC 0.64.4 with Kawori branding.
- `openrc-init` is `/sbin/init`; no runit files are present.
- D-Bus, elogind, NetworkManager, BlueZ, chrony and cron start successfully.
- NetworkManager reports a connected link in QEMU.
- `/etc/shells` and the `uucp` group are present; live `hwclock` is skipped to
  avoid the QEMU RTC timeout.
