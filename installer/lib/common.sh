# Shared helpers for kawori-install.  Sourced, not executed.
if [ -n "${KAWORI_COMMON_SH:-}" ]; then
	return 0
fi
KAWORI_COMMON_SH=1

log()  { printf '==> %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

require_cmd() {
	command -v "$1" >/dev/null 2>&1 || die "missing command: $1"
}

prompt() {
	local text answer
	text="$1"
	printf '%s: ' "$text" >&2
	read -r answer
	printf '%s' "$answer"
}

prompt_default() {
	local text default answer
	text="$1"
	default="$2"
	printf '%s [%s]: ' "$text" "$default" >&2
	read -r answer
	printf '%s' "${answer:-$default}"
}

confirm_destroy() {
	local answer
	if [ "${ASSUME_YES:-0}" -eq 1 ]; then
		warn "--yes supplied; skipping erase confirmation"
		return 0
	fi
	warn "This will ERASE ${TARGET_DISK} and everything on it."
	printf "Type 'ERASE %s' to continue: " "$TARGET_DISK" >&2
	read -r answer
	[ "$answer" = "ERASE $TARGET_DISK" ] || die "aborted"
}

is_uefi() {
	[ -d /sys/firmware/efi ]
}

list_disks() {
	lsblk -dpno NAME,SIZE,MODEL,TYPE | awk '$4 == "disk"'
}

is_mounted() {
	local dev="$1"
	lsblk -no MOUNTPOINT "$dev" 2>/dev/null | grep -qv '^$'
}

is_root_disk() {
	local dev="$1" root_src root_disk
	root_src="$(findmnt -n -o SOURCE / 2>/dev/null || true)"
	[ -n "$root_src" ] || return 1
	root_disk="$(lsblk -no PKNAME "$root_src" 2>/dev/null || true)"
	[ -n "$root_disk" ] || return 1
	[ "/dev/${root_disk}" = "$dev" ]
}

available_profiles() {
	local f
	for f in "$PROFILEDIR"/*.list; do
		[ -e "$f" ] || continue
		basename "$f" .list
	done | grep -v '^common$' | tr '\n' ' '
}

print_plan() {
	log "Kawori installation plan"
	printf '  disk:      %s (%s)\n' "$TARGET_DISK" "$(lsblk -dno SIZE "$TARGET_DISK")"
	printf '  firmware:  %s\n' "$(is_uefi && echo UEFI || echo BIOS)"
	printf '  profile:   %s\n' "$PROFILE"
	printf '  hostname:  %s\n' "$HOSTNAME"
	printf '  user:      %s\n' "${USERNAME:-<prompted at install time>}"
	printf '  timezone:  %s\n' "$TIMEZONE"
	printf '  locale:    %s\n' "$LOCALE"
	printf '  keymap:    %s\n' "$KEYMAP"
	printf '  target:    %s\n' "$KAWORI_TARGET"
	plan_disk "$TARGET_DISK"
}

print_packages() {
	log "Packages to install (from profiles/common.list + profiles/${PROFILE}.list)"
	profile_packages "$PROFILE" | sed 's/^/  /'
}
