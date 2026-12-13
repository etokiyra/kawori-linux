#!/usr/bin/env bash
# Create a qcow2 disk for Kawori VM testing.
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
VM_DIR="$ROOT/build/vm"
DISK="${KAWORI_VM_DISK:-$VM_DIR/kawori.qcow2}"
SIZE="${KAWORI_VM_SIZE:-24G}"
FORCE=0

for arg in "$@"; do
	case "$arg" in
		--force) FORCE=1 ;;
		-h|--help)
			echo "usage: $0 [--force]"
			exit 0
			;;
		*) echo "unknown option: $arg" >&2; exit 2 ;;
	esac
done

command -v qemu-img >/dev/null 2>&1 || { echo "qemu-img is missing (install qemu-desktop)" >&2; exit 1; }
mkdir -p "$VM_DIR"

if [ -e "$DISK" ] && [ "$FORCE" -ne 1 ]; then
	echo "disk already exists: $DISK (use --force to recreate)" >&2
	exit 1
fi

if [ -e "$DISK" ]; then
	echo "==> removing $DISK"
	rm -f "$DISK"
fi

# UEFI variables from an older disk contain boot entries for a disk that no
# longer exists. Remove them so the firmware does not try a stale "Kawori"
# entry and fall through to PXE instead of booting the installer.
if [ -f "$VM_DIR/OVMF_VARS.fd" ]; then
	echo "==> removing stale UEFI variables $VM_DIR/OVMF_VARS.fd"
	rm -f "$VM_DIR/OVMF_VARS.fd"
fi

echo "==> creating $DISK ($SIZE)"
qemu-img create -f qcow2 "$DISK" "$SIZE"
