# Changelog

All notable changes to Kawori are recorded here. The project is pre-alpha; the
format may change before the first release.

## Unreleased

### Added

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
- Alpine-style installer CLI with an interactive install default, explicit dry-run/plan mode, and profile lists.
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
