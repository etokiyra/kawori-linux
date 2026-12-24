# 2026-12-23 audit checkpoint

> Historical checkpoint. Current state and resume commands are in the
> [2026-12-24 checkpoint](../20261224/README.md).

**State: manual UEFI XFCE installation and first login passed smoke
(`pass=46 warn=1 fail=0`) on installer `0.1.0-47`; clean-shutdown rerun,
negative retest on the rebuilt image, and offline/LUKS verification are still
pending. This is not a release.** The paused checkpoint and its
manual-validation defect were resolved, and successful installation exposed
one real service-name bug that is now fixed.

## Source and artifacts

- Initial safety checkpoint: `9613648` (`chore: checkpoint pre-audit working
  state`), including the pre-existing VM harness changes.
- Source fixes after that checkpoint include `d4a0e97` (manual validation
  success return), `5cf85b0` (root-cause notes), `dfefb59` (negative-suite
  evidence), `d62207f` (explicit vfat mount for the manual ESP), `fb1cdcc`
  (correct `spice-vdagent` service name plus target GPG-agent cleanup),
  `2b2ba6b` (guest-shutdown disconnect handling), and `90fcf68` (idempotent
  display-manager autologin restart).
- Installer package at the passing negative run: `kawori-installer 0.1.0-46`.
  The service-name fix is in `0.1.0-47`.
- Built and signed all 20 overlay packages; `make verify-repo` passed for
  every package, both repository indexes, database entries, and the public key.
- Test ISO: `out/kawori-test-offline-x86_64-20261223.iso` (generated, not
  committed).
- Current `0.1.0-47` image SHA-256:
  `4860bfb242180cb136e94085ab779401d24d1164fe5ee7881a8d17e69ec27768`.
  The earlier `0.1.0-46` image used by the negative pass had SHA-256
  `ae833bff99e4a290925d2ae5f0fc725bdd32120dfedfac8590982f8971d8c44a`.
- Negative-run logs are preserved in `build/test/negative-vm/` (generated and
  ignored). They are from the `0.1.0-46` image; the negative suite has not yet
  been rerun on `0.1.0-47`.
- Latest full manual-install serial log:
  `build/test/e2e-install-serial.log`. `build/test/fresh-smoke.json` currently
  reflects the failed smoke-only retest below, not the earlier passing full
  run.
- Disposable manual disk remains at `/tmp/opencode/kawori-manual.qcow2`
  (4.3 GiB) and can be reused for a smoke-only retest.
- No QEMU or ISO-build process is active at this checkpoint. No host disk or
  bootloader was written.

## Static and build checks completed

- `make test-lint`: voice plus 38 shell files passed. Python AST checked for
  `scripts/vm/e2e-install.py`; `git diff --check` clean. ShellCheck, shfmt
  and namcap were unavailable locally and reported as skipped, not passed.
- Earlier checks: Python AST and `bash -n` on PKGBUILDs, Markdown relative
  links, all 217 external dependency names resolved, and `make check`
  (KVM, QEMU, OVMF).
- Signed 20-package repository built and verified with `make verify-repo`.
- ISO build completed with the dedicated passwordless helper
  `sudo -n /usr/local/libexec/kawori-build-iso offline`; repacking exceeded
  600 seconds and must not be given a short external timeout.

## Negative VM result: PASS on `0.1.0-46`

The `0.1.0-46` ISO booted to the live root shell. `scripts/vm/preflight-negative.sh`
created an ext4 root containing `keep-me`, then attempted six installs that
must fail before formatting. All six produced their expected rejection messages
and preserved every sentinel/mount:

- non-FAT manual ESP;
- root and ESP aliased to the same partition;
- missing Kawori signing key;
- oversized swap request;
- `KAWORI_TARGET=/`, with the live root left mounted;
- pre-mounted `/mnt`, with that pre-existing mount left mounted.

The final output was `KAWORI-NEGATIVE-PASS`; the passing serial and QEMU logs
are in `build/test/negative-vm/`. The earlier image failed four of these
silently because `validate_partition` ended with `is_root_disk ... && die ...`:
a safe disk returned 1, so `set -e` aborted before the intended validation.
Commit `d4a0e97` adds an explicit success return.

## Manual XFCE install on `0.1.0-47`

Command:

```sh
./scripts/vm/e2e-install.py \
  --iso out/kawori-test-offline-x86_64-20261223.iso \
  --layout manual --autologin \
  --disk /tmp/opencode/kawori-manual.qcow2
```

The first attempt with `0.1.0-47` reached service configuration and failed
with `required service spice-vdagentd is not installed`; the package installs
`/etc/init.d/spice-vdagent`. Commit `fb1cdcc` corrects the installer and smoke
test, adds target GPG-agent cleanup before unmounting, and rebuilt the image
above. The strict mandatory-service check exposed a real bug that the previous
warning-only path hid.

The subsequent full run succeeded through installation and first login:

- manual partitions, base packages, `linux-lts`, XFCE profile and VM guest
  packages installed;
- the existing manual ESP marker was preserved;
- LightDM started and the XFCE session bus was reachable; audio checks passed;
- the Kawori repo is configured remote-first;
- the installer log is present, private, and includes the bootloader stage;
- smoke result: `pass=46 warn=1 fail=0`; the one warning was
  `spice-vdagent stopped (VM guest channel missing?)`, expected in this VM.

After the passing smoke summary, the harness reported
`smoke: guest did not power off cleanly: [Errno 104] Connection reset by peer`.
The guest agent disconnected while the guest powered off. Commit `2b2ba6b`
changes shutdown to fire-and-forget `guest-exec` and to judge success by
QEMU's actual exit status; that modified shutdown path has not yet been rerun.

A `--smoke-only --autologin` retest was then attempted against the same disk.
It failed with `pass=41 warn=1 fail=4` (`lightdm installed but not running`,
missing graphical session bus, `wpctl`/`pactl` failures). The cause is in the
test harness: `enable_autologin` unconditionally ran `rc-service lightdm
restart` even though the persisted autologin config had already started a
session, killing the session under test. Commit `90fcf68` makes drop-in
writes/restarts idempotent and is statically checked, but it has not yet been
verified in a VM. This failed retest is why `fresh-smoke.json` and the smoke
logs currently show failures.

## Tests not yet run or still needed

- Rerun full manual UEFI XFCE install or `--smoke-only --autologin` with the
  idempotent harness fix; verify clean guest shutdown and that a second
  boot/retest does not restart a live session.
- Rerun the destructive-input negative suite on the rebuilt `0.1.0-47` ISO.
- Refresh `build/offline` with `make offline-repo`, then run disconnected
  offline LUKS2/no-desktop install, reboot and smoke:
  `./scripts/vm/e2e-install.py --iso out/kawori-test-offline-x86_64-20261223.iso --offline --luks --disk /tmp/opencode/kawori-offline-luks.qcow2`.
- Alternate kernels, BIOS combinations, other desktops, real Wi-Fi,
  Bluetooth/audio hardware, physical firmware, suspend/resume and second-login
  testing.

## Resume here

```sh
cd /home/kiyra/Projects/kawori-linux
make test-lint
make verify-repo

# Verify the idempotent smoke-only path and clean shutdown using the existing disk.
./scripts/vm/e2e-install.py \
  --iso out/kawori-test-offline-x86_64-20261223.iso \
  --layout manual --autologin --smoke-only \
  --disk /tmp/opencode/kawori-manual.qcow2

# Rerun the passing destructive-input rejection suite on the rebuilt image.
python3 scripts/vm/preflight-negative.py \
  out/kawori-test-offline-x86_64-20261223.iso
# Log: /tmp/opencode/kawori-negative-vm/serial.log

# Refresh the offline package snapshot before the disconnected LUKS test.
make offline-repo
./scripts/vm/e2e-install.py \
  --iso out/kawori-test-offline-x86_64-20261223.iso \
  --offline --luks \
  --disk /tmp/opencode/kawori-offline-luks.qcow2
```

If installer payload changes, rebuild the package and ISO before testing:

```sh
make packages && make verify-repo
touch build/iso-serial
sudo -n /usr/local/libexec/kawori-build-iso offline
```

The dedicated helper works without a password; plain `sudo -n make iso-offline`
does not. Repacking can exceed ten minutes, so do not impose an earlier
600-second external timeout. This is a pre-alpha test image: it is public and
unsigned, and no signed release exists.
