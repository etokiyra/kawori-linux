# ADR 0003: Alpine-style installer, simple storage first

- **Status:** accepted
- **Date:** 2026-11-30

## Context

Void's installer is a `dialog`/newt TUI. Alpine's `setup-alpine` family is a
prompt-driven sequence of small scripts with sensible defaults and a separate
`setup-disk`. Kawori's goal is a friendly but minimal CLI installer, closer to
Alpine's model.

Storage features are the main complexity multiplier. A shipped installer that
half-supports LUKS/LVM/RAID is worse than a small reliable one.

## Decision

- Build a prompt-driven installer in the style of `setup-alpine`, split into
  small library modules (`common`, `disk`, `packages`, `system`).
- **Default to a dry-run/plan.** Destructive operations require `--execute` and
  an explicit confirmation.
- v1 storage: GPT, 512 MiB ESP (UEFI) or 1 MiB BIOS boot, ext4 root, swapfile.
- Defer LUKS, LVM, RAID, btrfs subvolumes and multi-disk layouts.

## Consequences

- The first installer is auditable and testable in a throwaway VM.
- Laptop users who need encryption must wait for a later release; this is
  documented.
- A TUI frontend can be added later over the same backend.

## Implementation update (2026-12-08)

The storage scope was extended after the first `--execute` tests:

- ext4, XFS and Btrfs roots are supported;
- full-disk and manual partition layouts are supported;
- LUKS2 root encryption is supported with a separate unencrypted `/boot`;
- the default command is now the interactive install; `--dry-run`/`--plan` keeps
  the original plan-only behavior;
- LVM, RAID, encrypted `/boot`, TPM/keyfile unlock and multi-disk layouts remain
  deferred.
