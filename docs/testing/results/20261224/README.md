# 2026-12-24 audit and VM test checkpoint

**State: the 2026-12-24 serial test ISO validates destructive-input rejection,
manual UEFI installation/first login, a second boot, and disconnected offline
LUKS2 installation with clean shutdown. The remaining 2026-12-24 matrix was
interrupted at the user's request and must be resumed. This is not a release.**
Testing images are public and unsigned; no signed release exists.

## Artifacts

- Final test image: `out/kawori-test-offline-x86_64-20261224.iso`
  (generated, ignored by Git)
- Final SHA-256:
  `017f0795ebd263bda108f6a190c15c5ae96f619bb3fbfb1bd0273ee1a19c8ef8`
- Installer: `kawori-installer 0.1.0-49`; all 20 overlay packages were rebuilt
  and signed, and `make verify-repo` passed (packages, both databases,
  database entries and public key; key ID
  `EFFF6BFC0257FE8FC2670FC623D9277E6787F606`).
- Offline bundle: 363 packages, 898 MiB, firmware included; refreshed with
  `make offline-repo`.
- Per-case logs and smoke JSON copies:
  `build/test/matrix-20261224-final/` (generated, ignored by Git).
  `build/test/run-case.sh` is the generated convenience runner that writes
  those per-case files.
- Passing negative-suite logs:
  `build/test/negative-vm-20261224-final/`.
- Interrupted BIOS attempt logs:
  `build/test/matrix-20261224-final/interrupted-bios-20261224/`.
- Earlier 2026-12-24 builds (`21bee4c2…` with installer 47, `026e06a1…` and
  `981790e2…` with installer 48) are superseded by the `017f0795…` image.
- No QEMU, ISO-build, package-build or signing process is active, and no
  host disk or bootloader was written.

## Commits in this continuation

All commits are local on `main`; nothing was pushed.

- `e0b11d8` — checkpoint manual-install evidence and resume state (was already
  the checkpoint commit from the previous session; pushed by the user).
- `ea6f017` — wait for the autologin session bus before smoke.
- `21881e0` — support `--kernel` in `e2e-install.py` and retry QGA connects.
- `febbe72` — expose `KAWORI_TEST_KERNEL` through `make test-fresh`.
- `844472f` — avoid restarting greetd when autologin config already exists.
- `6382318` — support serial test output for the online ISO target.
- `2ce7682` — wait for the explicit `KAWORI-INSTALL-OK/FAIL` token only.
- `5bbdfb9` — retry silent OVMF early-boot stalls with a fresh QEMU process.
- `cf6a800` — stop chroot-launched GPG agents before unmounting
  (`kawori-installer 0.1.0-48`).
- `432c37b` — drain the serial console through install and smoke phases.
- `b68ecdc` — seed offline target pacman sync databases from the ISO snapshot
  (`kawori-installer 0.1.0-49`).
- `2030134` — skip serial-progress waiting for BIOS smoke boots.

## Verified on the final `0.1.0-49` image

### Destructive-input negative suite: PASS

`python3 scripts/vm/preflight-negative.py out/kawori-test-offline-x86_64-20261224.iso`

All six expected rejection cases and sentinel/mount preservation checks
passed: non-FAT ESP, aliased partitions, missing Kawori key, oversized swap,
`KAWORI_TARGET=/`, and pre-mounted target. Logs:
`build/test/negative-vm-20261224-final/`.

### Manual UEFI XFCE, ext4, online mode, autologin: PASS

Command:

```sh
./scripts/vm/e2e-install.py \
  --iso out/kawori-test-offline-x86_64-20261224.iso \
  --layout manual --autologin \
  --disk build/test/matrix-disks/manual-xfce.qcow2
```

- Installer reached `KAWORI-INSTALL-OK` with existing ESP preserved.
- Smoke: **46 pass, 1 warn, 0 fail**; the only warning was the expected
  stopped `spice-vdagent` with no Spice channel.
- `smoke: guest powered off cleanly`.
- A second smoke-only boot of the same disk (`--smoke-only --autologin`)
  also reported **46 pass, 1 warn, 0 fail** and clean poweroff, confirming
  idempotent LightDM autologin and the shutdown path.

### Disconnected offline LUKS2, `none` profile: PASS

Command:

```sh
./scripts/vm/e2e-install.py \
  --iso out/kawori-test-offline-x86_64-20261224.iso \
  --offline --luks \
  --disk build/test/matrix-disks/offline-luks.qcow2
```

- Guest NIC was `-nic none` during installation; packages came from the
  refreshed ISO offline snapshot.
- LUKS2 root (`vda3`, mapper `kawori-root`), separate ext4 `/boot` (`vda2`),
  ESP (`vda1`), GRUB serial passphrase patch and passphrase entry worked.
- Smoke: **38 pass, 5 warn, 0 fail**; warnings were the expected no-session /
  no-D-Bus / no-audio checks for `none`, and stopped `spice-vdagent`.
- `smoke: guest powered off cleanly`.
- This run exposed and verified two product fixes: chroot-launched
  `gpg-agent` cleanup before unmount, and seeding target pacman sync databases
  so `pacman -Sl kawori` works before the first online sync.

### BIOS XFCE install: install PASS, smoke PASS on the installed disk; unified rerun pending

- Fresh BIOS XFCE install from the final ISO reached `KAWORI-INSTALL-OK` and
  powered off cleanly (`build/test/matrix-20261224-final/bios-xfce-e2e-install-serial.log`).
- The first smoke boot exposed a harness-only issue: installed BIOS guests use
  the graphical console and emit nothing on serial, so the OVMF stall detector
  retried three times. Commit `2030134` exempted BIOS file-serial smoke boots.
- A smoke-only boot of that installed disk then passed **45 pass, 2 warn,
  0 fail** (`bios-xfce-smoke2.log`, `bios-xfce-smoke2-fresh-smoke.json`); the
  warnings were `booted via BIOS/legacy` and the expected Spice warning.
- A fresh unified BIOS run was started and then stopped at the user's request;
  its partial logs are in `interrupted-bios-20261224/`. Rerun it on resume for
  a single clean command-to-smoke record.

## Bugs found and fixed while testing

- **Chroot GPG agent held `/mnt/dev`**: `archlinux-keyring`'s chrooted
  post-install `pacman-key` starts a `gpg-agent` with root `/mnt` and
  homedir `/etc/pacman.d/gnupg`; its socket directory is under the target's
  `/run`, so host-side `gpgconf --kill` could not reach it. `target_agent_cleanup`
  now also runs `gpgconf --kill` inside the target chroot before unmounting.
- **Offline target lacked sync databases**: after finalizing offline mode to
  remote-first `pacman.conf`, the target had only the removed `kawori-offline`
  database. `finalize_target_repos` now removes that database, copies the ISO
  snapshot's sync databases, and copies the target's signed Kawori repo
  database/signature into `var/lib/pacman/sync`.
- **OVMF intermittent silent pre-boot hang**: a probe reproduced 1/6 fresh
  boots stuck at the 73-byte terminal-init output before `BdsDxe`; a new QEMU
  process clears it. The harness detects no serial progress within 30 seconds
  and retries up to three times. BIOS smoke boots are exempt because their
  installed systems do not use a serial console.
- **Earlier harness results**: `grub-install`'s "Installation finished" phrase
  was mistaken for installer success; now only explicit tokens count.
  Installed-system serial is drained in the background so LUKS shutdown output
  is recorded and cannot block the guest chardev. Display-manager/autologin
  drop-ins and greetd `initial_session` are idempotent across second boots.

## Resume next time

Start availability checks and the signed repo check:

```sh
cd /home/kiyra/Projects/kawori-linux
git status --short --branch
make test-lint
make verify-repo
```

If `build/test/run-case.sh` is still present (it is generated and ignored),
use it to preserve each case's logs in `build/test/matrix-20261224-final/`.
Otherwise call `./scripts/vm/e2e-install.py` with the same arguments and copy
`build/test/` logs after each run. The final test image is:

```sh
ISO=out/kawori-test-offline-x86_64-20261224.iso
sha256sum -c out/kawori-test-offline-x86_64-20261224.iso.sha256
```

Run the remaining checks sequentially (one Kawori-e2e VM at a time):

```sh
# Fresh unified BIOS run:
./build/test/run-case.sh bios-xfce --bios --autologin

# Filesystems:
./build/test/run-case.sh xfs-xfce --fs xfs --autologin
./build/test/run-case.sh btrfs-xfce --fs btrfs --autologin

# Alternate kernels:
./build/test/run-case.sh linux-xfce --kernel linux --autologin
./build/test/run-case.sh linux-zen-xfce --kernel linux-zen --autologin

# Remaining desktop profiles:
./build/test/run-case.sh plasma --profile plasma --autologin
./build/test/run-case.sh cinnamon --profile cinnamon --autologin
./build/test/run-case.sh mate --profile mate --autologin
./build/test/run-case.sh lxqt --profile lxqt --autologin
./build/test/run-case.sh caelestia --profile hyprland --hypr-shell caelestia --autologin
./build/test/run-case.sh end4 --profile hyprland --hypr-shell end4 --autologin
./build/test/run-case.sh cosmic --profile cosmic --autologin
```

Then build and test the online test ISO variant (same source/bundle, serial
marker present; output goes to `out/kawori-test-online-x86_64-YYYYMMDD.iso`):

```sh
touch build/iso-serial
sudo -n /usr/local/libexec/kawori-build-iso online
```

After the test matrix is green, build release-named ISOs with the serial marker
removed (this prepares artifacts for review; do not publish without an
explicit request):

```sh
rm -f build/iso-serial
make packages && make verify-repo
sudo -n /usr/local/libexec/kawori-build-iso offline
sudo -n /usr/local/libexec/kawori-build-iso online
sha256sum -c out/kawori-offline-x86_64-YYYYMMDD.iso.sha256
sha256sum -c out/kawori-online-x86_64-YYYYMMDD.iso.sha256
```

Still open beyond the remaining 2026-12-24 runs: real Wi-Fi, Bluetooth,
audio hardware, suspend/resume, physical firmware/GPU hardware, and a second
login after logout on every profile. `make iso` repacking can exceed ten
minutes; plain passwordless `sudo make iso-offline` is not allowed by the host
policy—use the helper above and do not impose a 600-second timeout.
