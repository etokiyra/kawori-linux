#!/usr/bin/env bash
# Create a qcow2 disk for Kawori VM testing.
set -eu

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
# The old UEFI boot entries point at the disk we just removed.
rm -f "$VM_DIR/OVMF_VARS.fd"

echo "==> creating $DISK ($SIZE)"
qemu-img create -f qcow2 "$DISK" "$SIZE"
