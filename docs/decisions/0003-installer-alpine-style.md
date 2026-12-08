# 0003 — Keep the Alpine-style CLI installer, port the backend

## Status

Accepted.

## Context

The installer is one of Kawori's differentiators. It is a small, auditable,
prompt-driven shell program. Calamares would give a graphical installer but
would replace the project's own UX and add a large dependency.

## Decision

Keep `kawori-install` and its `lib/` backends. Port only the platform-specific
parts:

- **packages:** a pacstrap-style bootstrap with `pacman --root`,
  `--dbpath`, `--config`, `-Sy --needed`;
- **keys:** copy the live Artix keyring and import the Kawori key;
- **initramfs:** `mkinitcpio -P`, with the `encrypt` hook for LUKS;
- **kernel command line:** `cryptdevice=UUID=...:kawori-root`;
- **bootloader:** GRUB with `GRUB_DEVICE`/`GRUB_DEVICE_UUID` pinned because
  `grub-probe` cannot see the chroot target as `/`;
- **services:** Artix service names (`NetworkManager`, `elogind`,
  `bluetoothd`, ...).

The disk, layout, filesystem, swapfile and confirmation logic is unchanged.

## Consequences

- The installer stays dependency-light and scriptable.
- It still needs the full UEFI/BIOS × filesystem × LUKS test matrix.
- A future graphical front-end can reuse the same backends.
