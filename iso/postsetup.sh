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

# mklive installs with xbps-install -U (unpack-only) and then reconfigures.
# Some INSTALL hooks/triggers run before coreutils/shadow are available, so
# branding is not applied and system accounts are skipped.  Reconfigure once
# more now that every package is unpacked and every tool is present.
log "reconfiguring packages with the full tool set"
"${CHROOT_ENV[@]}" chroot "$ROOTFS" xbps-reconfigure -a ||
	log "warning: xbps-reconfigure -a failed; applying critical defaults manually"

# Belt and braces: apply Kawori branding/config directly.  The package hooks
# should have done this, but a live ISO must not depend on trigger ordering.
apply_file() {
	local src="$1" dst="$2" mode="$3"
	[ -f "$ROOTFS/$src" ] || return 0
	install -Dm"$mode" "$ROOTFS/$src" "$ROOTFS/$dst"
}

log "applying Kawori branding and OpenRC defaults"
apply_file usr/share/kawori/os-release usr/lib/os-release 644
ln -sf ../usr/lib/os-release "$ROOTFS/etc/os-release"
apply_file usr/share/kawori/issue etc/issue 644
apply_file usr/share/kawori/motd etc/motd 644
apply_file usr/share/kawori/config/rc.conf etc/rc.conf 644
apply_file usr/share/kawori/config/conf.d/keymaps etc/conf.d/keymaps 644
apply_file usr/share/kawori/config/conf.d/hostname etc/conf.d/hostname 644
apply_file usr/share/kawori/config/conf.d/hwclock etc/conf.d/hwclock 644

log "adding the live login and installer notes"
cat >> "$ROOTFS/etc/issue" <<'EOF'

Log in as: root
Password:  kawori
EOF
{
	echo
	printf '\033[1;33mYou can run "kawori-install" to install Kawori.\033[0m\n'
} >> "$ROOTFS/etc/motd"

ensure_group() {
	local group="$1" gid="${2:-}"
	"${CHROOT_ENV[@]}" chroot "$ROOTFS" getent group "$group" >/dev/null 2>&1 && return 0
	"${CHROOT_ENV[@]}" chroot "$ROOTFS" groupadd -r ${gid:+-g "$gid"} "$group" ||
		log "warning: could not create group $group"
}

ensure_user() {
	local user="$1" group="$2" home="$3" gid="${4:-}"
	"${CHROOT_ENV[@]}" chroot "$ROOTFS" getent passwd "$user" >/dev/null 2>&1 && return 0
	ensure_group "$group" "$gid"
	"${CHROOT_ENV[@]}" chroot "$ROOTFS" useradd -r ${gid:+-u "$gid"} \
		-g "$group" -d "$home" -s /bin/false -c "$user" "$user" ||
		log "warning: could not create user $user"
}

# D-Bus is the critical one: without its account, every desktop service fails.
log "ensuring core system accounts"
ensure_group uucp
ensure_group dbus 22
ensure_user dbus dbus /var/empty 22
ensure_group bluetooth
ensure_group polkitd
ensure_user polkitd polkitd /var/lib/polkit-1
ensure_group _seatd
ensure_group chrony
ensure_user chrony chrony /var/lib/chrony
if [ -x "$ROOTFS/usr/bin/lightdm" ]; then
	ensure_group lightdm
	ensure_user lightdm lightdm /var/lib/lightdm
fi
if [ -x "$ROOTFS/usr/bin/sddm" ]; then
	ensure_group sddm
	ensure_user sddm sddm /var/lib/sddm
fi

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
if [ -e "$ROOTFS/usr/bin/spice-vdagentd" ]; then
	enable_service spice-vdagentd default
fi
for tty in 1 2 3 4 5 6; do
	enable_service "agetty.tty${tty}" default
done

# QEMU and some RTC-less devices make hwclock wait ~50 seconds for an RTC
# interrupt.  The kernel already reads the RTC at boot; skip the service on
# the live image.  Installed systems can keep it enabled.
log "disabling hwclock for the live image"
"${CHROOT_ENV[@]}" chroot "$ROOTFS" rc-update del hwclock boot >/dev/null 2>&1 ||
	log "hwclock was not in the boot runlevel"

log "checking OpenRC service coverage"
for svc in "$ROOTFS"/etc/sv/*; do
	[ -d "$svc" ] || continue
	name="${svc##*/}"
	case "$name" in
		alsa|udevd|wpa_supplicant|iptables|ip6tables)
			continue
			;;
	esac
	[ -e "$ROOTFS/etc/init.d/$name" ] ||
		log "warning: no OpenRC unit for service $name"
done

log "removing leftover runit dirs again (package post-install may recreate them)"
rm -rf "$ROOTFS/etc/runit" "$ROOTFS/etc/sv" "$ROOTFS/var/service"

log "writing live marker"
cat > "$ROOTFS/etc/kawori-live" <<'EOF'
Kawori Linux live environment
EOF

log "postsetup complete"
