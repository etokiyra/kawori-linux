# Kawori Linux Roadmap

Status: pre-alpha. This file is the canonical plan. `docs/roadmap.md` is a
pointer to it.

The order is dependency order, not a calendar. Sizes are rough: **S** is a day,
**M** is a few days, **L** is one to two weeks, **XL** is a multi-week project
that needs an owner before it starts.

Checkbox legend:

- `[x]` done, with a recorded result or a landed file that needs no runtime
  check;
- `[~]` implemented in the tree, not validated in a VM;
- `[ ]` open.

## The short version

Kawori has an Artix OpenRC base, a pacman installer, two ISO variants, a signed
development repository, seven desktop profiles plus a no-desktop profile, and
a rice. Testing ISOs are public. There is no signed release.

Recorded evidence includes Caelestia and end-4, COSMIC, every other desktop
profile, XFCE on UEFI/BIOS with ext4/XFS/Btrfs, and LUKS2 root (2026-12-14 to
2026-12-16). Manual layouts, alternate kernels, failure injection, hardware and
many desktop details still need results. Code in the tree is not a result.

The next release is not gated on new features. It is gated on running the
existing tree through the matrix, fixing what breaks, and publishing a signed
image with honest documentation. COSMIC, GNOME, more Hyprland shells and the
Kawori kernel are the tracks after that. They are real goals, but they do not
belong in a 1.0 blocker list.

If you only read one section, read [Immediate queue](#immediate-queue).

## What exists today

| Area | In the tree | Evidence | Main gap |
| --- | --- | --- | --- |
| Base | Artix rolling, pacman, glibc, OpenRC, Arch `extra`/`multilib` | One QEMU/UEFI install reached a working Caelestia session | Production repository, mirroring, upgrade policy |
| ISO | Offline and online variants remastered from the pinned Artix image; the base image is re-verified at build time | The image behind the Caelestia install booted; no full boot matrix | Full boot matrix, signed images, release notes |
| Installer | GPT, UEFI/BIOS, ext4/XFS/Btrfs, swapfile, LUKS2 root, manual layout, profiles; validation and cleanup fixes in the tree | Caelestia; fresh XFCE installs on UEFI/BIOS with ext4, XFS, Btrfs and LUKS2; all profile sessions | Manual layout, real hardware |
| Desktops | XFCE, Plasma 6, Cinnamon, MATE, LXQt, Hyprland, COSMIC, none | Caelestia, end-4, COSMIC, XFCE, Cinnamon, MATE, LXQt, Plasma and none sessions | COSMIC app-level and palette/accent checks |
| Hyprland | greetd/tuigreet, Caelestia, end-4, rice, ydotool, OpenRC bits | Caelestia in QEMU/UEFI | end-4, BIOS, hardware, light/dark, input |
| `rei` / `rias` | Packaged; `rias` 0.1.0 in the repository | `rei` checks passed in the Caelestia smoke run | AUR edge cases, recovery, broader usage |
| Website | Test ISOs, signed repo, wiki, FAQ, install guide | Published | Voice, stale claims, duplication with `docs/` |
| Automation | GitHub Actions lints every tracked file with a shell shebang, plus `*.initd` | Runs on push | No package, ISO, install or desktop tests |
| Kernel | Artix `linux-lts`, `linux`, `linux-zen` | The Caelestia VM installed an Artix kernel; the exact flavour was not recorded | No Kawori kernel |

Testing ISOs are published and unsigned. The README says this; every other page
should say the same thing. Use a disposable VM.

## Project positions

Kawori is opinionated on purpose. The short list:

- **For:** OpenRC, pacman, upstream packages, local-first tools, signed
  artifacts, reproducible builds, user control, boring storage that can be
  repaired.
- **Against:** systemd's expanding scope, telemetry by default, account walls,
  age-verification plumbing in the base system, AI features in the installer or
  desktop, sponsored defaults, and release engineering by vibes.
- **Not against:** users of other distributions. Critique defaults and
  institutions, not people. A distro can make different trade-offs and still
  be worth using.

These are project positions, not laws. If one changes, write it down and
explain why.

## Immediate queue

1. Finish the docs and voice pass, and remove the remaining stale status
   claims.
2. Run the live image and installer smoke matrix, and record the results.
3. Validate UEFI, BIOS, ext4, XFS, Btrfs, LUKS2 and manual layout.
4. Boot every desktop profile once and record the evidence.
5. Produce a production signing key and sign the first supported image.
6. Finish COSMIC application-level and palette/accent validation; keep it
   experimental until it survives two release cycles.
7. Carry out the GNOME-on-OpenRC decision in ADR 0010; do not ship a broken
   profile.
8. Fork `7.3.y` as `linux-kawori` once 7.3 is formally LTS.
9. Add more Hyprland shells after the shell adapter exists.

---

## Milestone 0: Truth, voice, and the documentation reset

**Goal:** one factual story across the code, website, docs and live image.
Several pages still describe a project that does not exist.

### Tasks

- [x] Write `docs/voice.md`: registers, banned phrases, allowed edge, worked
      examples.
- [x] Add a `scripts/check-voice.sh` grep pass for banned phrases.
- [x] State the real status in `README.md`: testing ISOs are public, there is
      no signed release.
- [~] Rewrite `docs/*.md` and `installer/README.md` in the same voice. Several
      pages were refreshed in the current tree; some are still stale.
- [~] Update `docs/architecture.md` and the ADRs where they contradict this
      roadmap (GNOME non-goal, no Kawori kernel, profile count).
- [ ] Rewrite the website from the voice guide: home, install index, download,
      troubleshooting, wiki index, and an FAQ with actual positions.
- [ ] Rewrite the terminal voice: `/etc/motd`, `/etc/issue`, `os-release`,
      `kawori-release`, installer banner, prompts, warnings, error strings and
      GRUB labels.
- [ ] Remove AI tells: stacked three-item slogans, "not X but Y" as the main
      structure, filler "honestly/actually/just", and the same pre-alpha
      disclaimer on every page.
- [ ] Add link and status checks for the website and `docs/`.
- [ ] Add ADRs:
      - 0009: desktop expansion and profile ownership;
      - 0010: GNOME on OpenRC policy and patch maintenance;
      - 0011: Kawori kernel scope and stability policy;
      - 0012: editorial voice and website tone.

### FAQ direction

The FAQ rules and good targets are in `docs/voice.md`. The short version:
answer the question first, give the real reason including the ugly part, and
punch at design decisions and institutions rather than people.

### Acceptance

- Every page says testing ISOs are public and there is no signed release.
- Every user-facing string has been read and edited by a human.
- The FAQ has at least three opinions a maintainer would defend in public.
- `docs/`, `README.md` and the website agree on status, profiles and scope.
- A new reader can tell what works, what does not, and what to try next.

**Size:** M to L. **Needs:** a maintainer with final editorial say.

---

## Milestone 1: Run the whole tree once

**Goal:** every path that exists today is executed, recorded, and either passes
or has a filed bug. This is the 1.0 gate that matters.

`docs/testing.md` is a checklist, not a result table. The recorded results are
under `docs/testing/results/`: Caelestia, fresh XFCE installs on UEFI and
BIOS, Cinnamon, MATE, LXQt and Plasma sessions, the none profile, and a fresh
end-4 install.

### 1.1 Test harness

- [x] CI lints every tracked file with a shell shebang, plus `*.initd`, not
      just `*.sh`.
- [x] Add `make test-lint`: bash syntax, ShellCheck, shfmt, `namcap` on
      PKGBUILDs.
- [ ] Add `make test-packages`: build the overlay, verify signatures, install
      into a throwaway root, check file lists and metadata.
- [ ] Add `make test-live`: boot the newest ISO headless in QEMU, wait for SSH
      or serial, run `scripts/vm/smoke-test.sh`, and fail on `fail > 0`.
- [~] Add `make test-install MATRIX=smoke`: non-interactive installer runs
      using `--yes`, with a per-cell log directory. `make test-fresh` covers
      one cell (XFCE, UEFI, ext4).
- [x] Make the smoke test emit machine-readable output (JSON or TAP) as well
      as the human summary.
- [ ] Add a matrix generator instead of brute-forcing every firmware ×
      filesystem × encryption × layout × kernel × desktop combination. Use a
      risk-based smoke set plus pairwise coverage.
- [x] Record results under `docs/testing/results/YYYYMMDD/`: ISO name,
      SHA-256, QEMU command, installer log, smoke summary, screenshots.
- [ ] Add unit tests for installer library functions with mocked commands
      (`bats-core` or plain shell fixtures).
- [ ] Add CI jobs for package build and repo verification on tags, and a
      self-hosted QEMU job for the smoke matrix.

### 1.2 Live image

- [ ] GRUB shows the Kawori menu and the Hanami background.
- [ ] The live rootfs mounts (`label=KAWORI`).
- [ ] OpenRC reaches `default`.
- [ ] Root login works and the motd points at `kawori-install`.
- [ ] `kawori-install --dry-run` prints a correct plan.
- [ ] NetworkManager, `nmcli` and `nmtui` work.
- [ ] `pacman -Sy` works against Artix mirrors.
- [ ] Arch `extra`/`multilib` are enabled and queryable.
- [ ] `[kawori]` is trusted and queryable.
- [ ] Serial console build (`KAWORI_SERIAL=1`) works.
- [ ] Shutdown and reboot from the live image are clean.
- [ ] Both ISO variants pass the same checks.

### 1.3 Installer

Hardening landed in the tree: a defined success helper, a private askpass
directory, unconditional cleanup, disk path canonicalization, missing-option
and timezone/locale/keymap validation, `read -s` secret prompts, a Wi-Fi PSK
keyfile, fixed disk menu parsing, and no display manager for the `none`
profile. None of it has a recorded VM run yet.

- [~] Invalid options, timezone, locale and keymap are rejected before they
      reach paths or generated config.
- [~] Hyprland and `rias` installs reach the bootloader instead of aborting on
      an undefined success helper.
- [~] The askpass helper, sudoers drop-ins and copied resolver config are
      removed on exit.
- [~] The Wi-Fi password is not passed on the `nmcli` command line.
- [~] The disk menu handles models with spaces.
- [~] `--profile none` installs no display manager.
- [ ] Refuses non-root, no network, mounted target and the running root disk.
- [ ] Erases only after typed confirmation or `--yes`.
- [ ] UEFI install creates `/boot/efi` and a GRUB EFI entry.
- [ ] BIOS install writes the `i386-pc` core.
- [ ] ext4, XFS and Btrfs roots boot.
- [x] LUKS2 root prompts for the passphrase and boots (XFCE/UEFI, 2026-12-16).
- [ ] Manual layout works with an existing ESP and root partition.
- [ ] Manual layout refuses invalid or conflicting partitions.
- [ ] The user is in `wheel` and `sudo` works.
- [ ] Target has `/var/db/kawori/repo`, the key and `[kawori]`.
- [ ] Arch repositories can be enabled or disabled.
- [ ] Offline install works with the network disconnected.
- [ ] `linux-lts`, `linux` and `linux-zen` each boot after install.
- [ ] Failure injection: network drop, full disk, interrupted pacman,
      missing key, bad mirror.
- [ ] Installer log is present at `/var/log/kawori-install.log`.

### 1.4 First boot, every profile

- [ ] LightDM starts XFCE, Cinnamon, MATE and LXQt.
- [ ] SDDM starts Plasma 6 on Wayland and X11.
- [ ] greetd/tuigreet starts Hyprland.
- [ ] The Hanami wallpaper, colours, icons, cursor and fonts apply.
- [ ] `DBUS_SESSION_BUS_ADDRESS` is non-empty and the session bus is
      reachable.
- [ ] PipeWire and WirePlumber start; `wpctl status` and a test sound work.
- [ ] Bluetooth can be enabled and a device can be paired.
- [ ] NetworkManager connects wired and wireless.
- [ ] Shutdown and reboot are clean.
- [ ] A second login after logout works.

### 1.5 Hyprland

- [ ] Caelestia and end-4 each install from a fresh online install.
- [ ] Both work on UEFI and BIOS.
- [ ] A failed shell install leaves the fallback config and
      `kawori-hyprland-setup` can repair it.
- [ ] `kawori-hyprland-setup` is idempotent.
- [ ] `kawori-theme light|dark|auto` switches wallpaper and palette.
- [~] `ydotoold` uses `/run/ydotoold` instead of `/tmp`.
- [~] `i2c-dev` and `uinput` are requested through `/etc/modules-load.d`.
- [~] A generated `hyprland.lua` is backed up instead of deleted.
- [ ] `ydotool` works from the session.
- [ ] GTK apps use Papirus and Bibata Modern Ice.
- [ ] Builds succeed in 4 GiB and 8 GiB VMs; the build job cap is documented.
- [ ] Screen sharing and portals work (`xdg-desktop-portal-hyprland`).

### 1.6 Packages and repository

Build integrity landed in the tree, without a recorded end-to-end run:

- [~] The base ISO checksum is re-verified at build time; a custom
      `KAWORI_BASE_ISO` needs `KAWORI_ALLOW_UNVERIFIED_ISO=1`.
- [~] Downloads go to a `.part` file and are checksum-verified before rename.
- [~] The package repository is built in a staging directory and swapped in
      only after every package, signature and index step succeeds.
- [~] `verify-repo.sh` checks package and index signatures and that
      `kawori.asc` matches the signing key fingerprint.
- [~] The offline bundle verifies every package signature before signing its
      index.
- [~] Build scripts use `pipefail`.
- [~] `SOURCE_DATE_EPOCH` sets the squashfs rootfs timestamps; the ISO is still
      not bit-for-bit reproducible because of xorriso.

Still open:

- [ ] `make packages` produces signed packages and a signed index.
- [ ] `make verify-repo` passes.
- [ ] `make publish` updates the website tree correctly.
- [ ] A fresh install can install and upgrade from the remote repository.
- [ ] Key import works with the documented fingerprint.
- [ ] `rei -i`, `rei -su`, `rei -u`, `rei -f`, `rei -ai` behave as documented.
- [ ] `rei` AUR failures leave the system in a usable state.
- [ ] Package upgrades from the previous test image work.

### 1.7 Hardware

- [ ] One physical UEFI machine and one physical BIOS machine.
- [ ] Wi-Fi, Ethernet, Bluetooth, audio, suspend, resume, shutdown and reboot.
- [ ] Graphics: Intel, AMD and NVIDIA where available; at least one real GPU.
- [ ] Webcam, touchpad, function keys and external display if available.
- [ ] Record `lspci`, `lsusb`, `dmesg`, `rfkill`, battery and thermal data.

### Acceptance

- The smoke matrix is green with no unexplained `fail`.
- Every desktop profile has booted at least once on real or virtual hardware.
- Every kernel and filesystem in the matrix has booted.
- Every result has an artifact and a date.
- The 1.0 release gate is a table, not a promise.

**Size:** XL. **Needs:** a test machine or a CI runner with KVM, and patience.

---

## Milestone 2: First signed, supported release

**Goal:** a release a stranger can verify and install without trusting a
development key.

- [ ] Create an offline, passphrase-protected production signing key with a
      documented custody and revocation plan.
- [ ] Package `kawori-keyring` and `kawori-mirrorlist` instead of hand-copying
      keys.
- [ ] Sign both ISOs and publish `SHA256SUMS` plus a detached signature.
- [ ] Publish release notes, known issues and a support statement.
- [ ] Define channels: `testing`, `stable`, and later `kernel-preview`.
- [ ] Keep a rollback path and retain the previous stable snapshot.
- [ ] Add `kawori-install` recovery/repair: reinstall the bootloader, chroot
      into the target, repair the keyring, reset a user password.
- [ ] Publish a verification guide that works without reading the source.
- [ ] Test the full download → verify → install → update → reboot path.
- [ ] Decide what "supported" means: which profiles, which hardware, how long
      a release gets fixes.

### Acceptance

- A user can verify the image and the repository with the public key.
- The documented path works on a machine that has never seen Kawori.
- No development key, no unsigned ISO, no "trust me" step.
- The release notes are accurate and readable.

**Size:** L. **Needs:** key custody and a release manager.

---

## Milestone 3: Desktop expansion

**Goal:** add COSMIC, a maintained GNOME option, and more Hyprland shells
without turning every profile into an unowned science project.

The rule for every profile: a named owner, an install path, a boot test, a
theme path, a D-Bus/audio/Bluetooth test, and a documented support level.

### 3.1 Hyprland shell adapter

Do this before adding shells. `installer/lib/hyprland.sh` is a pile of
per-shell branches, and it will not scale to four or five shells.

- [ ] Define a shell contract: metadata, packages, install, theme-light,
      theme-dark, wallpaper, validation, repair.
- [ ] Move Caelestia and end-4 into adapters under
      `installer/lib/hypr-shells/`.
- [ ] Pin upstream commits or tags in `upstream/versions.env`.
- [ ] Make `--hypr-shell` list choices dynamically.
- [ ] Add a dry-run mode that shows every upstream command before running it.
- [ ] Keep the fallback config and the retry path for every shell.

### 3.2 COSMIC

COSMIC Epoch is packaged in Arch `extra` and has had non-systemd support since
1.1. Upstream still treats systemd as the happy path. Treat this as
experimental until it survives two Kawori release cycles.

- [x] Add `kawori-desktop-cosmic` metapackage.
- [x] Install `cosmic-session`, `cosmic-greeter`, `xdg-desktop-portal-cosmic`,
      `cosmic-wallpapers` and the COSMIC apps from Arch `extra`.
- [x] Use greetd with `cosmic-greeter`, or LightDM as a fallback. Do not assume
      GDM.
- [x] Provide `openrc-settingsd` for locale/keyboard D-Bus interfaces.
- [x] Add a Kawori session wrapper with `dbus-run-session` and
      `XDG_CURRENT_DESKTOP=COSMIC`.
- [~] Apply the Hanami palette through COSMIC theme bundles and `cosmic-bg`;
      extend `kawori-theme` with a COSMIC branch. The branch applies the mode
      and Hanami wallpaper and checks both; palette/accent generation is open.
- [~] Test login, panel, launcher, settings, files, store, audio, Bluetooth,
      network, suspend, lock, XWayland apps and screen sharing. Login, audio,
      D-Bus and the session are recorded; the app-level checks are open.
- [ ] Document the systemd gaps (inhibit, scopes, lid handling) and what
      Kawori does instead.
- [ ] Promote from experimental to supported only after two clean cycles.

**Risks:** Rust build memory, theming API churn, and upstream bugs that only
reproduce on non-systemd systems.

### 3.3 GNOME on OpenRC

Artix dropped GNOME desktop support in September 2025. GNOME 49 removed the
non-systemd fallback from `gnome-session`; `gnome-shell`, `mutter` and
`gnome-settings-daemon` came with it. Artix decided not to maintain a fork.
`swagtoy/gnome-session-openrc` provides a session leader for GNOME 49 and
50-51 on OpenRC, and OpenRC has an open issue for native support.

Kawori should not promise "stable GNOME" before deciding which path is real:

1. **Pin GNOME 48.** The last known non-systemd path. Frozen, increasingly
   stale, and eventually incompatible with rolling Arch libraries.
2. **Maintain a patch set for 49+.** Rebase on `gnome-session-openrc`, patch
   `gnome-shell`, `mutter` and `gnome-settings-daemon` as needed, and use
   LightDM or greetd instead of GDM. Real fork, real maintenance cost.
3. **Wait for upstream.** Track the OpenRC issue and ship nothing until there
   is a supported path.

Recommended path: a two-week spike on option 2 with GNOME 49 or 50, then
decide. Do not put it in the installer until it logs in, logs out, suspends,
resumes, plays audio, pairs Bluetooth, uses portals and survives a reboot.

- [x] Build `gnome-session-openrc` against the current Artix tree and document
      the patch surface. The AUR name does not exist; Artix `world` ships
      GNOME 51 linked against `libelogind` but omits
      `gnome-session-init-worker`, and the session still fails after a shim.
      Result recorded in ADR 0010.
- [x] Decide between pinning and patching; write ADR 0010. Do not ship until
      one path logs in and survives the checklist.
- [x] Use LightDM or greetd. GDM assumes systemd manages the greeter session.
      LightDM gets as far as launching the session; the failure is inside
      `gnome-session`.
- [ ] Maintain patches in `packages/gnome-openrc/` with a rebase guide.
- [ ] Test Wayland and X11, settings, keyring, portals, extensions and lock
      screen.
- [ ] Ship as an opt-in, clearly experimental profile in a separate repo or
      package set.
- [ ] Contribute fixes upstream where possible.

**Risks:** a multi-thousand-line patch set, GNOME release cadence, and a
support burden that can swallow the project. If nobody owns it, do not ship it.

### 3.4 More Hyprland shells

Add shells that are maintained and have a real install path. Do not add
archived projects just to pad a menu.

- [ ] HyDE: theme switcher, Waybar, large theme gallery.
- [ ] ML4W: guided installer, settings app, beginner-friendly.
- [ ] Evaluate Noctalia and other Quickshell shells.
- [ ] Skip HyprPanel, Ax-Shell and the archived JaKooLit tree unless they are
      revived; document why.
- [ ] Pin each shell and record its systemd assumptions.
- [ ] Add each shell to the adapter, the installer menu and the test matrix.
- [ ] Optional later: a Kawori Hanami shell built in-house.

### 3.5 Other window managers

niri, sway, dwl and friends are out of scope for 1.0. They can return when a
maintainer owns the profile and the QEMU tests. "It packages" is not
ownership.

### Acceptance

- Each new profile boots, themes, uses D-Bus, audio and Bluetooth, and has a
  smoke-test result.
- COSMIC and GNOME are labeled experimental until proven otherwise.
- Adding a shell does not require editing five unrelated branches.
- Every profile has an owner in `CONTRIBUTING.md`.

**Size:** COSMIC M, GNOME XL, shells M each. **Needs:** owners.

---

## Milestone 4: The Kawori kernel

**Goal:** a Kawori-maintained kernel that is measurably better for Kawori's
desktop targets without being less stable than `linux-lts`.

This is not "Zen with a different name". Zen is a good baseline; the Kawori
kernel has to justify every change with a number.

### 4.1 Baseline

- [ ] Wait for the 7.3 LTS designation. As of December 2026, 7.3 is the
      intended LTS, with the formal designation expected after 7.4 ships.
- [ ] Fork `7.3.y` as `linux-kawori` and track the stable branch. Do not
      rebase mid-cycle to 7.4.
- [ ] Start from the Artix/Arch `linux` packaging and config.
- [ ] Keep the kernel config in the repository and review every diff.
- [ ] Provide `linux-kawori` and `linux-kawori-headers`, signed in `[kawori]`.
- [ ] Keep `linux-lts`, `linux` and `linux-zen` installable. Never make the
      Kawori kernel the only choice.

### 4.2 Goals and non-goals

**Goals:** lower idle memory and background CPU, lower scheduling latency,
better power behaviour on laptops, stable suspend/resume, Wi-Fi, Bluetooth,
audio and graphics, and measurable improvements over `linux-lts` and
`linux-zen` on the same hardware.

**Non-goals:** a `-git` kernel as the base, a patch pile with no benchmark or
bug report behind it, dropping older x86-64 CPUs without saying so, replacing
the LTS fallback, and proprietary blobs beyond what `linux-firmware` provides.

### 4.3 Tuning candidates

Start with config only, then add one patch at a time with evidence.

- preemption and tick rate: dynamic preempt with `full` or `voluntary`, and
  1000 Hz vs 250 Hz measured for latency and power;
- scheduler: EEVDF default, optional sched_ext (`scx_lavd`, `scx_bpfland`)
  as a package, not a hard dependency;
- memory and I/O: MGLRU, THP `madvise`, compaction, PSI, `mq-deadline`
  for NVMe, BFQ only where it measurably helps SATA;
- networking and compression: BBR, fq_codel, WireGuard, zstd initramfs,
  kernel and module compression;
- build: GCC vs Clang, ThinLTO, `-O2` vs `-O3`, CFI, retpoline,
  `x86-64-v2` first and a `v3` variant only if the compatibility trade-off
  is explicit;
- debug and drivers: strip debug info into a separate package, keep BTF for
  eBPF, keep the Artix/Arch driver set and add gaming or handheld bits only
  when tested;
- security: keep KASLR, stack protector, SMEP/SMAP and lockdown; do not trade
  security for benchmark noise.

### 4.4 Benchmarks

- [ ] Write `docs/kernel/benchmarks.md` with a reproducible method.
- [ ] Capture a baseline on `linux-lts` and `linux-zen` before changing a
      single option.
- [ ] Boot time to display manager.
- [ ] Idle memory and idle CPU after 10 minutes.
- [ ] `cyclictest` latency under load.
- [ ] `hackbench`, `fio`, `perf` scheduler tests.
- [ ] A small Phoronix subset for CPU, memory, disk and graphics.
- [ ] Frame times in at least two games or GPU workloads.
- [ ] Battery runtime and package temperature on a laptop.
- [ ] 20 suspend/resume cycles.
- [ ] Package size and initramfs size.
- [ ] Compare against `linux-lts` and `linux-zen` on the same machine.

### 4.5 QA and rollout

- [ ] Boot every stable point release in QEMU/UEFI and QEMU/BIOS.
- [ ] Run the installed-system smoke test on every point release.
- [ ] Test on at least one Intel, one AMD and one NVIDIA machine.
- [ ] Keep the previous two kernels installed by default.
- [ ] Add a "Kawori kernel (experimental)" installer choice.
- [ ] Promote to default only after two clean point releases and a hardware
      sign-off.
- [ ] Track CVEs and rebase on the stable branch promptly.
- [ ] Sign the packages and document rollback to `linux-lts`.

### Acceptance

- Every claimed improvement has a benchmark and a methodology.
- No regression in suspend, Wi-Fi, Bluetooth, audio or graphics.
- Users can always fall back to `linux-lts`.
- The kernel is not a 1.0 gate. It ships when it is actually better.

**Size:** XL. **Needs:** a kernel maintainer, a hardware lab, and restraint.

---

## Milestone 5: Installer and storage maturity

**Goal:** the installer handles the setups people actually ask for, and can
repair them when they break.

- [ ] LVM and RAID layouts.
- [ ] Encrypted `/boot`, TPM2 unlock, keyfile unlock and detached headers.
- [ ] Btrfs subvolumes, snapper/timeshift integration and rollback.
- [ ] zram by default on low-memory systems; hibernation with a swapfile.
- [ ] Dual-boot guidance and `os-prober` handling that does not eat Windows.
- [ ] Offline desktop bundle (at least XFCE) so offline is not "none only".
- [ ] Graphical front-end over the existing backend, not a second installer.
- [ ] Rescue mode: chroot, reinstall GRUB, repair the keyring, reset passwords.
- [ ] Locale, keymap and timezone selection with a searchable list.
- [ ] Accessibility: screen reader, high contrast, keyboard-only install.
- [ ] Hardware enablement: GPU drivers, firmware, microcode, printers and
      scanners as opt-in extras.
- [ ] `--dry-run --json` and an unattended answer file for testing.
- [ ] Failure injection in CI, not just in a maintainer's head.

---

## Milestone 6: Release engineering, security and operations

**Goal:** releases are boring, verifiable and repeatable.

- [ ] Reproducible package builds and, where practical, reproducible ISOs.
- [ ] SBOM and a source archive for every release.
- [ ] CI builds packages in a clean chroot and signs only on release.
- [ ] `kawori-keyring` and `kawori-mirrorlist` packages.
- [ ] Key rotation, revocation and expiry documented.
- [ ] Mirror or CDN for `dl.kaworilinux.org` and the package repo.
- [ ] Status page for downloads and repository health.
- [ ] `SECURITY.md`, CVE monitoring and a security response process.
- [ ] Firewall defaults, AUR sandboxing and a hardening guide.
- [ ] Secure Boot signing, shim and MOK enrollment.
- [ ] Update channels, snapshot retention and rollback instructions.
- [ ] No telemetry by default. If opt-in crash reports ever exist, they are
      local-first and documented.

---

## Milestone 7: Community, docs and website, ongoing

- [ ] Expand `CONTRIBUTING.md`: profile owners, test reports, PR checklist,
      ADR process, release manager.
- [ ] Issue templates for bugs, test reports and feature requests.
- [ ] `SECURITY.md` and a simple governance document.
- [ ] One source of truth for commands, profiles and status.
- [ ] Generate the download page and repository page from build artifacts;
      stop hand-editing filenames and checksums.
- [ ] Website: humanized FAQ, a devlog, release notes, roadmap sync,
      accessibility and a link checker.
- [ ] Translate the website, installer and key docs when there is someone to
      maintain the translations.
- [ ] A public test day or nightly test report so "it works" has evidence.

---

## Known defects and inconsistencies

Still open in the current tree:

| Where | Problem | Action |
| --- | --- | --- |
| `.github/workflows/lint.yml` | Lints shell files and voice only; no package, ISO or install tests. | Add package, ISO and matrix jobs. |
| Website repository | Download page has hardcoded filenames, sizes and checksums; the wiki roadmap duplicates this file. | Generate both from release artifacts. |

## Open decisions

- **GNOME:** pin 48, patch 49+, or wait. This is the biggest maintenance bet
  in the roadmap.
- **COSMIC:** use Arch binary packages or build a Kawori package set. Binary
  first is sane; a fork is not.
- **Kernel:** config-only first, or start with a known patch set. Config-only
  is the honest baseline.
- **Kernel CPU baseline:** `x86-64-v2` for compatibility or `v3` for speed.
  Probably both, with `v3` as an opt-in variant.
- **Third Hyprland shell:** HyDE or ML4W first. Pick based on install
  reliability, not screenshots.
- **1.0 scope:** Hyprland is currently a supported profile. Decide whether it
  stays supported or becomes "experimental" for 1.0.
- **Signing key custody:** who holds it, where the backup lives, how it is
  revoked.
- **Voice:** how radical the FAQ should be before it stops being useful.
- **Hardware:** who owns the physical test machines and the GPU coverage.

## Deferred ideas

Not scheduled. Recorded so they are not lost.

- **`kawori-report`:** after an installer or service failure, collect a redacted
  diagnostic bundle under `/var/log/kawori/` and print a short report ID. A QR
  code can carry only the summary and ID (version 40 tops out near 3 KB in
  binary mode), not the full log. Kernel panics need `pstore`/`ramoops` plus a
  next-boot service; do not try to draw a QR from the panic context.

## Definition of done for 1.0

- The smoke matrix passes with evidence.
- Every shipped profile boots, themes and reaches a working session.
- UEFI and BIOS, ext4/XFS/Btrfs, LUKS2 and manual layout are validated.
- The image and repository are signed with a production key.
- A stranger can download, verify, install, update and reboot.
- Recovery works.
- The website, docs and ISO tell the same true story in a human voice.
- `linux-kawori`, COSMIC and GNOME are explicitly not required for 1.0. They
  ship when they are ready, not when the calendar says so.

## References

- `docs/testing.md` for the current test checklist.
- `docs/architecture.md` for the system layout.
- `docs/decisions/` for the ADRs this roadmap extends.
- kernel.org releases page and the 7.3 LTS plan.
- Arch Linux `cosmic` group and `cosmic-session` package metadata.
- Artix's September 2025 GNOME support announcement.
- `swagtoy/gnome-session-openrc` and OpenRC issue #955.
- Hyprland's preconfigured-setups page and the upstream shell repositories.
