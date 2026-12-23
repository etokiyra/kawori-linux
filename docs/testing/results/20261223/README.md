# 2026-12-23 audit checkpoint

**State: paused mid-verification. This is not a completed test report and not a
release.** The working tree is being checkpointed so the audit can resume
without losing either the fixes or the unresolved VM failure.

## Source and artifacts

- Initial safety checkpoint: `9613648` (`chore: checkpoint pre-audit working
  state`), including the pre-existing VM harness changes.
- Source fixes after that checkpoint: 23 commits through `7497f0d`, plus this
  resume checkpoint.
- Installer package at the first negative run: `kawori-installer 0.1.0-45`.
  The shared manual-validation defect identified below is fixed in commit
  `d4a0e97`, producing `kawori-installer 0.1.0-46`; runtime retest is pending.
- Built and signed all 20 overlay packages; `make verify-repo` passed for every
  package, both repository indexes, database entries, and the public key.
- Test ISO: `out/kawori-test-offline-x86_64-20261223.iso` (generated, not
  committed).
- ISO SHA-256:
  `4274b7092f5c11d860c855c4773e9884a042848e80c399d5b129cfa476fc5849`.
- Negative-run logs are preserved in `build/test/negative-vm/` (generated and
  ignored). The harness that produced them is tracked as
  `scripts/vm/preflight-negative.py` and `scripts/vm/preflight-negative.sh`.
- No QEMU or ISO-build process is active at this checkpoint. No host disk or
  bootloader was written.

## Static and build checks completed

- `make test-lint`: voice plus 37 shell files passed. ShellCheck, shfmt and
  namcap were unavailable locally and were reported as skipped, not passed.
- Python AST checks and `bash -n` on every PKGBUILD passed.
- Markdown relative-link check passed.
- All 217 unique external dependency names resolved in the configured repos.
- `make check` passed, including KVM, QEMU and OVMF.
- The first ISO attempt reached rootfs repacking and was terminated by the
  external 600-second command timeout. The second attempt completed the ISO
  and checksum above. Live provisioning, including the new mandatory key,
  branding, account, service and serial-getty steps, succeeded.
- A diagnostic VM using the older 2026-12-14 serial image returned 0 after
  live boot, scratch GPT partitioning, FAT formatting/mounting and power-off.
  This validated the harness only; it did not validate the new fixes.

## Negative VM result: FAIL, investigation required

The new ISO booted to the live root shell. `scripts/vm/preflight-negative.sh`
created an ext4 root containing `keep-me`, then attempted six installs that
must fail before formatting. Every case rejected and every sentinel check was
preserved. The missing-key and oversized-swap cases also produced their exact
expected errors. These four cases were rejected and preserved the sentinel but
did **not** produce the expected error text, so the overall result is
`KAWORI-NEGATIVE-FAIL`:

| Case | Runtime evidence | Still open |
| --- | --- | --- |
| Non-FAT manual ESP | Rejected; root marker preserved | Expected `not FAT` message missing |
| Same partition through by-label alias | Rejected; root marker preserved | Expected duplicate-partition message missing |
| `KAWORI_TARGET=/` | Rejected; root marker and live root preserved | Expected running-root refusal message missing |
| Pre-mounted `/mnt` | Rejected; root marker and tmpfs mount preserved | Expected mounted-target message missing |

**Root cause found after this checkpoint:** all four message mismatches were
one early-exit defect, not four independent failures or a `tee` flush problem.
`validate_partition` ended with `is_root_disk ... && die ...`; a safe disk made
that function return 1, so `set -e` aborted before the intended validation and
before `print_plan`. Full-disk missing-key and oversized-swap checks did not use
that helper and therefore reached their expected errors. Commit `d4a0e97` adds
an explicit success return. A mocked safe-path status check passed, but the
negative suite and a successful manual install still must verify the fix in a
VM. Do not treat the initial `KAWORI-NEGATIVE-FAIL` as a retest of that commit.

## Tests not yet run on the new ISO

- Successful UEFI manual-layout XFCE install, reboot, first graphical login,
  remote-first repo assertion, complete private installer log and clean guest
  shutdown.
- Disconnected offline LUKS2/no-desktop install and installed-system smoke.
- Any successful desktop install from this ISO, alternate kernels, real Wi-Fi,
  Bluetooth/audio hardware, physical firmware, suspend/resume or second-login
  testing.

## Resume here

```sh
cd /home/kiyra/Projects/kawori-linux
make test-lint
make verify-repo

# Reproduce the unresolved negative result and inspect its serial log.
python3 scripts/vm/preflight-negative.py \
  out/kawori-test-offline-x86_64-20261223.iso
# Log: /tmp/opencode/kawori-negative-vm/serial.log

# After the negative harness passes: successful manual install + first login.
./scripts/vm/e2e-install.py \
  --iso out/kawori-test-offline-x86_64-20261223.iso \
  --layout manual --autologin \
  --disk /tmp/opencode/kawori-manual.qcow2

# Then: disconnected offline install, LUKS2, no desktop, reboot and smoke.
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
does not. Repacking can exceed ten minutes, so do not impose the earlier
600-second external timeout.
