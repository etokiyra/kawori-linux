# Target-system configuration backend for kawori-install.
if [ -n "${KAWORI_SYSTEM_SH:-}" ]; then
	return 0
fi
KAWORI_SYSTEM_SH=1

configure_system() {
	die "configure_system() is not implemented yet (hostname/timezone/locale/user/services)"
}

install_bootloader() {
	die "install_bootloader() is not implemented yet (GRUB UEFI/BIOS)"
}
