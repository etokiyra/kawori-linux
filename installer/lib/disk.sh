# Disk backend for kawori-install.
if [ -n "${KAWORI_DISK_SH:-}" ]; then
	return 0
fi
KAWORI_DISK_SH=1

plan_disk() {
	local disk="$1" size
	size="$(lsblk -dno SIZE "$disk")"

	printf '\n  Layout on %s (%s):\n' "$disk" "$size"
	if is_uefi; then
		printf '    p1  512M  EFI System Partition (FAT32)  -> /boot/efi\n'
		printf '    p2  rest  Linux filesystem (ext4)       -> /\n'
	else
		printf '    p1    1M  BIOS boot partition\n'
		printf '    p2  rest  Linux filesystem (ext4)       -> /\n'
	fi
	printf '    swapfile  %s  /swapfile\n\n' "${KAWORI_SWAP_SIZE:-4G}"
}

installer_preflight() {
	[ "$(id -u)" -eq 0 ] || die "run the installer as root (sudo kawori-install ...)"
	require_cmd sgdisk
	require_cmd wipefs
	require_cmd mkfs.fat
	require_cmd mkfs.ext4
	require_cmd blkid
	require_cmd mount
	require_cmd umount
	require_cmd mountpoint
	require_cmd chroot
	require_cmd xbps-install
	require_cmd xbps-query
	require_cmd fallocate
	require_cmd mkswap
	require_cmd udevadm

	[ -b "$TARGET_DISK" ] || die "not a block device: $TARGET_DISK"
	[ "$KAWORI_TARGET" != "/" ] || die "refusing to install over the running root"
	[ -d "$KAWORI_TARGET" ] || die "target mountpoint does not exist: $KAWORI_TARGET"

	if is_mounted "$TARGET_DISK"; then
		die "$TARGET_DISK or one of its partitions is mounted"
	fi
	if is_root_disk "$TARGET_DISK"; then
		die "$TARGET_DISK contains the running root filesystem"
	fi

	if mountpoint -q "$KAWORI_TARGET"; then
		warn "$KAWORI_TARGET is already mounted; unmounting it"
		umount -R "$KAWORI_TARGET" || die "could not unmount $KAWORI_TARGET"
	fi

	[ -d "${KAWORI_LIVE_REPO:-/var/db/kawori/repo}" ] ||
		die "Kawori local repo not found at ${KAWORI_LIVE_REPO:-/var/db/kawori/repo}"

	if ! xbps-query -r / -R --repository="${KAWORI_LIVE_REPO:-/var/db/kawori/repo}" \
		-S "kawori-desktop-$PROFILE" >/dev/null 2>&1; then
		die "profile package kawori-desktop-$PROFILE is not in the local repo (build it first)"
	fi

	# The installer still needs Void's binary packages for the desktop/base
	# profile.  Fail before erasing the disk if the network is not up.
	if command -v nm-online >/dev/null 2>&1; then
		nm-online -q -t 20 >/dev/null 2>&1 ||
			die "no network connection; connect with nmcli and retry"
	fi

	local bytes
	bytes="$(lsblk -bno SIZE "$TARGET_DISK" | head -1)"
	if [ -n "$bytes" ] && [ "$bytes" -lt $((8 * 1024 * 1024 * 1024)) ]; then
		warn "target is smaller than 8 GiB; the install may not fit"
	fi
}

disk_partition() {
	log "Partitioning $TARGET_DISK (GPT)"
	wipefs -a "$TARGET_DISK" >/dev/null 2>&1 || true
	sgdisk --zap-all "$TARGET_DISK" >/dev/null

	if is_uefi; then
		sgdisk -n 1:0:+512M -t 1:ef00 -c 1:KAWORI_ESP "$TARGET_DISK" >/dev/null
		sgdisk -n 2:0:0 -t 2:8300 -c 2:KAWORI_ROOT "$TARGET_DISK" >/dev/null
		ESP_PART="$(part_path "$TARGET_DISK" 1)"
	else
		sgdisk -n 1:0:+1M -t 1:ef02 -c 1:KAWORI_BIOS "$TARGET_DISK" >/dev/null
		sgdisk -n 2:0:0 -t 2:8300 -c 2:KAWORI_ROOT "$TARGET_DISK" >/dev/null
		ESP_PART=""
	fi
	ROOT_PART="$(part_path "$TARGET_DISK" 2)"

	partprobe "$TARGET_DISK" >/dev/null 2>&1 || true
	udevadm settle >/dev/null 2>&1 || sleep 2

	[ -b "$ROOT_PART" ] || die "root partition did not appear: $ROOT_PART"
	if is_uefi; then
		[ -b "$ESP_PART" ] || die "ESP did not appear: $ESP_PART"
	fi
}

disk_format() {
	log "Formatting filesystems"
	if is_uefi; then
		mkfs.fat -F32 -n KAWORI_ESP "$ESP_PART" >/dev/null
	fi
	mkfs.ext4 -F -L KAWORI_ROOT "$ROOT_PART" >/dev/null

	ROOT_UUID="$(blkid -s UUID -o value "$ROOT_PART")"
	[ -n "$ROOT_UUID" ] || die "could not read root UUID"
	if is_uefi; then
		ESP_UUID="$(blkid -s UUID -o value "$ESP_PART")"
		[ -n "$ESP_UUID" ] || die "could not read ESP UUID"
	fi
}

disk_mount() {
	log "Mounting target at $KAWORI_TARGET"
	mkdir -p "$KAWORI_TARGET"
	mount "$ROOT_PART" "$KAWORI_TARGET"

	if is_uefi; then
		mkdir -p "$KAWORI_TARGET/boot/efi"
		mount "$ESP_PART" "$KAWORI_TARGET/boot/efi"
	fi

	mkdir -p "$KAWORI_TARGET"/{dev,proc,sys,run,etc/xbps.d,var/db/xbps/keys,var/db/kawori/repo}

	local swap_size="${KAWORI_SWAP_SIZE:-4G}"
	log "Creating $swap_size swapfile"
	if ! fallocate -l "$swap_size" "$KAWORI_TARGET/swapfile" 2>/dev/null; then
		local count
		case "$swap_size" in
			*G) count=$(( ${swap_size%G} * 1024 )) ;;
			*M) count=${swap_size%M} ;;
			*) die "KAWORI_SWAP_SIZE must be like 2G or 4096M" ;;
		esac
		dd if=/dev/zero of="$KAWORI_TARGET/swapfile" bs=1M count="$count" status=progress
	fi
	chmod 600 "$KAWORI_TARGET/swapfile"
	mkswap "$KAWORI_TARGET/swapfile" >/dev/null
}

disk_umount() {
	if mountpoint -q "$KAWORI_TARGET" 2>/dev/null; then
		umount -R "$KAWORI_TARGET" 2>/dev/null || true
	fi
}
