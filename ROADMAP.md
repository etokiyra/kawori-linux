# Kawori Linux Roadmap

Status: pre-alpha. This file is the canonical plan. `docs/roadmap.md` is a
pointer to it.

The order is dependency order, not a calendar. Sizes are rough: **S** is a day,
**M** is a few days, **L** is one to two weeks, **XL** is a multi-week project
that needs an owner before it starts.

## The short version

Kawori already has a working Artix OpenRC base, a pacman installer, two ISO
variants, a signed development repository, six installer profiles (including
Hyprland with two shells), and a rice. What it does not have is evidence that
most of that works outside one Caelestia VM.

The next release is not gated on new features. It is gated on running the
existing tree through the matrix, fixing what breaks, and publishing a signed
image with honest documentation. COSMIC, GNOME, more Hyprland shells and the
Kawori kernel are the tracks after that. They are real goals, not
thought experiments, but they do not belong in a 1.0 blocker list.

If you only read one section, read [Immediate queue](#immediate-queue).

## What exists today

| Area | Implemented | Verified | Main gap |
| --- | --- | --- | --- |
| Base | Artix rolling, pacman, glibc, OpenRC, Arch `extra`/`multilib` | Live image reaches OpenRC and pacman sync works | Production repository, mirroring, upgrade policy |
| ISO | Offline and online variants remastered from the pinned Artix image | Images build and boot | Full boot matrix, GPG-signed images, release notes |
| Installer | GPT, UEFI/BIOS, ext4/XFS/Btrfs, swapfile, LUKS2 root, manual layout, profiles | One online Caelestia install in QEMU/UEFI | Almost every other cell in the matrix |
| Desktops | XFCE, Plasma 6, Cinnamon, MATE, LXQt, Hyprland, none | Caelestia only | Other profiles and display managers |
| Hyprland | greetd/tuigreet, Caelestia, end-4, Rice, ydotool, OpenRC bits | Caelestia in QEMU/UEFI | end-4, BIOS, hardware, light/dark, input |
| `rei` / `rias` | Packaged; `rei` smoke-tested in the live image | Basic `rei` queries | AUR edge cases, recovery, broader usage |
| Website | Test ISOs, signed repo, wiki, FAQ, install guide | Published | Voice, stale claims, duplication with `docs/` |
| Automation | GitHub Actions runs bash syntax and ShellCheck | Every push | No package, ISO, install or desktop tests |
| Kernel | Artix `linux-lts`, `linux`, `linux-zen` | `linux-zen` recorded in the Caelestia VM | No Kawori kernel |

There is a real contradiction to fix before anything else: the distribution
README says there is no public ISO, the website publishes test ISOs, and the
website README calls them public. Pick the true status and make every page say
the same thing.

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

1. Fix the public-ISO contradiction and every other stale status claim.
2. Write a voice guide; rewrite the website, docs and ISO strings once.
3. Add a repeatable test harness and run the live image + installer smoke
   matrix.
4. Validate UEFI, BIOS, ext4, XFS, Btrfs, LUKS2 and manual layout.
5. Boot every desktop profile once and record the evidence.
6. Produce a production signing key and sign the first supported image.
7. Add the COSMIC profile.
8. Run a GNOME-on-OpenRC research spike, then decide whether to maintain the
   patch set.
9. Fork `7.3.y` as `linux-kawori` once 7.3 is formally LTS.
10. Add more Hyprland shells only after the shell adapter exists.

---

## Milestone 0: Truth, voice, and the documentation reset

**Goal:** one factual story across the code, website, docs and live image.
This is not cosmetic. Several pages currently describe a project that does not
exist, and the writing reads like a language model doing a product launch.

### Tasks

- [ ] Define the real status once, in one place. Suggested wording: "Test
      images are published. There is no signed, supported release." Use it
      everywhere and delete the contradictory variants.
- [x] Write `docs/voice.md`: who Kawori talks to, the three registers
      (website, documentation, terminal), banned phrases, allowed edge, and
      worked examples.
- [ ] Rewrite the website from the voice guide:
  - home page, install index, download page, troubleshooting, wiki index;
  - FAQ, rewritten to be more opinionated, more specific and more unhinged.
- [ ] Rewrite the terminal voice: `/etc/motd`, `/etc/issue`, `os-release`,
      `kawori-release`, installer banner, prompts, warnings and error strings,
      GRUB menu labels.
- [ ] Rewrite `README.md`, `docs/*.md` and `installer/README.md` in the same
      voice. Keep the technical facts.
- [ ] Remove AI tells: "Lean. Fast. Unapologetically yours.", stacked
      three-item slogans, "not X but Y" everywhere, "honestly/actually/just"
      as filler, and the same pre-alpha disclaimer repeated on every page.
- [x] Add `docs/voice.md` to the docs index and a `scripts/check-voice.sh`
      grep pass for banned phrases.
- [ ] Add link and status checks for the website and `docs/`.
- [ ] Update `docs/architecture.md` and the ADRs where they now contradict
      this roadmap (GNOME non-goal, no Kawori kernel, "five profiles").
- [ ] Add ADRs:
  - 0009: desktop expansion and profile ownership;
  - 0010: GNOME on OpenRC policy and patch maintenance;
  - 0011: Kawori kernel scope and stability policy;
  - 0012: editorial voice and website tone.

### FAQ direction

The current FAQ is trying to sound irreverent and lands on "corporate deck with
a wink". The rewrite should have actual positions:

- why OpenRC and why systemd's design is a bad fit for this project;
- why Artix instead of Arch, and why "just use Arch" is not an answer;
- why GNOME was dropped and what it would take to bring it back;
- why Hyprland is supported while other window managers are not;
- why the project refuses telemetry and AI features by default;
- what Kawori will not do, including the boring corporate things;
- answers that admit uncertainty without hedging every sentence.

The tone can be sharp. It cannot be dishonest, abusive or factually sloppy.
Punch at design decisions and institutions, not at individuals.

### Acceptance

- No page claims the ISO is unavailable while another page links it.
- Every user-facing string has been read and edited by a human.
- The FAQ has at least three opinions a maintainer would defend in public.
- `docs/`, `README.md` and the website agree on status, profiles and scope.
- A new reader can tell what works, what does not, and what to try next.

**Size:** M to L. **Needs:** a maintainer with final editorial say.

---

## Milestone 1: Run the whole tree once

**Goal:** every path that exists today is executed, recorded, and either passes
or has a filed bug. This is the 1.0 gate that matters.

The current matrix in `docs/testing.md` is a list of intentions. It needs to
become a result table with dates, logs and pass/warn/fail counts.

### 1.1 Test harness

- [ ] Add `make test-lint`: bash syntax, ShellCheck, shfmt, `namcap` on
      PKGBUILDs.
- [ ] Add `make test-packages`: build the overlay, verify signatures, install
      into a throwaway root, check file lists and metadata.
- [ ] Add `make test-live`: boot the newest ISO headless in QEMU, wait for
      SSH or serial, run `scripts/vm/smoke-test.sh`, and fail on `fail > 0`.
- [ ] Add `make test-install MATRIX=smoke`: non-interactive installer runs
      using `--yes`, with a per-cell log directory.
- [ ] Make the smoke test emit machine-readable output (JSON or TAP) as well
      as the human summary.
- [ ] Add a small matrix generator instead of brute-forcing every
      firmware × filesystem × encryption × layout × kernel × desktop
      combination. Use a risk-based smoke set plus pairwise coverage.
- [ ] Record results under `docs/testing/results/YYYYMMDD/`: ISO name,
      SHA-256, QEMU command, installer log, smoke summary, screenshots.
- [ ] Add unit tests for installer library functions with mocked commands
      (`bats-core` or plain shell fixtures).
- [ ] Add CI:
  - lint on every push;
  - package build and repo verification on tags;
  - a self-hosted QEMU job for the smoke matrix, not GitHub-hosted runners.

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

- [ ] Refuses non-root, no network, mounted target and the running root disk.
- [ ] Erases only after typed confirmation or `--yes`.
- [ ] UEFI install creates `/boot/efi` and a GRUB EFI entry.
- [ ] BIOS install writes the `i386-pc` core.
- [ ] ext4, XFS and Btrfs roots boot.
- [ ] LUKS2 root prompts for the passphrase and boots.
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
- [ ] `ydotoold` runs and `ydotool` works from the session.
- [ ] `i2c-dev` and `uinput` are loaded.
- [ ] GTK apps use Papirus and Bibata Modern Ice.
- [ ] Builds succeed in 4 GiB and 8 GiB VMs; the build job cap is documented.
- [ ] Screen sharing and portals work (`xdg-desktop-portal-hyprland`).

### 1.6 Packages and repository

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
- The 1.0 release gate is now a table, not a promise.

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

Do this before adding shells. The current `installer/lib/hyprland.sh` is a pile
of per-shell branches. That will not scale to four or five shells.

- [ ] Define a shell contract: metadata, packages, install, theme-light,
      theme-dark, wallpaper, validation, repair.
- [ ] Move Caelestia and end-4 into adapters under
      `installer/lib/hypr-shells/`.
- [ ] Pin upstream commits or tags in `upstream/versions.env`.
- [ ] Make `--hypr-shell` list choices dynamically.
- [ ] Add a dry-run mode that shows every upstream command before running it.
- [ ] Keep the fallback config and the retry path for every shell.

### 3.2 COSMIC

COSMIC Epoch is packaged in Arch `extra` (1.12.x at the time of writing) and
has had non-systemd support since 1.1. It is still an upstream that treats
systemd as the happy path. Treat this as experimental until it survives two
Kawori release cycles.

- [ ] Add `kawori-desktop-cosmic` metapackage.
- [ ] Install `cosmic-session`, `cosmic-greeter`, `xdg-desktop-portal-cosmic`,
      `cosmic-wallpapers` and the COSMIC apps from Arch `extra`.
- [ ] Use greetd with `cosmic-greeter`, or LightDM as a fallback. Do not assume
      GDM.
- [ ] Provide `openrc-settingsd` for locale/keyboard D-Bus interfaces.
- [ ] Add a Kawori session wrapper with `dbus-run-session` and
      `XDG_CURRENT_DESKTOP=COSMIC`.
- [ ] Apply the Hanami palette through COSMIC theme bundles and
      `cosmic-bg`; extend `kawori-theme` with a COSMIC branch.
- [ ] Test: login, panel, launcher, settings, files, store, audio, Bluetooth,
      network, suspend, lock, XWayland apps, screen sharing.
- [ ] Document the systemd gaps (inhibit, scopes, lid handling) and what
      Kawori does instead.
- [ ] Promote from experimental to supported only after two clean cycles.

**Risks:** Rust build memory (some COSMIC crates want more than 8 GiB),
theming API churn, and upstream bugs that only reproduce on non-systemd
systems.

### 3.3 GNOME on OpenRC

This is the hard one, and the roadmap should say so plainly.

Artix dropped GNOME desktop support in September 2025. GNOME 49 removed the
non-systemd fallback from `gnome-session`; `gnome-shell`, `mutter` and
`gnome-settings-daemon` came with it. Artix decided not to maintain a fork.
There is a community project, `swagtoy/gnome-session-openrc`, that provides a
session leader for GNOME 49 and 50-51 on OpenRC, and OpenRC has an open issue
for native support.

Kawori should not promise "stable GNOME" before deciding which of these is
real:

1. **Pin GNOME 48.** Last known non-systemd path. Frozen, increasingly stale,
   and eventually incompatible with rolling Arch libraries. Acceptable only as
   a temporary escape hatch.
2. **Maintain a patch set for 49+.** Use or rebase on `gnome-session-openrc`,
   patch `gnome-shell`, `mutter` and `gnome-settings-daemon` as needed, and
   use LightDM or greetd instead of GDM. This is a real fork with real
   maintenance cost.
3. **Wait for upstream.** Track the OpenRC issue and ship nothing until there
   is a supported path. Honest, but not a feature.

Recommended path: run a two-week spike on option 2, with GNOME 49 or 50, and
write down exactly what breaks. Then decide. Do not put it in the installer
until it logs in, logs out, suspends, resumes, plays audio, pairs Bluetooth,
uses portals and survives a reboot.

- [ ] Research spike: build `gnome-session-openrc` against the current Artix
      tree and document the patch surface.
- [ ] Decide between pinning and patching; write ADR 0010.
- [ ] Use LightDM or greetd. GDM assumes systemd manages the greeter session.
- [ ] Maintain patches in `packages/gnome-openrc/` with a clear rebase guide.
- [ ] Test Wayland and X11, settings, keyring, portals, extensions, lock screen.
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
- [ ] Optional later: a Kawori Hanami shell built in-house, only after the
      adapter and the rice are stable.

### 3.5 Other window managers

niri, sway, dwl and friends are still out of scope for 1.0. They can return
when a maintainer owns the profile and the QEMU tests. "It packages" is not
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

This is not "Zen but with a different name". Zen is a good baseline; the
Kawori kernel has to justify every change with a number.

### 4.1 Baseline

- [ ] Wait for the 7.3 LTS designation. As of December 2026, 7.3 is the
      intended LTS, with the formal designation expected after 7.4 ships
      (around 20 December 2026, possibly later if an rc8 is needed).
- [ ] Fork `7.3.y` as `linux-kawori` and track the stable branch. Do not rebase
      mid-cycle to 7.4.
- [ ] Start from the Artix/Arch `linux` packaging and config, not from a random
      tarball.
- [ ] Keep the kernel config in the repository and review every diff.
- [ ] Provide `linux-kawori` and `linux-kawori-headers`, signed in `[kawori]`.
- [ ] Keep `linux-lts`, `linux` and `linux-zen` installable. Never make the
      Kawori kernel the only choice.

### 4.2 Goals and non-goals

**Goals**

- lower idle memory and lower background CPU;
- lower scheduling latency and better interactive responsiveness;
- better power behaviour on laptops;
- stable suspend/resume, Wi-Fi, Bluetooth, audio and graphics;
- measurable improvements over `linux-lts` and `linux-zen` on the same
  hardware.

**Non-goals**

- a `-git` kernel as the base;
- a patch pile with no benchmark or bug report behind it;
- dropping compatibility with older x86-64 CPUs without saying so;
- replacing the LTS fallback;
- proprietary blobs beyond what `linux-firmware` already provides.

### 4.3 Tuning candidates

Start with config only, then add one patch at a time with evidence.

- preemption model: dynamic preempt with `full` or `voluntary` default;
- tick rate: 1000 Hz vs 250 Hz, measure latency and power;
- scheduler: EEVDF default, optional sched_ext (`scx_lavd`, `scx_bpfland`)
  as a package, not a hard dependency;
- memory: MGLRU, THP `madvise`, compaction, PSI;
- I/O: `mq-deadline` for NVMe, BFQ only where it measurably helps SATA;
- networking: BBR, fq_codel, WireGuard, NFC/Bluetooth as needed;
- compression: zstd initramfs, kernel image compression, module compression;
- build: GCC vs Clang, ThinLTO, `-O2` vs `-O3`, CFI, retpoline, `x86-64-v2`
  first and a `v3` variant only if the compatibility trade-off is explicit;
- debug: strip debug info into a separate package, keep BTF for eBPF;
- drivers: keep the Artix/Arch set, add gaming and handheld bits only when
  tested;
- security: keep KASLR, stack protector, SMEP/SMAP, lockdown; do not trade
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

Fixed in the roadmap pass: the confusing README ISO status, the stale
`docs/roadmap.md`, the GNOME/kernel non-goals in `docs/architecture.md`, the
missing `hyprland` entry in the installer README and the duplicate section
numbering in `docs/build.md`.

Still open:

| Where | Problem | Action |
| --- | --- | --- |
| PKGBUILDs | Several say `license=('Public Domain')`; the README says GPL-2.0. | Audit and state the real license per package. |
| `installer/kawori-install` | Hyprland validation is duplicated. | Keep one block. |
| `.github/workflows/lint.yml` | Only ShellCheck; no tests. | Add package, ISO and matrix jobs. |
| `scripts/vm/smoke-test.sh` | Human output only, manual invocation. | Add machine-readable output and a `make test` entry. |
| `kawori-desktop-common` | Pulls Xorg for every desktop, including Wayland-only ones. | Split common X11 and Wayland dependency sets. |
| `site/README.md` | Says five desktop profiles and omits Hyprland. | Fix during the site rewrite. |
| `site/download/index.html` | Hardcoded filenames, sizes and checksums. | Generate from the release artifacts. |
| `site/wiki/roadmap.html` | Duplicates the old roadmap and will drift. | Generate or link to this file. |
| `packages/kawori-branding/files/motd` | "Lean. Fast. Unapologetically yours." | Rewrite with the voice guide. |
| `installer` network check | Online install depends on `kaworilinux.org:443`. | Add a mirror/fallback and a clear error. |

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
- **Voice:** how radical the FAQ should be before it stops being useful. Sharp
  is good. Alienating is not.
- **Hardware:** who owns the physical test machines and the GPU coverage.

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
