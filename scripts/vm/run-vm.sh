#!/usr/bin/env bash
# Boot a Kawori ISO or the installed qcow2 disk in QEMU/KVM.
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
VM_DIR="$ROOT/build/vm"
BIOS=0
SERIAL=0
DISK_ONLY=0
ISO=""
DISK="${KAWORI_VM_DISK:-$VM_DIR/kawori.qcow2}"
MEMORY="${KAWORI_VM_MEMORY:-4096}"
CPUS="${KAWORI_VM_CPUS:-4}"
SHARE_DIR="${KAWORI_VM_SHARE:-$VM_DIR/share}"
SSH_PORT="${KAWORI_VM_SSH_PORT:-2222}"

usage() {
	cat <<'EOF'
usage: run-vm.sh [options]

  --bios           use SeaBIOS instead of UEFI/OVMF
  --serial         attach serial console to stdio (ISO built with
                   KAWORI_SERIAL=1)
  --disk-only      boot the installed qcow2 instead of the ISO
  --iso [offline|online|PATH]
                   ISO to boot. No value: newest offline ISO.
                   Default: newest offline ISO, falling back to any ISO.
  --disk PATH      qcow2 disk (default: build/vm/kawori.qcow2)
  --share DIR      host directory shared with the guest over 9p
  --ssh-port PORT  host port forwarded to guest sshd (default: 2222)
  --memory MiB     default: 4096
  --cpus N         default: 4
EOF
}

die() { printf 'error: %s\n' "$*" >&2; exit 2; }

# Value-taking options must not silently consume the next flag or run off the
# end of the argument list.
need_arg() {
	[ "$#" -ge 2 ] && [ -n "$2" ] && [ "${2#-}" = "$2" ] || {
		printf 'error: %s needs a value\n' "$1" >&2
		usage >&2
		exit 2
	}
}

while [ "$#" -gt 0 ]; do
	case "$1" in
		--bios) BIOS=1; shift ;;
		--serial) SERIAL=1; shift ;;
		--disk-only) DISK_ONLY=1; shift ;;
		--iso)
			if [ "$#" -ge 2 ] && [ "${2#-}" = "$2" ]; then
				ISO="$2"
				shift 2
			else
				ISO=offline
				shift
			fi
			;;
		--iso=*) ISO="${1#--iso=}"; shift ;;
		--disk) need_arg "$@"; DISK="$2"; shift 2 ;;
		--share) need_arg "$@"; SHARE_DIR="$2"; shift 2 ;;
		--ssh-port) need_arg "$@"; SSH_PORT="$2"; shift 2 ;;
		--memory) need_arg "$@"; MEMORY="$2"; shift 2 ;;
		--cpus) need_arg "$@"; CPUS="$2"; shift 2 ;;
		-h|--help) usage; exit 0 ;;
		*) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
	esac
done

case "$SSH_PORT" in
	''|*[!0-9]*) die "invalid ssh port: $SSH_PORT" ;;
esac
[ "$SSH_PORT" -ge 1 ] && [ "$SSH_PORT" -le 65535 ] ||
	die "ssh port out of range: $SSH_PORT"
case "$MEMORY" in
	''|*[!0-9]*) die "invalid memory size: $MEMORY" ;;
esac
[ "$MEMORY" -ge 128 ] || die "memory must be at least 128 MiB: $MEMORY"
case "$CPUS" in
	''|*[!0-9]*) die "invalid cpu count: $CPUS" ;;
esac
[ "$CPUS" -ge 1 ] || die "cpu count must be at least 1: $CPUS"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
	echo "qemu-system-x86_64 is missing; install qemu-desktop" >&2
	exit 1
}

latest_iso() {
	local pattern="$1"
	find "$ROOT/out" -maxdepth 1 -name "$pattern" -printf '%T@ %p\n' 2>/dev/null |
		sort -nr | head -1 | cut -d' ' -f2-
}

if [ "$DISK_ONLY" -eq 0 ]; then
	case "$ISO" in
		"")
			ISO="$(latest_iso 'kawori-offline-*.iso')"
			[ -n "$ISO" ] || ISO="$(latest_iso '*.iso')"
			;;
		offline) ISO="$(latest_iso 'kawori-offline-*.iso')" ;;
		online) ISO="$(latest_iso 'kawori-online-*.iso')" ;;
		any|latest) ISO="$(latest_iso '*.iso')" ;;
	esac
	if [ -z "$ISO" ]; then
		echo "no ISO found; build one or pass --iso PATH" >&2
		exit 1
	fi
	[ -f "$ISO" ] || { echo "ISO not found: $ISO" >&2; exit 1; }
fi

if [ ! -f "$DISK" ]; then
	echo "==> no disk at $DISK; creating one"
	KAWORI_VM_DISK="$DISK" "$ROOT/scripts/vm/create-vm.sh"
fi

# A freshly created qcow2 is tiny and has no partition table. Booting it with
# --disk-only just makes UEFI try stale boot entries and fall back to PXE.
if [ "$(stat -c %s "$DISK")" -lt 1048576 ]; then
	if [ "$DISK_ONLY" -eq 1 ]; then
		die "$DISK looks empty; boot an ISO and install first (do not use --disk-only)"
	fi
	# Installing into a blank disk: old UEFI boot entries point nowhere and
	# can make OVMF skip the ISO. Start from the template again.
	if [ -f "$VM_DIR/OVMF_VARS.fd" ]; then
		echo "==> removing stale UEFI variables for the blank disk"
		rm -f "$VM_DIR/OVMF_VARS.fd"
	fi
fi

mkdir -p "$VM_DIR"
mkdir -p "$SHARE_DIR"
ACCEL=(-accel tcg -cpu max)
if [ -e /dev/kvm ]; then
	ACCEL=(-enable-kvm -cpu host)
fi

ARGS=(
	-machine q35
	"${ACCEL[@]}"
	-m "$MEMORY"
	-smp "$CPUS"
	-name Kawori
	-rtc base=utc
	-drive "file=$DISK,if=virtio,format=qcow2"
	-device virtio-vga
	-usb -device usb-tablet
	-nic "user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:$SSH_PORT-:22"
	-virtfs "local,path=$SHARE_DIR,mount_tag=hostshare,security_model=none"
	-display "gtk,grab-on-hover=on"
)

# QEMU guest agent channel. The installer enables qemu-guest-agent in VMs;
# without this channel the service exits with "failed to start /usr/bin/qemu-ga".
# Keep one socket per disk and never delete a socket a running VM still owns.
QGA_SOCK="$VM_DIR/qga-$(basename "$DISK").sock"
if [ -S "$QGA_SOCK" ]; then
	qga_pattern="$(printf '%s' "$QGA_SOCK" | sed 's/[][\\.^$*+?(){}|]/\\&/g')"
	if pgrep -f -- "$qga_pattern" >/dev/null 2>&1; then
		die "QEMU is already using $QGA_SOCK; stop that VM first"
	fi
	rm -f "$QGA_SOCK"
fi
ARGS+=(
	-device virtio-serial-pci
	-chardev "socket,path=$QGA_SOCK,server=on,wait=off,id=qga0"
	-device "virtserialport,chardev=qga0,name=org.qemu.guest_agent.0"
)

# QEMU 6.1+ can relay the SPICE vdagent protocol to the GTK clipboard.
# The guest still needs the spice-vdagent daemon and its OpenRC service running.
if qemu-system-x86_64 -chardev help 2>&1 | grep -q qemu-vdagent; then
	ARGS+=(
		-device virtio-serial-pci
		-chardev qemu-vdagent,id=vdagent,name=vdagent,clipboard=on
		-device virtserialport,chardev=vdagent,name=com.redhat.spice.0
	)
fi

if [ "$DISK_ONLY" -eq 0 ]; then
	ARGS+=(-cdrom "$ISO" -boot order=d,menu=on)
else
	ARGS+=(-boot order=c,menu=on)
fi

if [ "$BIOS" -eq 0 ]; then
	OVMF_CODE=""
	for f in \
		/usr/share/edk2/x64/OVMF_CODE.4m.fd \
		/usr/share/edk2/x64/OVMF_CODE.fd \
		/usr/share/OVMF/OVMF_CODE.4m.fd \
		/usr/share/OVMF/OVMF_CODE.fd \
		/usr/share/edk2-ovmf/x64/OVMF_CODE.fd; do
		[ -f "$f" ] && OVMF_CODE="$f" && break
	done
	OVMF_VARS_SRC=""
	for f in \
		/usr/share/edk2/x64/OVMF_VARS.4m.fd \
		/usr/share/edk2/x64/OVMF_VARS.fd \
		/usr/share/OVMF/OVMF_VARS.4m.fd \
		/usr/share/OVMF/OVMF_VARS.fd \
		/usr/share/edk2-ovmf/x64/OVMF_VARS.fd; do
		[ -f "$f" ] && OVMF_VARS_SRC="$f" && break
	done
	if [ -z "$OVMF_CODE" ] || [ -z "$OVMF_VARS_SRC" ]; then
		echo "OVMF firmware not found; install edk2-ovmf or use --bios" >&2
		exit 1
	fi
	OVMF_VARS="$VM_DIR/OVMF_VARS.fd"
	[ -f "$OVMF_VARS" ] || cp "$OVMF_VARS_SRC" "$OVMF_VARS"
	ARGS+=(
		-drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
		-drive "if=pflash,format=raw,file=$OVMF_VARS"
	)
fi

if [ "$SERIAL" -eq 1 ]; then
	ARGS+=(-serial mon:stdio)
else
	ARGS+=(-serial "file:$VM_DIR/serial.log")
fi

if [ "$DISK_ONLY" -eq 0 ]; then
	echo "==> ISO:  $ISO"
else
	echo "==> booting installed disk only"
fi
echo "==> disk: $DISK"
echo "==> serial log: $VM_DIR/serial.log"
echo "==> host share: $SHARE_DIR (guest mount tag: hostshare)"
echo "==> ssh: ssh -p $SSH_PORT test@127.0.0.1 (enable sshd in the guest)"
exec qemu-system-x86_64 "${ARGS[@]}"
