# shellcheck shell=bash
# Disk backend for kawori-install.
if [ -n "${KAWORI_DISK_SH:-}" ]; then
	return 0
fi
KAWORI_DISK_SH=1

plan_disk() {
	local disk="${1:-${GRUB_DISK:-${TARGET_DISK:-}}}" size

	if [ "${LAYOUT:-full}" = "manual" ]; then
		printf '\n  Manual layout:\n'
		printf '    root      %s (%s)%s -> /\n' "$ROOT_PART" "$FILESYSTEM" \
			"$( [ "${USE_LUKS:-0}" -eq 1 ] && echo ' [LUKS]' || echo '' )"
		[ -n "${BOOT_PART:-}" ] &&
			printf '    boot      %s (ext4) -> /boot\n' "$BOOT_PART"
		[ -n "${ESP_PART:-}" ] &&
			printf '    ESP       %s%s -> /boot/efi\n' "$ESP_PART" \
				"$( [ "${FORMAT_ESP:-0}" -eq 1 ] && echo ' (will format)' || echo ' (kept)' )"
		printf '    swapfile  %s  /swapfile\n\n' "${KAWORI_SWAP_SIZE:-4G}"
		return 0
	fi

	size="$(lsblk -dno SIZE "$disk")"
	printf '\n  Layout on %s (%s):\n' "$disk" "$size"
	if is_uefi; then
		printf '    p1  512M  EFI System Partition (FAT32)  -> /boot/efi\n'
		if [ "${USE_LUKS:-0}" -eq 1 ]; then
			printf '    p2    1G  boot filesystem (ext4)        -> /boot\n'
			printf '    p3  rest  LUKS2 container (%s)          -> /\n' "$FILESYSTEM"
		else
			printf '    p2  rest  Linux filesystem (%s)         -> /\n' "$FILESYSTEM"
		fi
	else
		printf '    p1    1M  BIOS boot partition\n'
		if [ "${USE_LUKS:-0}" -eq 1 ]; then
			printf '    p2    1G  boot filesystem (ext4)        -> /boot\n'
			printf '    p3  rest  LUKS2 container (%s)          -> /\n' "$FILESYSTEM"
		else
			printf '    p2  rest  Linux filesystem (%s)         -> /\n' "$FILESYSTEM"
		fi
	fi
	printf '    swapfile  %s  /swapfile\n\n' "${KAWORI_SWAP_SIZE:-4G}"
}

list_partitions() {
	lsblk -lpno NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINT |
		awk '$3 == "part"'
}

parent_disk() {
	local part="$1" parent
	parent="$(lsblk -no PKNAME "$part" 2>/dev/null | head -1)"
	[ -n "$parent" ] || die "could not determine the parent disk for $part"
	printf '/dev/%s' "$parent"
}

validate_partition() {
	local part="$1" role="$2"
	[ -b "$part" ] || die "$role is not a block device: $part"
	[ "$(lsblk -dno TYPE "$part" 2>/dev/null)" = "part" ] ||
		die "$role must be a partition, not a whole disk: $part"
	is_mounted "$part" && die "$role is already mounted: $part"
	is_root_disk "$(parent_disk "$part")" &&
		die "$role is on the disk containing the running root filesystem"
	# The checks above intentionally return non-zero when a partition is safe.
	# Do not leak that status to the caller under set -e.
	return 0
}

manual_select() {
	local esp_type
	if [ "${ASSUME_YES:-0}" -eq 1 ] && [ -z "${ROOT_PART_ARG:-}" ]; then
		die "manual layout with --yes requires --root-part"
	fi

	log "Available partitions:"
	list_partitions
	printf '\n'

	ROOT_PART="${ROOT_PART_ARG:-$(prompt 'Root partition (e.g. /dev/vda2)')}"
	validate_partition "$ROOT_PART" "root"
	ROOT_PART="$(readlink -f "$ROOT_PART")"
	# GRUB_DISK is always a whole disk here; resolve by-id/by-path symlinks.
	GRUB_DISK="$(readlink -f "$(parent_disk "$ROOT_PART")")"

	if is_uefi; then
		if [ "${ASSUME_YES:-0}" -eq 1 ] && [ -z "${ESP_PART_ARG:-}" ]; then
			die "manual UEFI layout with --yes requires --esp-part"
		fi
		ESP_PART="${ESP_PART_ARG:-$(prompt 'EFI System Partition (e.g. /dev/vda1)')}"
		validate_partition "$ESP_PART" "ESP"
		ESP_PART="$(readlink -f "$ESP_PART")"
		[ "$ESP_PART" != "$ROOT_PART" ] || die "ESP and root cannot be the same partition"
	else
		ESP_PART=""
	fi

	if [ "${USE_LUKS:-0}" -eq 1 ]; then
		if [ "${ASSUME_YES:-0}" -eq 1 ] && [ -z "${BOOT_PART_ARG:-}" ]; then
			die "manual LUKS layout with --yes requires --boot-part"
		fi
		BOOT_PART="${BOOT_PART_ARG:-$(prompt 'Unencrypted /boot partition (ext4)')}"
		validate_partition "$BOOT_PART" "boot"
		BOOT_PART="$(readlink -f "$BOOT_PART")"
		[ "$BOOT_PART" != "$ROOT_PART" ] || die "/boot and root cannot be the same partition"
		[ "$BOOT_PART" != "$ESP_PART" ] || die "/boot and ESP cannot be the same partition"
	else
		BOOT_PART=""
	fi

	if is_uefi; then
		esp_type="$(blkid -s TYPE -o value "$ESP_PART" 2>/dev/null || true)"
		if [ -z "$esp_type" ]; then
			# A blank ESP cannot hold GRUB; format it unless explicitly told not to.
			if [ "${FORMAT_ESP_SET:-0}" -eq 0 ]; then
				FORMAT_ESP=1
			fi
		elif [ "${ASSUME_YES:-0}" -eq 1 ] || [ "${FORMAT_ESP_SET:-0}" -eq 1 ]; then
			: # keep the explicit/default choice without prompting
		elif yesno "Format the existing ESP at $ESP_PART?" 0; then
			FORMAT_ESP=1
		else
			FORMAT_ESP=0
		fi
		if [ "${FORMAT_ESP:-0}" -eq 0 ] && [ "$esp_type" != vfat ]; then
			die "ESP $ESP_PART has filesystem '${esp_type:-none}', not FAT; choose a FAT ESP or use --format-esp"
		fi
	else
		if [ "${FORMAT_ESP_SET:-0}" -eq 1 ]; then
			warn "--format-esp has no effect on a BIOS install; there is no ESP"
		fi
		FORMAT_ESP=0
	fi

	TARGET_DISK="$GRUB_DISK"
}

confirm_manual_destroy() {
	local answer actions
	actions="$ROOT_PART"
	[ -n "${BOOT_PART:-}" ] && actions="$actions $BOOT_PART"
	[ -n "${ESP_PART:-}" ] && [ "${FORMAT_ESP:-0}" -eq 1 ] && actions="$actions $ESP_PART"

	warn "Manual installation will format: $actions"
	if [ "${USE_LUKS:-0}" -eq 1 ]; then
		warn "The root partition will be replaced with a LUKS2 container."
	fi
	if [ "${ASSUME_YES:-0}" -eq 1 ]; then
		warn "--yes supplied; skipping manual erase confirmation"
		return 0
	fi
	printf "Type 'FORMAT' to continue: " >&2
	read -r answer
	[ "$answer" = "FORMAT" ] || die "aborted"
}

installer_preflight() {
	[ "$(id -u)" -eq 0 ] || die "run the installer as root (sudo kawori-install ...)"
	KAWORI_TARGET="$(readlink -f "$KAWORI_TARGET")"
	[ "$KAWORI_TARGET" != "/" ] || die "refusing to install over the running root"
	[ -d "$KAWORI_TARGET" ] || die "target mountpoint does not exist: $KAWORI_TARGET"
	require_cmd wipefs
	require_cmd blkid
	require_cmd mount
	require_cmd umount
	require_cmd mountpoint
	require_cmd chroot
	require_cmd pacman
	require_cmd pacman-key
	require_cmd gpg
	require_cmd fallocate
	require_cmd mkswap
	require_cmd udevadm
	require_cmd lsblk
	require_cmd findmnt

	case "${FILESYSTEM:-ext4}" in
		ext4) require_cmd mkfs.ext4 ;;
		xfs)
			require_cmd mkfs.xfs
			;;
		btrfs)
			require_cmd mkfs.btrfs
			require_cmd btrfs
			;;
		*) die "unsupported filesystem: $FILESYSTEM" ;;
	esac
	if [ "${USE_LUKS:-0}" -eq 1 ]; then
		require_cmd cryptsetup
	fi
	if is_uefi && [ "${FORMAT_ESP:-0}" -eq 1 ]; then
		require_cmd mkfs.fat
	fi

	if [ "${LAYOUT:-full}" = "full" ]; then
		require_cmd sgdisk
		require_cmd partprobe
		[ -b "$TARGET_DISK" ] || die "not a block device: $TARGET_DISK"
		[ "$(lsblk -dno TYPE "$TARGET_DISK" 2>/dev/null)" = "disk" ] ||
			die "full-disk layout requires a whole disk, not a partition: $TARGET_DISK"
		is_mounted "$TARGET_DISK" && die "$TARGET_DISK or one of its partitions is mounted"
		is_root_disk "$TARGET_DISK" && die "$TARGET_DISK contains the running root filesystem"
	else
		[ -b "$ROOT_PART" ] || die "root partition is not a block device: $ROOT_PART"
		is_mounted "$ROOT_PART" && die "root partition is already mounted: $ROOT_PART"
		[ -n "${GRUB_DISK:-}" ] || die "manual layout did not select a disk"
		is_root_disk "$GRUB_DISK" && die "$GRUB_DISK contains the running root filesystem"
		if is_uefi; then
			[ -b "$ESP_PART" ] || die "ESP is not a block device: $ESP_PART"
			is_mounted "$ESP_PART" && die "ESP is already mounted: $ESP_PART"
		fi
		if [ "${USE_LUKS:-0}" -eq 1 ]; then
			[ -b "$BOOT_PART" ] || die "/boot partition is not a block device: $BOOT_PART"
			is_mounted "$BOOT_PART" && die "/boot partition is already mounted: $BOOT_PART"
		fi
	fi

	if mountpoint -q "$KAWORI_TARGET"; then
		die "$KAWORI_TARGET is already mounted; unmount it before running the installer"
	fi

	[ -d "$KAWORI_PACKAGE_REPO" ] ||
		die "package repo not found at $KAWORI_PACKAGE_REPO"
	[ -r "${KAWORI_KEY:-/usr/share/kawori/kawori.gpg}" ] ||
		die "Kawori public key not found at ${KAWORI_KEY:-/usr/share/kawori/kawori.gpg}; refusing to erase the target"

	shopt -s nullglob
	local -a profile_pkgs=("$KAWORI_PACKAGE_REPO"/kawori-desktop-"$PROFILE"-*.pkg.tar.zst)
	shopt -u nullglob
	[ "${#profile_pkgs[@]}" -gt 0 ] ||
		die "profile package kawori-desktop-$PROFILE is not in the local repo (build it first)"

	# The online installer needs Artix binary packages for the desktop/base
	# profile. Fail before erasing the disk if the network is not up.
	if [ "${INSTALL_MODE:-online}" = online ] && command -v nm-online >/dev/null 2>&1; then
		nm-online -q -t 20 >/dev/null 2>&1 ||
			die "no network connection; connect with nmcli and retry"
	fi

	local bytes root_mb swap_mb
	if [ "${LAYOUT:-full}" = "full" ]; then
		bytes="$(lsblk -bno SIZE "$TARGET_DISK" | head -1)"
		root_mb=$((bytes / 1048576 - 2)) # GPT backup/header and alignment
		if is_uefi; then
			root_mb=$((root_mb - 512))
		else
			root_mb=$((root_mb - 1))
		fi
		[ "${USE_LUKS:-0}" -eq 0 ] || root_mb=$((root_mb - 1024))
	else
		bytes="$(lsblk -bno SIZE "$ROOT_PART" | head -1)"
		root_mb=$((bytes / 1048576))
	fi
	[ -n "$bytes" ] || die "could not determine the target size"
	swap_mb="$(swap_size_mb)"
	if [ "$root_mb" -le "$swap_mb" ]; then
		die "target leaves ${root_mb} MiB for root, but the swapfile needs ${swap_mb} MiB; use a larger target or smaller --swap-size"
	fi
	if [ $((root_mb - swap_mb)) -lt 8192 ]; then
		warn "target leaves less than 8 GiB for the system after swap; the install may not fit"
	fi
}

disk_partition() {
	local root_index
	log "Partitioning $TARGET_DISK (GPT)"
	wipefs -a "$TARGET_DISK" >/dev/null 2>&1 || true
	sgdisk --zap-all "$TARGET_DISK" >/dev/null

	if is_uefi; then
		sgdisk -n 1:0:+512M -t 1:ef00 -c 1:KAWORI_ESP "$TARGET_DISK" >/dev/null
		ESP_PART="$(part_path "$TARGET_DISK" 1)"
		FORMAT_ESP=1
		if [ "${USE_LUKS:-0}" -eq 1 ]; then
			sgdisk -n 2:0:+1G -t 2:8300 -c 2:KAWORI_BOOT "$TARGET_DISK" >/dev/null
			sgdisk -n 3:0:0 -t 3:8300 -c 3:KAWORI_ROOT "$TARGET_DISK" >/dev/null
			BOOT_PART="$(part_path "$TARGET_DISK" 2)"
			ROOT_PART="$(part_path "$TARGET_DISK" 3)"
		else
			sgdisk -n 2:0:0 -t 2:8300 -c 2:KAWORI_ROOT "$TARGET_DISK" >/dev/null
			BOOT_PART=""
			ROOT_PART="$(part_path "$TARGET_DISK" 2)"
		fi
	else
		sgdisk -n 1:0:+1M -t 1:ef02 -c 1:KAWORI_BIOS "$TARGET_DISK" >/dev/null
		ESP_PART=""
		if [ "${FORMAT_ESP_SET:-0}" -eq 1 ]; then
			warn "--format-esp ignored on a BIOS install; there is no ESP"
		fi
		FORMAT_ESP=0
		if [ "${USE_LUKS:-0}" -eq 1 ]; then
			sgdisk -n 2:0:+1G -t 2:8300 -c 2:KAWORI_BOOT "$TARGET_DISK" >/dev/null
			sgdisk -n 3:0:0 -t 3:8300 -c 3:KAWORI_ROOT "$TARGET_DISK" >/dev/null
			BOOT_PART="$(part_path "$TARGET_DISK" 2)"
			ROOT_PART="$(part_path "$TARGET_DISK" 3)"
		else
			sgdisk -n 2:0:0 -t 2:8300 -c 2:KAWORI_ROOT "$TARGET_DISK" >/dev/null
			BOOT_PART=""
			ROOT_PART="$(part_path "$TARGET_DISK" 2)"
		fi
	fi

	partprobe "$TARGET_DISK" >/dev/null 2>&1 || true
	udevadm settle >/dev/null 2>&1 || sleep 2

	[ -b "$ROOT_PART" ] || die "root partition did not appear: $ROOT_PART"
	if is_uefi; then
		[ -b "$ESP_PART" ] || die "ESP did not appear: $ESP_PART"
	fi
	if [ -n "$BOOT_PART" ]; then
		[ -b "$BOOT_PART" ] || die "boot partition did not appear: $BOOT_PART"
	fi
}

make_root_filesystem() {
	local dev="$1"
	case "$FILESYSTEM" in
		ext4) mkfs.ext4 -F -L KAWORI_ROOT "$dev" >/dev/null ;;
		xfs)
			# GRUB 2.12 cannot read the exchange, parent or metadir
			# incompatible XFS features. Newer xfsprogs enables exchange and
			# parent by default, so disable the features the local mkfs.xfs
			# knows about and keep /boot readable by GRUB.
			local -a xfs_opts=()
			local xfs_usage
			xfs_usage="$(mkfs.xfs 2>&1 || true)"
			if grep -q 'exchange=' <<<"$xfs_usage"; then
				xfs_opts+=(-i exchange=0)
			fi
			if grep -q 'metadir=' <<<"$xfs_usage"; then
				xfs_opts+=(-m metadir=0)
			fi
			if grep -q 'parent=' <<<"$xfs_usage"; then
				xfs_opts+=(-n parent=0)
			fi
			mkfs.xfs -f -L KAWORI_ROOT "${xfs_opts[@]}" "$dev" >/dev/null
			;;
		btrfs) mkfs.btrfs -f -L KAWORI_ROOT "$dev" >/dev/null ;;
		*) die "unsupported filesystem: $FILESYSTEM" ;;
	esac
}

swap_size_mb() {
	case "${KAWORI_SWAP_SIZE:-4G}" in
		*G) printf '%s' "$((10#${KAWORI_SWAP_SIZE%G} * 1024))" ;;
		*M) printf '%s' "$((10#${KAWORI_SWAP_SIZE%M}))" ;;
		*) die "KAWORI_SWAP_SIZE must be like 2G or 4096M" ;;
	esac
}

create_swapfile() {
	local target="$1" size count
	size="${KAWORI_SWAP_SIZE:-4G}"
	count="$(swap_size_mb)"
	log "Creating $size swapfile"
	case "$FILESYSTEM" in
		btrfs)
			if ! btrfs filesystem mkswapfile --size "$size" "$target/swapfile"; then
				die "could not create a Btrfs swapfile"
			fi
			;;
		xfs)
			dd if=/dev/zero of="$target/swapfile" bs=1M count="$count" status=progress ||
				die "could not create the swapfile"
			chmod 600 "$target/swapfile"
			mkswap "$target/swapfile" >/dev/null ||
				die "could not format the swapfile"
			;;
		*)
			if ! fallocate -l "$size" "$target/swapfile" 2>/dev/null; then
				dd if=/dev/zero of="$target/swapfile" bs=1M count="$count" status=progress ||
					die "could not create the swapfile"
			fi
			chmod 600 "$target/swapfile"
			mkswap "$target/swapfile" >/dev/null ||
				die "could not format the swapfile"
			;;
	esac
	chmod 600 "$target/swapfile"
}

disk_format() {
	log "Formatting filesystems"
	if is_uefi && [ "${FORMAT_ESP:-0}" -eq 1 ]; then
		wipefs -a "$ESP_PART" >/dev/null 2>&1 || true
		mkfs.fat -F32 -n KAWORI_ESP "$ESP_PART" >/dev/null
	fi

	if [ -n "${BOOT_PART:-}" ]; then
		wipefs -a "$BOOT_PART" >/dev/null 2>&1 || true
		mkfs.ext4 -F -L KAWORI_BOOT "$BOOT_PART" >/dev/null
		BOOT_UUID="$(blkid -s UUID -o value "$BOOT_PART")"
		[ -n "$BOOT_UUID" ] || die "could not read /boot UUID"
	fi

	if [ "${USE_LUKS:-0}" -eq 1 ]; then
		[ -n "${LUKS_PASSWORD:-}" ] || die "missing LUKS passphrase"
		wipefs -a "$ROOT_PART" >/dev/null 2>&1 || true
		printf '%s' "$LUKS_PASSWORD" |
			cryptsetup luksFormat --type luks2 --batch-mode --key-file - "$ROOT_PART" ||
			die "cryptsetup luksFormat failed"
		printf '%s' "$LUKS_PASSWORD" |
			cryptsetup open --key-file - "$ROOT_PART" "$LUKS_NAME" ||
			die "cryptsetup open failed"
		KAWORI_LUKS_OPEN=1
		LUKS_UUID="$(cryptsetup luksUUID "$ROOT_PART")"
		[ -n "$LUKS_UUID" ] || die "could not read LUKS UUID"
		ROOT_DEV="/dev/mapper/$LUKS_NAME"
	else
		wipefs -a "$ROOT_PART" >/dev/null 2>&1 || true
		ROOT_DEV="$ROOT_PART"
	fi

	make_root_filesystem "$ROOT_DEV"
	ROOT_UUID="$(blkid -s UUID -o value "$ROOT_DEV")"
	[ -n "$ROOT_UUID" ] || die "could not read root UUID"

	if is_uefi; then
		ESP_UUID="$(blkid -s UUID -o value "$ESP_PART")"
		[ -n "$ESP_UUID" ] || die "could not read ESP UUID"
	fi
}

disk_mount() {
	log "Mounting target at $KAWORI_TARGET"
	mkdir -p "$KAWORI_TARGET"
	mount "$ROOT_DEV" "$KAWORI_TARGET"
	KAWORI_TARGET_MOUNTED=1

	if [ -n "${BOOT_PART:-}" ]; then
		mkdir -p "$KAWORI_TARGET/boot"
		mount "$BOOT_PART" "$KAWORI_TARGET/boot"
	fi
	if is_uefi; then
		mkdir -p "$KAWORI_TARGET/boot/efi"
		# Without an explicit type, mount probes with libblkid and asks the
		# kernel to try registered filesystems. vfat is a module on the live
		# image, so that probe can end on squashfs and report a misleading
		# "Can't find a SQUASHFS superblock" error.
		modprobe vfat 2>/dev/null || true
		mount -t vfat "$ESP_PART" "$KAWORI_TARGET/boot/efi"
	fi

	mkdir -p "$KAWORI_TARGET"/{dev,proc,sys,run,tmp} \
		"$KAWORI_TARGET"/{etc/pacman.d,var/lib/pacman,var/cache/pacman/pkg} \
		"$KAWORI_TARGET"/{var/db/kawori/repo,usr/share/kawori}
	chmod 1777 "$KAWORI_TARGET/tmp"
	create_swapfile "$KAWORI_TARGET"
}

disk_umount() {
	local status=0
	if [ "${KAWORI_TARGET_MOUNTED:-0}" -eq 1 ]; then
		if mountpoint -q "$KAWORI_TARGET" 2>/dev/null; then
			if umount -R "$KAWORI_TARGET" 2>/dev/null; then
				KAWORI_TARGET_MOUNTED=0
			else
				warn "could not unmount the target at $KAWORI_TARGET"
				status=1
			fi
		else
			KAWORI_TARGET_MOUNTED=0
		fi
	fi
	if [ "${KAWORI_LUKS_OPEN:-0}" -eq 1 ]; then
		if [ -e "/dev/mapper/$LUKS_NAME" ]; then
			if cryptsetup close "$LUKS_NAME" 2>/dev/null; then
				KAWORI_LUKS_OPEN=0
			else
				warn "could not close LUKS mapping $LUKS_NAME"
				status=1
			fi
		else
			KAWORI_LUKS_OPEN=0
		fi
	fi
	return "$status"
}
