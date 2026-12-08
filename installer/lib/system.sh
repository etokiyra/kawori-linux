# shellcheck shell=bash
# Target-system configuration backend for kawori-install.
if [ -n "${KAWORI_SYSTEM_SH:-}" ]; then
	return 0
fi
KAWORI_SYSTEM_SH=1

target_chroot() {
	chroot "$KAWORI_TARGET" "$@"
}

enable_service() {
	local svc="$1" runlevel="$2"
	if [ ! -e "$KAWORI_TARGET/etc/init.d/$svc" ]; then
		warn "service $svc is not installed; skipping"
		return 0
	fi
	target_chroot rc-update add "$svc" "$runlevel" >/dev/null ||
		warn "could not enable $svc in $runlevel"
}

ensure_target_group() {
	local group="$1"
	target_chroot getent group "$group" >/dev/null 2>&1 && return 0
	target_chroot groupadd -r "$group" 2>/dev/null || true
}

ensure_target_user() {
	local user="$1" group="$2" home="$3" uid="${4:-}"
	target_chroot getent passwd "$user" >/dev/null 2>&1 && return 0
	ensure_target_group "$group"
	target_chroot useradd -r ${uid:+-u "$uid"} -g "$group" \
		-d "$home" -s /bin/false -c "$user" "$user" 2>/dev/null || true
}

set_target_password() {
	local user="$1" password="$2" hash
	# Void builds shadow with PAM.  Its /etc/pam.d/chpasswd password stack
	# uses pam_permit, so plain `chpasswd` returns success without touching
	# /etc/shadow.  -c SHA512 selects shadow's direct path and is also what
	# the live image's adduser hook uses.
	printf '%s:%s\n' "$user" "$password" | target_chroot chpasswd -c SHA512 ||
		die "could not set the password for $user"

	hash="$(target_chroot getent shadow "$user" 2>/dev/null | cut -d: -f2)"
	case "$hash" in
		'$6$'*) ;;
		*) die "password for $user was not stored in /etc/shadow" ;;
	esac
}

write_fstab() {
	log "Writing /etc/fstab"
	{
		printf 'UUID=%s / %s defaults,noatime 0 1\n' "$ROOT_UUID" "$FILESYSTEM"
		if [ -n "${BOOT_PART:-}" ]; then
			printf 'UUID=%s /boot ext4 defaults,noatime 0 2\n' "$BOOT_UUID"
		fi
		if [ -n "${ESP_UUID:-}" ]; then
			printf 'UUID=%s /boot/efi vfat umask=0077 0 2\n' "$ESP_UUID"
		fi
		printf '/swapfile none swap defaults 0 0\n'
	} > "$KAWORI_TARGET/etc/fstab"
}

write_crypttab() {
	: > "$KAWORI_TARGET/etc/crypttab"
	if [ "${USE_LUKS:-0}" -eq 1 ]; then
		log "Writing /etc/crypttab"
		printf '%s UUID=%s none luks\n' "$LUKS_NAME" "$LUKS_UUID" \
			> "$KAWORI_TARGET/etc/crypttab"
	fi
	chmod 644 "$KAWORI_TARGET/etc/crypttab"
}

configure_system() {
	log "Mounting pseudo-filesystems for chroot"
	mount_pseudo "$KAWORI_TARGET"

	log "Re-applying Kawori branding and OpenRC defaults"
	for pkg in kawori-branding kawori-base; do
		target_chroot xbps-reconfigure -f "$pkg" >/dev/null ||
			warn "could not re-run $pkg hooks"
	done

	# Do not depend solely on INSTALL-hook ordering: apply the important
	# defaults explicitly as well.
	if [ -f "$KAWORI_TARGET/usr/share/kawori/os-release" ]; then
		install -Dm644 "$KAWORI_TARGET/usr/share/kawori/os-release" \
			"$KAWORI_TARGET/usr/lib/os-release"
		ln -sf ../usr/lib/os-release "$KAWORI_TARGET/etc/os-release"
		install -Dm644 "$KAWORI_TARGET/usr/share/kawori/issue" \
			"$KAWORI_TARGET/etc/issue"
		install -Dm644 "$KAWORI_TARGET/usr/share/kawori/motd" \
			"$KAWORI_TARGET/etc/motd"
	fi
	if [ -f "$KAWORI_TARGET/usr/share/kawori/config/rc.conf" ]; then
		install -Dm644 "$KAWORI_TARGET/usr/share/kawori/config/rc.conf" \
			"$KAWORI_TARGET/etc/rc.conf"
		install -Dm644 "$KAWORI_TARGET/usr/share/kawori/config/conf.d/keymaps" \
			"$KAWORI_TARGET/etc/conf.d/keymaps"
		install -Dm644 "$KAWORI_TARGET/usr/share/kawori/config/conf.d/hostname" \
			"$KAWORI_TARGET/etc/conf.d/hostname"
		install -Dm644 "$KAWORI_TARGET/usr/share/kawori/config/conf.d/hwclock" \
			"$KAWORI_TARGET/etc/conf.d/hwclock"
	fi

	write_fstab
	write_crypttab

	log "Configuring hostname, locale, timezone and keymap"
	printf '%s\n' "$HOSTNAME" > "$KAWORI_TARGET/etc/hostname"
	cat > "$KAWORI_TARGET/etc/hosts" <<EOF
127.0.0.1 localhost
::1 localhost
127.0.1.1 ${HOSTNAME}.localdomain ${HOSTNAME}
EOF

	if [ ! -e "$KAWORI_TARGET/usr/share/zoneinfo/$TIMEZONE" ]; then
		die "unknown timezone: $TIMEZONE"
	fi
	ln -sf "/usr/share/zoneinfo/$TIMEZONE" "$KAWORI_TARGET/etc/localtime"

	cat > "$KAWORI_TARGET/etc/locale.conf" <<EOF
LANG=$LOCALE
LC_COLLATE=C
EOF

	cat > "$KAWORI_TARGET/etc/conf.d/keymaps" <<EOF
keymap="$KEYMAP"
windowkeys="YES"
extended_keymaps=""
dumpkeys_charset=""
fix_euro="NO"
EOF
	printf 'KEYMAP=%s\n' "$KEYMAP" > "$KAWORI_TARGET/etc/vconsole.conf"

	if [ -f "$KAWORI_TARGET/etc/default/libc-locales" ]; then
		sed -i "s|^#[[:space:]]*\(${LOCALE}[[:space:]].*\)$|\1|" \
			"$KAWORI_TARGET/etc/default/libc-locales" || true
		target_chroot xbps-reconfigure -f glibc-locales >/dev/null ||
			warn "glibc-locales reconfigure failed"
	fi

	if [ -f /etc/resolv.conf ]; then
		cp -L /etc/resolv.conf "$KAWORI_TARGET/etc/resolv.conf"
	fi

	target_chroot dbus-uuidgen --ensure=/etc/machine-id >/dev/null 2>&1 || true
	if [ ! -s "$KAWORI_TARGET/etc/machine-id" ]; then
		head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n' \
			> "$KAWORI_TARGET/etc/machine-id"
	fi

	log "Creating system accounts"
	for group in uucp dbus bluetooth polkitd _seatd _greeter chrony; do
		ensure_target_group "$group"
	done
	ensure_target_user dbus dbus /var/empty 22
	ensure_target_user polkitd polkitd /var/lib/polkit-1
	ensure_target_user _greeter _greeter /var/lib/_greeter
	ensure_target_user chrony chrony /var/lib/chrony

	log "Creating user $USERNAME"
	for group in wheel audio video input network bluetooth _seatd; do
		ensure_target_group "$group"
	done
	if ! target_chroot id "$USERNAME" >/dev/null 2>&1; then
		target_chroot useradd -m \
			-G wheel,audio,video,input,network,bluetooth,_seatd \
			-s /bin/bash -c "$USERNAME" "$USERNAME" ||
			die "could not create user $USERNAME"
	fi

	[ -n "${USER_PASSWORD:-}" ] || die "missing user password"
	set_target_password "$USERNAME" "$USER_PASSWORD"

	if [ -z "${ROOT_PASSWORD:-}" ]; then
		target_chroot passwd -l root >/dev/null
	else
		set_target_password root "$ROOT_PASSWORD"
	fi

	mkdir -p "$KAWORI_TARGET/etc/sudoers.d"
	printf '%%wheel ALL=(ALL:ALL) ALL\n' > "$KAWORI_TARGET/etc/sudoers.d/10-wheel"
	chmod 440 "$KAWORI_TARGET/etc/sudoers.d/10-wheel"

	log "Enabling OpenRC services"
	enable_service udev sysinit
	enable_service udev-trigger sysinit
	enable_service udev-settle sysinit
	if grep -q hypervisor /proc/cpuinfo 2>/dev/null; then
		warn "VM detected: leaving hwclock disabled on the target"
		target_chroot rc-update del hwclock boot >/dev/null 2>&1 || true
	else
		enable_service hwclock boot
	fi
	for svc in dbus elogind NetworkManager acpid cronie chronyd; do
		enable_service "$svc" default
	done
	if [ "${ENABLE_BLUETOOTH:-1}" -eq 1 ]; then
		enable_service bluetoothd default
	else
		warn "Bluetooth is installed but its service is disabled"
	fi

	if [ "${ENABLE_VM_GUEST:-0}" -eq 1 ]; then
		enable_service spice-vdagentd default
	fi

	# Audio is a user-session service.  The marker is consumed by
	# kawori-session, and removing the autostart links covers desktops that
	# would otherwise launch PipeWire through XDG autostart.
	if [ "${ENABLE_AUDIO:-1}" -eq 1 ]; then
		rm -f "$KAWORI_TARGET/etc/kawori/no-audio"
	else
		mkdir -p "$KAWORI_TARGET/etc/kawori"
		: > "$KAWORI_TARGET/etc/kawori/no-audio"
		rm -f "$KAWORI_TARGET/etc/xdg/autostart/pipewire.desktop" \
			"$KAWORI_TARGET/etc/xdg/autostart/wireplumber.desktop"
		warn "PipeWire is installed but disabled for user sessions"
	fi
	for tty in 1 2 3 4 5 6; do
		enable_service "agetty.tty${tty}" default
	done

	log "Configuring the graphical session"
	case "$PROFILE" in
		plasma)
			enable_service sddm default
			;;
		niri|hyprland|dwl)
			enable_service greetd default
			enable_service seatd default
			mkdir -p "$KAWORI_TARGET/etc/greetd"
			case "$PROFILE" in
				niri) wm="kawori-niri" ;;
				hyprland) wm="kawori-hyprland" ;;
				dwl) wm="kawori-dwl" ;;
			esac
			# greetd owns its own VT.  Keep tty1 as a recovery getty, but
			# remove agetty from tty2 so it cannot steal input from tuigreet.
			target_chroot rc-update del agetty.tty2 default >/dev/null 2>&1 || true
			cat > "$KAWORI_TARGET/etc/greetd/config.toml" <<EOF
[terminal]
vt = 2

[default_session]
command = "tuigreet --time --remember --cmd 'kawori-session $wm'"
user = "_greeter"
EOF
			;;
		dwm)
			enable_service lightdm default
			mkdir -p "$KAWORI_TARGET/etc/lightdm/lightdm.conf.d"
			cat > "$KAWORI_TARGET/etc/lightdm/lightdm.conf.d/10-kawori.conf" <<'EOF'
[Seat:*]
user-session=dwm
EOF
			;;
		*)
			enable_service lightdm default
			;;
	esac

	case "$PROFILE" in
		xfce|cinnamon|mate|lxqt)
			mkdir -p "$KAWORI_TARGET/etc/lightdm/lightdm.conf.d"
			cat > "$KAWORI_TARGET/etc/lightdm/lightdm.conf.d/10-kawori.conf" <<EOF
[Seat:*]
user-session=$PROFILE
EOF
			;;
	esac

	check_service_coverage

	log "Removing runit leftovers from Void packages"
	rm -rf "$KAWORI_TARGET/etc/runit" "$KAWORI_TARGET/etc/sv" "$KAWORI_TARGET/var/service"

	# Keep the installer's log in the target for post-install debugging.
	if [ -f /tmp/kawori-install.log ]; then
		cp -f /tmp/kawori-install.log "$KAWORI_TARGET/var/log/kawori-install.log" 2>/dev/null || true
	fi
}

check_service_coverage() {
	local svc name
	for svc in "$KAWORI_TARGET"/etc/sv/*; do
		[ -d "$svc" ] || continue
		name="${svc##*/}"
		case "$name" in
			alsa|udevd|wpa_supplicant|iptables|ip6tables)
				continue
				;;
		esac
		[ -e "$KAWORI_TARGET/etc/init.d/$name" ] ||
			warn "no OpenRC unit for service $name"
	done
}

install_bootloader() {
	local kver grub_disk existing
	kver="$(ls "$KAWORI_TARGET/usr/lib/modules" 2>/dev/null | sort -V | tail -1)"
	[ -n "$kver" ] || die "no kernel modules found in the target"
	[ -f "$KAWORI_TARGET/boot/vmlinuz-$kver" ] ||
		die "kernel image not found: /boot/vmlinuz-$kver"

	if is_uefi && ! mountpoint -q "$KAWORI_TARGET/boot/efi"; then
		die "ESP is not mounted at $KAWORI_TARGET/boot/efi"
	fi

	log "Generating initramfs for $kver"
	local -a dracut_args=(--force --omit systemd)
	if [ "${USE_LUKS:-0}" -eq 1 ]; then
		dracut_args+=(--add crypt)
	fi
	target_chroot dracut "${dracut_args[@]}" \
		"/boot/initramfs-$kver.img" "$kver" ||
		die "dracut failed"

	log "Installing GRUB"
	grub_disk="${GRUB_DISK:-$TARGET_DISK}"
	if [ -f "$KAWORI_TARGET/etc/default/grub" ]; then
		sed -i 's|^GRUB_DISTRIBUTOR=.*|GRUB_DISTRIBUTOR="Kawori"|' \
			"$KAWORI_TARGET/etc/default/grub" || true
		if [ "${USE_LUKS:-0}" -eq 1 ]; then
			existing="$(sed -n 's/^GRUB_CMDLINE_LINUX="\(.*\)"/\1/p' \
				"$KAWORI_TARGET/etc/default/grub" | tail -1)"
			case " $existing " in
				*" rd.luks.name=$LUKS_UUID=$LUKS_NAME "*) ;;
				*) existing="${existing:+$existing }rd.luks.name=$LUKS_UUID=$LUKS_NAME" ;;
			esac
			if grep -q '^GRUB_CMDLINE_LINUX=' "$KAWORI_TARGET/etc/default/grub"; then
				sed -i "s|^GRUB_CMDLINE_LINUX=.*|GRUB_CMDLINE_LINUX=\"$existing\"|" \
					"$KAWORI_TARGET/etc/default/grub"
			else
				printf 'GRUB_CMDLINE_LINUX="%s"\n' "$existing" \
					>> "$KAWORI_TARGET/etc/default/grub"
			fi
		fi
	fi
	if [ -f "$KAWORI_TARGET/usr/share/kawori/boot/splash.png" ] &&
		[ -f "$KAWORI_TARGET/etc/default/grub" ]; then
		log "Installing the Kawori GRUB background"
		mkdir -p "$KAWORI_TARGET/boot/grub"
		cp -f "$KAWORI_TARGET/usr/share/kawori/boot/splash.png" \
			"$KAWORI_TARGET/boot/grub/kawori-splash.png"
		set_grub_var() {
			local key="$1" value="$2" file="$KAWORI_TARGET/etc/default/grub"
			if grep -q "^${key}=" "$file"; then
				sed -i "s|^${key}=.*|${key}=\"${value}\"|" "$file"
			else
				printf '%s="%s"\n' "$key" "$value" >> "$file"
			fi
		}
		set_grub_var GRUB_BACKGROUND /boot/grub/kawori-splash.png
		set_grub_var GRUB_COLOR_NORMAL white/black
		set_grub_var GRUB_COLOR_HIGHLIGHT black/white
	fi
	if is_uefi; then
		target_chroot grub-install --target=x86_64-efi \
			--efi-directory=/boot/efi --bootloader-id=Kawori --recheck ||
			die "grub-install (UEFI) failed"
	else
		[ -b "$grub_disk" ] || die "invalid GRUB disk: $grub_disk"
		target_chroot grub-install --target=i386-pc --recheck "$grub_disk" ||
			die "grub-install (BIOS) failed"
	fi
	target_chroot grub-mkconfig -o /boot/grub/grub.cfg ||
		die "grub-mkconfig failed"

	[ -f "$KAWORI_TARGET/boot/grub/grub.cfg" ] ||
		die "GRUB config was not created"
}
