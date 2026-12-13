# 2026-12-13 smoke result

This is a result for an existing installed disk, not a fresh install from the
ISOs built today. It still exercises the installed-system smoke test end to end.

- Firmware: UEFI/OVMF
- VM: QEMU/KVM, 4 GiB RAM, 4 CPUs
- Session: Hyprland 0.57.2 with end-4
- Test path: QEMU guest agent ran `smoke-test.sh --json` with
  `SUDO_USER=test`; greetd was temporarily set to start the Hyprland session
  directly for the test, then restored to tuigreet.
- Result: **45 pass, 6 warn, 0 fail**

Warnings:

- `pacman -Qk` exited 1 while the captured output showed 0 missing files for
  the listed packages.
- 11 orphaned dependency packages from AUR builds.
- `sshd` and `ydotoold` were stopped. `spice-vdagentd` was stopped because the
  VM had no Spice channel.
- The D-Bus address was found in the Hyprland environment but the check run as
  root over the guest agent could not reach it. The same check passed in the
  earlier Caelestia user-session run.

ISOs rebuilt after the queue changes:

```text
out/kawori-offline-x86_64-20261213.iso
240c1f5010a1b3f6f9cc70f5f7edc95c7713d2eb986722fc29ccd4aedd79dbcf

out/kawori-online-x86_64-20261213.iso
8fbbd78d45987b2785f2cb1454ed5b3b93c96bee64778cbd2f7e713a6715f742
```

The new ISOs have not completed a fresh install matrix yet.
