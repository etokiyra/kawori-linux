#!/usr/bin/env bash
# Runs inside the mklive rootfs, before the initramfs is generated.
# $1 is the rootfs path.  Host is the build machine (Artix in the reference).
set -eu

ROOTFS="${1:?missing rootfs path}"
CHROOT_ENV=(env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin)

log() { printf '  [postsetup] %s\n' "$*"; }

log "removing runit leftovers"
rm -rf "$ROOTFS/etc/runit" "$ROOTFS/etc/sv" "$ROOTFS/var/service"

for pkg in runit-void runit; do
	if "${CHROOT_ENV[@]}" chroot "$ROOTFS" xbps-query "$pkg" >/dev/null 2>&1; then
		log "removing package $pkg"
		"${CHROOT_ENV[@]}" chroot "$ROOTFS" xbps-remove -Ry "$pkg" || true
	fi
done

log "setting live hostname"
echo "kawori-live" > "$ROOTFS/etc/hostname"

enable_service() {
	local svc="$1" runlevel="$2"
	if [ -e "$ROOTFS/etc/init.d/$svc" ]; then
		"${CHROOT_ENV[@]}" chroot "$ROOTFS" rc-update add "$svc" "$runlevel" >/dev/null 2>&1 ||
			log "could not enable $svc in $runlevel"
	else
		log "service $svc not installed; skipping"
	fi
}

# sysinit: OpenRC already seeds cgroups/devfs/dmesg/sysfs; add udev.
enable_service udev sysinit
enable_service udev-trigger sysinit

# default: system bus, logind, networking, Bluetooth, gettys, cron/ACPI.
for svc in dbus elogind NetworkManager bluetoothd acpid cronie chronyd; do
	enable_service "$svc" default
done
for tty in 1 2 3 4 5 6; do
	enable_service "agetty.tty${tty}" default
done

log "removing leftover runit dirs again (package post-install may recreate them)"
rm -rf "$ROOTFS/etc/runit" "$ROOTFS/etc/sv" "$ROOTFS/var/service"

log "writing live marker"
cat > "$ROOTFS/etc/kawori-live" <<'EOF'
Kawori Linux live environment
EOF

log "postsetup complete"
