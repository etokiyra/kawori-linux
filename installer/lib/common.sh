# shellcheck shell=bash
# Shared helpers for kawori-install.  Sourced, not executed.
if [ -n "${KAWORI_COMMON_SH:-}" ]; then
	return 0
fi
KAWORI_COMMON_SH=1

C_RESET=""
C_BOLD=""
C_DIM=""
C_CYAN=""
C_GREEN=""
C_YELLOW=""
C_RED=""
if [ -z "${NO_COLOR:-}" ]; then
	C_RESET=$'\033[0m'
	C_BOLD=$'\033[1m'
	C_DIM=$'\033[2m'
	C_CYAN=$'\033[1;36m'
	C_GREEN=$'\033[1;32m'
	C_YELLOW=$'\033[1;33m'
	C_RED=$'\033[1;31m'
fi

log()  { printf '%s==>%s %s\n' "$C_CYAN" "$C_RESET" "$*"; }
ok()   { printf '%s==>%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%swarning:%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
die()  { printf '%serror:%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

section() {
	printf '\n%s── %s %s──%s\n' "$C_BOLD" "$*" \
		"$(printf '─%.0s' $(seq 1 $((48 > ${#1} ? 48 - ${#1} : 2))))" "$C_RESET"
}

banner() {
	printf '\n'
	if [ -r /usr/share/kawori/logo-small.txt ]; then
		cat /usr/share/kawori/logo-small.txt
	else
		printf '  Kawori Linux\n'
	fi
	printf '\n  %sKawori Linux installer%s\n' "$C_BOLD" "$C_RESET"
	printf '  %sArtix base · OpenRC · no systemd%s\n\n' "$C_DIM" "$C_RESET"
}

profile_menu() {
	local current="${1:-xfce}" default=1 i=1 choice
	local names=(xfce plasma cinnamon mate lxqt hyprland cosmic none)
	local descs=(
		"XFCE 4.20 — light X11 desktop (recommended)"
		"KDE Plasma 6 — Wayland/X11 desktop"
		"Cinnamon — GTK desktop, X11"
		"MATE — classic GTK desktop, X11"
		"LXQt — lightweight Qt desktop, X11"
		"Hyprland — Wayland compositor; Caelestia or end-4 shell"
		"COSMIC — experimental Wayland desktop"
		"No desktop — configured base system only"
	)
	for i in "${!names[@]}"; do
		if [ "${names[$i]}" = "$current" ]; then
			default=$((i + 1))
		fi
	done
	i=1
	for name in "${names[@]}"; do
		printf '  %s%2d)%s %-10s %s\n' "$C_CYAN" "$i" "$C_RESET" \
			"$name" "${descs[$((i - 1))]}" >&2
		i=$((i + 1))
	done
	while :; do
		printf '%sChoose profile [%d]:%s ' "$C_BOLD" "$default" "$C_RESET" >&2
		read -r choice
		[ -n "$choice" ] || choice="$default"
		if [[ "$choice" =~ ^[0-9]+$ ]]; then
			if [ "$choice" -ge 1 ] && [ "$choice" -le "${#names[@]}" ]; then
				printf '%s' "${names[$((choice - 1))]}"
				return 0
			fi
		else
			for name in "${names[@]}"; do
				if [ "$choice" = "$name" ]; then
					printf '%s' "$name"
					return 0
				fi
			done
		fi
		warn "enter a number from 1 to ${#names[@]} or a profile name"
	done
}

hypr_shell_menu() {
	local current="${1:-caelestia}" default=1 i=1 choice
	local names=(caelestia end4)
	local descs=(
		"Caelestia — Quickshell desktop and dotfiles"
		"end-4 / illogical-impulse — Quickshell desktop and dotfiles"
	)
	for i in "${!names[@]}"; do
		if [ "${names[$i]}" = "$current" ]; then
			default=$((i + 1))
		fi
	done
	i=1
	for name in "${names[@]}"; do
		printf '  %s%2d)%s %-12s %s\n' "$C_CYAN" "$i" "$C_RESET" \
			"$name" "${descs[$((i - 1))]}" >&2
		i=$((i + 1))
	done
	while :; do
		printf '%sChoose Hyprland shell [%d]:%s ' "$C_BOLD" "$default" "$C_RESET" >&2
		read -r choice
		[ -n "$choice" ] || choice="$default"
		if [[ "$choice" =~ ^[0-9]+$ ]]; then
			if [ "$choice" -ge 1 ] && [ "$choice" -le "${#names[@]}" ]; then
				printf '%s' "${names[$((choice - 1))]}"
				return 0
			fi
		else
			for name in "${names[@]}"; do
				if [ "$choice" = "$name" ]; then
					printf '%s' "$name"
					return 0
				fi
			done
		fi
		warn "enter a number from 1 to ${#names[@]} or caelestia/end4"
	done
}

install_mode_menu() {
	local current="${1:-online}" offer_offline="${2:-0}" default=1 i=1 choice
	if [ "$offer_offline" -eq 0 ]; then
		printf '%s' online
		return 0
	fi
	local names=(online) descs=("download packages; all desktop profiles")
	names+=(offline)
	descs+=("no desktop; install entirely from the ISO")
	for i in "${!names[@]}"; do
		if [ "${names[$i]}" = "$current" ]; then
			default=$((i + 1))
		fi
	done
	i=1
	for name in "${names[@]}"; do
		printf '  %s%2d)%s %-8s %s\n' "$C_CYAN" "$i" "$C_RESET" \
			"$name" "${descs[$((i - 1))]}" >&2
		i=$((i + 1))
	done
	while :; do
		printf '%sChoose installation mode [%d]:%s ' "$C_BOLD" "$default" "$C_RESET" >&2
		read -r choice
		[ -n "$choice" ] || choice="$default"
		if [[ "$choice" =~ ^[0-9]+$ ]]; then
			if [ "$choice" -ge 1 ] && [ "$choice" -le "${#names[@]}" ]; then
				printf '%s' "${names[$((choice - 1))]}"
				return 0
			fi
		else
			for name in "${names[@]}"; do
				if [ "$choice" = "$name" ]; then
					printf '%s' "$name"
					return 0
				fi
			done
		fi
		warn "enter a number from 1 to ${#names[@]} or online/offline"
	done
}

require_cmd() {
	command -v "$1" >/dev/null 2>&1 || die "missing command: $1"
}

prompt() {
	local text answer
	text="$1"
	printf '%s%s%s: ' "$C_BOLD" "$text" "$C_RESET" >&2
	read -r answer
	printf '%s' "$answer"
}

prompt_default() {
	local text default answer
	text="$1"
	default="$2"
	printf '%s%s%s [%s%s%s]: ' "$C_BOLD" "$text" "$C_RESET" \
		"$C_CYAN" "$default" "$C_RESET" >&2
	read -r answer
	printf '%s' "${answer:-$default}"
}

prompt_secret() {
	local text answer
	text="$1"
	printf '%s: ' "$text" >&2
	if [ -t 0 ]; then
		# read -s restores the terminal itself, so Ctrl-C cannot leave
		# echo disabled the way an explicit stty -echo could.
		read -rs answer
		printf '\n' >&2
	else
		read -r answer
	fi
	printf '%s' "$answer"
}

yesno() {
	local text default answer
	text="$1"
	default="${2:-1}"
	if [ "$default" -eq 1 ]; then
		printf '%s%s%s [%sY%s/%sn%s]: ' "$C_BOLD" "$text" "$C_RESET" \
			"$C_GREEN" "$C_RESET" "$C_RED" "$C_RESET" >&2
	else
		printf '%s%s%s [%sy%s/%sN%s]: ' "$C_BOLD" "$text" "$C_RESET" \
			"$C_GREEN" "$C_RESET" "$C_RED" "$C_RESET" >&2
	fi
	read -r answer
	case "$answer" in
		[Yy]|[Yy][Ee][Ss]) return 0 ;;
		[Nn]|[Nn][Oo]) return 1 ;;
		'') [ "$default" -eq 1 ] ;;
		*) warn "please answer y or n"; yesno "$text" "$default" ;;
	esac
}

confirm_destroy() {
	local answer
	if [ "${ASSUME_YES:-0}" -eq 1 ]; then
		warn "--yes supplied; skipping erase confirmation"
		return 0
	fi
	warn "This will ERASE ${TARGET_DISK} and everything on it."
	printf '  If that is not what you want, press Ctrl-C now.\n' >&2
	printf "Type 'ERASE %s' to continue: " "$TARGET_DISK" >&2
	read -r answer
	[ "$answer" = "ERASE $TARGET_DISK" ] || die "aborted; the disk was not modified"
}

is_uefi() {
	[ -d /sys/firmware/efi ]
}

list_disks() {
	# Raw output keeps every field single-space separated so the menu can
	# split NAME/SIZE/MODEL reliably; MODEL itself may contain spaces.
	lsblk -drpno NAME,SIZE,MODEL,TYPE |
		awk '$NF == "disk" && $1 !~ /^\/dev\/(zram|loop|ram)/ && $2 != "0B" {
			NF--; print
		}'
}

disk_menu() {
	local current="${1:-}" default=1 i=1 choice line name size model
	local -a names=() sizes=() models=()

	while IFS= read -r line; do
		read -r name size model <<< "$line"
		names+=("$name")
		sizes+=("$size")
		# lsblk -r escapes spaces in the model string.
		models+=("${model//\\x20/ }")
	done < <(list_disks)

	[ "${#names[@]}" -gt 0 ] || die "no disks found"
	for i in "${!names[@]}"; do
		if [ "${names[$i]}" = "$current" ]; then
			default=$((i + 1))
		fi
	done
	i=1
	for name in "${names[@]}"; do
		printf '  %s%2d)%s %-14s %-8s %s\n' "$C_CYAN" "$i" "$C_RESET" \
			"$name" "${sizes[$((i - 1))]}" "${models[$((i - 1))]}" >&2
		i=$((i + 1))
	done
	while :; do
		printf '%sTarget disk [%d]:%s ' "$C_BOLD" "$default" "$C_RESET" >&2
		read -r choice
		[ -n "$choice" ] || choice="$default"
		if [[ "$choice" =~ ^[0-9]+$ ]]; then
			if [ "$choice" -ge 1 ] && [ "$choice" -le "${#names[@]}" ]; then
				printf '%s' "${names[$((choice - 1))]}"
				return 0
			fi
		elif [ -b "$choice" ]; then
			printf '%s' "$choice"
			return 0
		fi
		warn "enter a number from 1 to ${#names[@]} or a block device path"
	done
}

is_mounted() {
	local dev="$1"
	lsblk -no MOUNTPOINT "$dev" 2>/dev/null | grep -qv '^$'
}

is_root_disk() {
	local dev="$1" root_src root_disk
	[ -n "$dev" ] || return 1
	dev="$(readlink -f "$dev" 2>/dev/null || printf '%s' "$dev")"
	root_src="$(findmnt -n -o SOURCE / 2>/dev/null || true)"
	[ -n "$root_src" ] || return 1
	# Btrfs subvolumes show up as /dev/sda2[/@]; strip the suffix so the
	# parent disk can still be resolved.
	root_src="${root_src%%[*}"
	# Walk the whole device stack (LUKS, LVM, partitions) up to the physical
	# disks. PKNAME alone stops at the LUKS mapping on an encrypted root, and
	# a RAID/multi-device root has more than one disk.
	local disk found=0
	while IFS= read -r disk; do
		disk="$(readlink -f "/dev/${disk}" 2>/dev/null || printf '/dev/%s' "$disk")"
		if [ "$disk" = "$dev" ]; then
			found=1
			break
		fi
	done < <(lsblk -lsno NAME,TYPE "$root_src" 2>/dev/null |
		awk '$2 == "disk" { print $1 }')
	[ "$found" -eq 1 ]
}

available_profiles() {
	local f
	for f in "$PROFILEDIR"/*.list; do
		[ -e "$f" ] || continue
		basename "$f" .list
	done | grep -Ev '^(common|recommended)$' | tr '\n' ' '
}

# /dev/vda -> /dev/vda1, /dev/nvme0n1 -> /dev/nvme0n1p1
part_path() {
	local disk="$1" num="$2"
	case "$disk" in
		*[0-9]) printf '%sp%s' "$disk" "$num" ;;
		*) printf '%s%s' "$disk" "$num" ;;
	esac
}

mount_pseudo() {
	local target="$1"
	mkdir -p "$target/dev" "$target/proc" "$target/sys" "$target/run"
	mountpoint -q "$target/dev" || {
		mount --rbind /dev "$target/dev"
		mount --make-rslave "$target/dev"
	}
	mountpoint -q "$target/proc" || {
		mount --rbind /proc "$target/proc"
		mount --make-rslave "$target/proc"
	}
	mountpoint -q "$target/sys" || {
		mount --rbind /sys "$target/sys"
		mount --make-rslave "$target/sys"
	}
}

umount_pseudo() {
	local target="$1" status=0
	for d in sys proc dev; do
		if mountpoint -q "$target/$d"; then
			umount -R "$target/$d" 2>/dev/null || {
				warn "could not unmount $target/$d"
				status=1
			}
		fi
	done
	return "$status"
}

print_plan() {
	section "Installation plan"
	printf '  %-10s %s (%s)\n' "disk:" "$TARGET_DISK" "$(lsblk -dno SIZE "$TARGET_DISK")"
	printf '  %-10s %s\n' "firmware:" "$(is_uefi && echo UEFI || echo BIOS)"
	printf '  %-10s %s\n' "kernel:" "$KERNEL"
	printf '  %-10s %s\n' "profile:" "$PROFILE"
	if [ "$PROFILE" = hyprland ]; then
		printf '  %-10s %s\n' "hypr shell:" "$HYPR_SHELL"
	fi
	printf '  %-10s %s\n' "mode:" "${INSTALL_MODE:-online}"
	printf '  %-10s %s\n' "layout:" "$LAYOUT"
	printf '  %-11s %s\n' "filesystem:" "$FILESYSTEM"
	printf '  %-11s %s\n' "luks:" "$( [ "$USE_LUKS" -eq 1 ] && echo yes || echo no )"
	printf '  %-10s %s\n' "hostname:" "$HOSTNAME"
	printf '  %-10s %s\n' "user:" "${USERNAME:-<prompted at install time>}"
	printf '  %-10s %s\n' "timezone:" "$TIMEZONE"
	printf '  %-10s %s\n' "locale:" "$LOCALE"
	printf '  %-10s %s\n' "keymap:" "$KEYMAP"
	printf '  %-10s %s\n' "audio:" "$( [ "$ENABLE_AUDIO" -eq 1 ] && echo yes || echo no )"
	printf '  %-10s %s\n' "bluetooth:" "$( [ "$ENABLE_BLUETOOTH" -eq 1 ] && echo yes || echo no )"
	printf '  %-10s %s\n' "firmware:" "$( [ "${ENABLE_FIRMWARE:-0}" -eq 1 ] && echo yes || echo no )"
	printf '  %-10s %s\n' "arch repos:" "$( [ "${ENABLE_ARCH_REPOS:-1}" -eq 1 ] && echo yes || echo no )"
	printf '  %-10s %s\n' "recommended:" "$( [ "$INSTALL_RECOMMENDED" -eq 1 ] && echo yes || echo no )"
	printf '  %-10s %s\n' "rias:" "$( [ "$INSTALL_RIAS" -eq 1 ] && echo yes || echo no )"
	printf '  %-10s %s\n' "vm guest:" "$( [ "$ENABLE_VM_GUEST" -eq 1 ] && echo yes || echo no )"
	printf '  %-10s %s\n' "target:" "$KAWORI_TARGET"
	plan_disk "$TARGET_DISK"
}

print_packages() {
	local kernel_desc
	section "Packages"
	case "$KERNEL" in
		linux-lts|stable|lts) kernel_desc="linux-lts" ;;
		linux|mainline|latest) kernel_desc="linux" ;;
		linux-zen|zen) kernel_desc="linux-zen" ;;
	esac
	printf '  %sKernel:%s %s\n' "$C_DIM" "$C_RESET" "$kernel_desc"
	printf '  %sMode:%s %s\n' "$C_DIM" "$C_RESET" "${INSTALL_MODE:-online}"
	printf '  %sProfile:%s %s\n' "$C_DIM" "$C_RESET" "$PROFILE"
	if [ "$PROFILE" = hyprland ]; then
		printf '  %sHyprland shell:%s %s\n' "$C_DIM" "$C_RESET" "$HYPR_SHELL"
	fi
	profile_packages "$PROFILE" | sed 's/^/    /'
	if [ "$INSTALL_RECOMMENDED" -eq 1 ]; then
		printf '  %sRecommended CLI extras:%s\n' "$C_DIM" "$C_RESET"
		sed -e 's/#.*//' -e 's/[[:space:]]//g' "${PROFILEDIR}/recommended.list" |
			grep -v '^$' | sed 's/^/    /'
	fi
	if [ "$INSTALL_RIAS" -eq 1 ]; then
		printf '  %srias:%s rias package, static Nix store and nixpkgs indexes\n' \
			"$C_DIM" "$C_RESET"
	fi
	if [ "$ENABLE_VM_GUEST" -eq 1 ]; then
		printf '  %sVM guest:%s spice-vdagent, qemu-guest-agent\n' "$C_DIM" "$C_RESET"
	fi
}
