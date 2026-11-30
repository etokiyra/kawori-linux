# Disk backend for kawori-install.  Destructive functions are stubs for now.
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
	printf '    swapfile  4G  /swapfile (created after install)\n\n'
}

installer_preflight() {
	require_cmd sgdisk
	require_cmd mkfs.fat
	require_cmd mkfs.ext4
	require_cmd mount
	require_cmd umount
	require_cmd chroot
	require_cmd xbps-install

	[ -d "$KAWORI_TARGET" ] || die "target mountpoint does not exist: $KAWORI_TARGET"
	die "installer backend not implemented yet: refusing to partition ${TARGET_DISK}"
}

disk_partition() {
	die "disk_partition() is not implemented yet"
}

disk_format() {
	die "disk_format() is not implemented yet"
}

disk_mount() {
	die "disk_mount() is not implemented yet"
}

disk_umount() {
	:
}
