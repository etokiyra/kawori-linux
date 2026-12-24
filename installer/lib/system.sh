# shellcheck shell=bash
# Target-system configuration backend for kawori-install (Artix/OpenRC).
if [ -n "${KAWORI_SYSTEM_SH:-}" ]; then
	return 0
fi
KAWORI_SYSTEM_SH=1

# Remember whether configure_system copied the live resolver into the target
# so the original file (if any) can be restored at the end.
KAWORI_RESOLV_CONF_COPIED=0
KAWORI_RESOLV_CONF_SUM=""
KAWORI_RESOLV_BACKUP=""
KAWORI_RESOLV_LINK=""

target_chroot() {
	chroot "$KAWORI_TARGET" "$@"
}

# Run a command as the target user with a predictable session environment.
# Pseudo-filesystems must already be mounted.
target_run_user() {
	local user="$1"
	shift
	local -a sudo_env=()
	if [ -n "${SUDO_ASKPASS:-}" ]; then
		sudo_env=(SUDO_ASKPASS="$SUDO_ASKPASS" SUDO_ASKPASS_REQUIRE="${SUDO_ASKPASS_REQUIRE:-force}")
	fi
	target_chroot runuser -u "$user" -- env \
		USER="$user" LOGNAME="$user" \
		HOME="/home/$user" \
		XDG_CONFIG_HOME="/home/$user/.config" \
		XDG_CACHE_HOME="/home/$user/.cache" \
		XDG_DATA_HOME="/home/$user/.local/share" \
		XDG_STATE_HOME="/home/$user/.local/state" \
		XDG_RUNTIME_DIR="/tmp" \
		PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
		"${sudo_env[@]}" "$@"
}

enable_service() {
	local svc="$1" runlevel="$2"
	if [ ! -e "$KAWORI_TARGET/etc/init.d/$svc" ]; then
		die "required service $svc is not installed"
	fi
	target_chroot rc-update add "$svc" "$runlevel" >/dev/null 2>&1 ||
		die "could not enable required service $svc in $runlevel"
}

disable_service() {
	local svc="$1" runlevel="$2"
	target_chroot rc-update del "$svc" "$runlevel" >/dev/null 2>&1 || true
}

ensure_target_group() {
	local group="$1"
	target_chroot getent group "$group" >/dev/null 2>&1 && return 0
	target_chroot groupadd -r "$group" 2>/dev/null ||
		die "could not create required group $group"
}

ensure_target_user() {
	local user="$1" group="$2" home="$3" uid="${4:-}"
	target_chroot getent passwd "$user" >/dev/null 2>&1 && return 0
	ensure_target_group "$group"
	target_chroot useradd -r ${uid:+-u "$uid"} -g "$group" \
		-d "$home" -s /bin/false -c "$user" "$user" 2>/dev/null ||
		die "could not create required system user $user"
}

set_target_password() {
	local user="$1" password="$2" hash
	printf '%s:%s\n' "$user" "$password" | target_chroot chpasswd ||
		die "could not set the password for $user"

	hash="$(target_chroot getent shadow "$user" 2>/dev/null | cut -d: -f2)"
	case "$hash" in
		''|'!'*|'*'*) die "password for $user was not stored in /etc/shadow" ;;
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

	log "Applying Kawori branding"
	target_chroot /usr/bin/kawori-apply-branding >/dev/null 2>&1 ||
		warn "could not apply Kawori branding"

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

	cat > "$KAWORI_TARGET/etc/vconsole.conf" <<EOF
KEYMAP=$KEYMAP
EOF
	cat > "$KAWORI_TARGET/etc/conf.d/keymaps" <<EOF
keymap="$KEYMAP"
windowkeys="YES"
extended_keymaps=""
dumpkeys_charset=""
fix_euro="NO"
EOF

	if [ -f "$KAWORI_TARGET/etc/locale.gen" ]; then
		sed -i "s|^#[[:space:]]*\(${LOCALE}[[:space:]].*\)$|\1|" \
			"$KAWORI_TARGET/etc/locale.gen" || true
		target_chroot locale-gen >/dev/null 2>&1 ||
			warn "locale-gen failed"
	fi

	if [ -f /etc/resolv.conf ]; then
		resolv="$KAWORI_TARGET/etc/resolv.conf"
		if [ -L "$resolv" ]; then
			KAWORI_RESOLV_LINK="$(readlink "$resolv")"
		elif [ -f "$resolv" ]; then
			KAWORI_RESOLV_BACKUP="$(mktemp)"
			cp -a "$resolv" "$KAWORI_RESOLV_BACKUP"
		fi
		# Replace rather than write through a symlink: the link target may
		# not exist inside the chroot.
		rm -f "$resolv"
		cp -L /etc/resolv.conf "$resolv"
		KAWORI_RESOLV_CONF_COPIED=1
		KAWORI_RESOLV_CONF_SUM="$(md5sum "$resolv" | awk '{print $1}')"
	fi

	target_chroot dbus-uuidgen --ensure=/etc/machine-id >/dev/null 2>&1 || true
	if [ ! -s "$KAWORI_TARGET/etc/machine-id" ]; then
		head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n' \
			> "$KAWORI_TARGET/etc/machine-id"
	fi

	log "Creating system accounts"
	for group in uucp dbus bluetooth polkitd chrony; do
		ensure_target_group "$group"
	done
	ensure_target_user dbus dbus /var/empty 22
	ensure_target_user polkitd polkitd /var/lib/polkit-1
	ensure_target_user chrony chrony /var/lib/chrony

	log "Creating user $USERNAME"
	for group in wheel audio video input network bluetooth optical storage power lp scanner; do
		ensure_target_group "$group"
	done
	if ! target_chroot id "$USERNAME" >/dev/null 2>&1; then
		target_chroot useradd -m \
			-G wheel,audio,video,input,network,bluetooth,optical,storage,power,lp,scanner \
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
	# The openrc package already ships the sysinit/boot/default skeleton and
	# gettys. Add the services Kawori promises on top of it.
	enable_service dbus default
	enable_service elogind boot
	enable_service NetworkManager default
	for svc in acpid cronie chrony; do
		enable_service "$svc" default
	done
	if [ "${ENABLE_BLUETOOTH:-1}" -eq 1 ]; then
		enable_service bluetoothd default
	else
		warn "Bluetooth is installed but its service is disabled"
	fi

	if [ "${ENABLE_VM_GUEST:-0}" -eq 1 ]; then
		enable_service spice-vdagent default
		enable_service qemu-guest-agent default
	fi

	if grep -q hypervisor /proc/cpuinfo 2>/dev/null; then
		warn "VM detected: leaving hwclock disabled on the target"
		disable_service hwclock boot
	fi

	# Audio is a user-session service. The marker is consumed by
	# kawori-session and kawori-audio; XDG autostart covers full desktops.
	if [ "${ENABLE_AUDIO:-1}" -eq 1 ]; then
		rm -f "$KAWORI_TARGET/etc/kawori/no-audio"
	else
		mkdir -p "$KAWORI_TARGET/etc/kawori"
		: > "$KAWORI_TARGET/etc/kawori/no-audio"
		warn "PipeWire is installed but disabled for user sessions"
	fi

	log "Configuring the graphical session"
	case "$PROFILE" in
		plasma)
			enable_service sddm default
			mkdir -p "$KAWORI_TARGET/etc/sddm.conf.d"
			cat > "$KAWORI_TARGET/etc/sddm.conf.d/10-kawori.conf" <<'EOF'
[X11]
SessionCommand=/usr/bin/kawori-sddm-x11-session

[Wayland]
SessionCommand=/usr/bin/kawori-sddm-wayland-session

[Theme]
Current=kawori
EOF
			;;
		cosmic)
			enable_service greetd default
			ensure_target_group greeter
			if ! target_chroot id greeter >/dev/null 2>&1; then
				target_chroot useradd -r -g greeter -d /var/lib/greetd \
					-s /bin/bash -c "greetd greeter" greeter ||
					die "could not create the greetd greeter user"
			fi
			ensure_target_group render
			target_chroot usermod -aG video,render greeter >/dev/null 2>&1 ||
				die "could not grant the COSMIC greeter access to graphics devices"
			mkdir -p "$KAWORI_TARGET/var/lib/greetd" \
				"$KAWORI_TARGET/etc/greetd"
			target_chroot chown greeter:greeter /var/lib/greetd \
				2>/dev/null || die "could not set permissions on /var/lib/greetd"
			cat > "$KAWORI_TARGET/etc/greetd/config.toml" <<'EOF'
[terminal]
# tty1-tty6 belong to OpenRC's agetty; greetd owns tty7.
vt = 7

[default_session]
command = "cosmic-greeter"
user = "greeter"
EOF
			;;
		hyprland)
			enable_service greetd default
			enable_service ydotoold default
			# The package ships /etc/modules-load.d entries; the modules
			# service reads them, so do not duplicate them in /etc/modules.
			enable_service modules boot

			# greetd's sysusers entry creates the greeter account; make
			# sure it also exists when the hook did not run in the chroot.
			ensure_target_group greeter
			if ! target_chroot id greeter >/dev/null 2>&1; then
				target_chroot useradd -r -g greeter -d /var/lib/greetd \
					-s /bin/bash -c "greetd greeter" greeter ||
					die "could not create the greetd greeter user"
			fi
			target_chroot usermod -aG video greeter >/dev/null 2>&1 ||
				die "could not grant the Hyprland greeter access to graphics devices"
			mkdir -p "$KAWORI_TARGET/var/lib/greetd" \
				"$KAWORI_TARGET/var/cache/tuigreet" \
				"$KAWORI_TARGET/etc/greetd"
			target_chroot chown greeter:greeter /var/lib/greetd \
				/var/cache/tuigreet 2>/dev/null ||
				die "could not set greeter state directory permissions"

			cat > "$KAWORI_TARGET/etc/greetd/config.toml" <<'EOF'
[terminal]
# tty1-tty6 belong to OpenRC's agetty; greetd owns tty7.
vt = 7

[default_session]
# tuigreet logs in the user, then starts the Kawori Hyprland session.
command = "tuigreet --time --remember --remember-user-session --asterisks --cmd /usr/bin/kawori-hyprland-session"
user = "greeter"
EOF
			;;
		none)
			# No desktop profile: there is no graphical login manager.
			;;
		*)
			enable_service lightdm default
			mkdir -p "$KAWORI_TARGET/etc/lightdm/lightdm.conf.d"
			case "$PROFILE" in
				xfce) session=xfce ;;
				cinnamon) session=cinnamon ;;
				mate) session=mate ;;
				lxqt) session=lxqt ;;
				*) session="$PROFILE" ;;
			esac
			cat > "$KAWORI_TARGET/etc/lightdm/lightdm.conf.d/10-kawori.conf" <<EOF
[Seat:*]
user-session=$session
session-wrapper=/usr/bin/kawori-lightdm-session
EOF
			mkdir -p "$KAWORI_TARGET/etc/lightdm/lightdm-gtk-greeter.conf.d"
			chmod 755 "$KAWORI_TARGET/etc/lightdm" \
				"$KAWORI_TARGET/etc/lightdm/lightdm-gtk-greeter.conf.d"
			cat > "$KAWORI_TARGET/etc/lightdm/lightdm-gtk-greeter.conf.d/10-kawori.conf" <<'EOF'
[greeter]
background=/usr/share/backgrounds/kawori/kawori-dark-3840x2160.png
theme-name=Kawori-Greeter
icon-theme-name=Papirus-Dark
cursor-theme-name=Bibata-Modern-Ice
font-name=Inter 10
xft-antialias=1
xft-hintstyle=hintslight
xft-rgba=rgb
hide-user-image=true
position=50% 50%
indicators=~host;~spacer;~clock;~spacer;~session;~power
clock-format=%H:%M
EOF
			chmod 644 "$KAWORI_TARGET/etc/lightdm/lightdm-gtk-greeter.conf.d/10-kawori.conf"
			;;
	esac

	# Keep an intermediate log; the entrypoint refreshes it on every exit.
	copy_install_log
}

# pacman-key can leave GPG agents holding the target's bind-mounted /dev open.
# Stop agents using this target keyring before unmounting it. Package scriptlets
# also run pacman-key inside the target chroot; their socket directory lives
# under the target's /run, so kill those agents from inside the chroot too.
target_agent_cleanup() {
	local target="${KAWORI_TARGET:-/mnt}"
	local gnupg="$target/etc/pacman.d/gnupg"
	[ -d "$gnupg" ] || return 0
	if command -v gpgconf >/dev/null 2>&1; then
		gpgconf --homedir "$gnupg" --kill gpg-agent >/dev/null 2>&1 || true
		gpgconf --homedir "$gnupg" --kill dirmngr >/dev/null 2>&1 || true
	fi
	if [ -x "$target/usr/bin/gpgconf" ]; then
		target_chroot gpgconf --homedir /etc/pacman.d/gnupg \
			--kill gpg-agent >/dev/null 2>&1 || true
		target_chroot gpgconf --homedir /etc/pacman.d/gnupg \
			--kill dirmngr >/dev/null 2>&1 || true
	fi
}

# Upstream installers and package hooks can daemonize inside the target chroot.
# Find processes rooted in (or executing/cwd under) this target so cleanup only
# affects the installation target and not unrelated host processes.
target_pid_inside() {
	local pid="$1" target="$2" root exe cwd
	root="$(readlink "/proc/$pid/root" 2>/dev/null || true)"
	exe="$(readlink "/proc/$pid/exe" 2>/dev/null || true)"
	cwd="$(readlink "/proc/$pid/cwd" 2>/dev/null || true)"
	case "$root" in "$target"|"$target"/*) return 0 ;; esac
	case "$exe" in "$target"/*) return 0 ;; esac
	case "$cwd" in "$target"|"$target"/*) return 0 ;; esac
	return 1
}

target_process_cleanup() {
	local target="${KAWORI_TARGET:-/mnt}" proc pid
	local -a pids=() remaining=()
	[ "${KAWORI_TARGET_MOUNTED:-0}" -eq 1 ] || return 0
	[ "$target" != "/" ] || return 0
	target="$(readlink -f "$target" 2>/dev/null || printf '%s' "$target")"
	for proc in /proc/[0-9]*; do
		pid="${proc#/proc/}"
		[ "$pid" != "$$" ] || continue
		if target_pid_inside "$pid" "$target"; then
			pids+=("$pid")
		fi
	done
	[ "${#pids[@]}" -gt 0 ] || return 0
	kill -TERM "${pids[@]}" 2>/dev/null || true
	for _ in 1 2 3 4 5 6 7 8 9 10; do
		remaining=()
		for pid in "${pids[@]}"; do
			if [ -d "/proc/$pid" ] && target_pid_inside "$pid" "$target"; then
				remaining+=("$pid")
			fi
		done
		[ "${#remaining[@]}" -eq 0 ] && return 0
		sleep 0.1
	done
	kill -KILL "${remaining[@]}" 2>/dev/null || true
}

# Put back whatever resolver the target had before the install-time copy.
# With no original, remove the copied file only if it is unchanged.
resolv_conf_cleanup() {
	local file sum
	[ "${KAWORI_RESOLV_CONF_COPIED:-0}" -eq 1 ] || return 0
	file="${KAWORI_TARGET:-/mnt}/etc/resolv.conf"
	if [ -n "${KAWORI_RESOLV_LINK:-}" ]; then
		ln -sfn "$KAWORI_RESOLV_LINK" "$file"
	elif [ -n "${KAWORI_RESOLV_BACKUP:-}" ] && [ -f "$KAWORI_RESOLV_BACKUP" ]; then
		cp -a "$KAWORI_RESOLV_BACKUP" "$file"
		rm -f "$KAWORI_RESOLV_BACKUP"
	elif [ -f "$file" ]; then
		sum="$(md5sum "$file" | awk '{print $1}')"
		if [ "$sum" = "${KAWORI_RESOLV_CONF_SUM:-}" ]; then
			rm -f "$file"
		fi
	fi
	KAWORI_RESOLV_CONF_COPIED=0
	KAWORI_RESOLV_CONF_SUM=""
	KAWORI_RESOLV_BACKUP=""
	KAWORI_RESOLV_LINK=""
}

set_grub_var() {
	local key="$1" value="$2" file="$KAWORI_TARGET/etc/default/grub"
	if grep -q "^${key}=" "$file"; then
		sed -i "s|^${key}=.*|${key}=\"${value}\"|" "$file"
	else
		printf '%s="%s"\n' "$key" "$value" >> "$file"
	fi
}

configure_initramfs() {
	local conf="$KAWORI_TARGET/etc/mkinitcpio.conf"
	[ -f "$conf" ] || die "mkinitcpio.conf is missing; is mkinitcpio installed?"
	# Artix's default hooks are OpenRC-friendly (base + udev, no systemd).
	# Add keymap so a non-US LUKS passphrase can be typed in the initramfs.
	if ! grep -qE '^[[:space:]]*HOOKS=.*\bkeymap\b' "$conf" &&
		grep -qE '^[[:space:]]*HOOKS=.*\bkeyboard\b' "$conf"; then
		sed -i 's/\(^HOOKS=(.*\)keyboard/\1keyboard keymap/' "$conf"
	fi
	if [ "${USE_LUKS:-0}" -eq 1 ]; then
		if ! grep -qE '^[[:space:]]*HOOKS=.*\bencrypt\b' "$conf"; then
			log "Adding the encrypt hook to mkinitcpio"
			if grep -qE '^[[:space:]]*HOOKS=.*\bresume\b' "$conf"; then
				sed -i 's/\(^HOOKS=(.*\)resume/\1encrypt resume/' "$conf"
			else
				sed -i 's/\(^HOOKS=(.*\)filesystems/\1encrypt filesystems/' "$conf"
			fi
		fi
	fi
	log "Regenerating initramfs images"
	target_chroot mkinitcpio -P || die "mkinitcpio failed"
}

install_bootloader() {
	local kname kpkg
	kpkg="$(kernel_package)"
	case "$kpkg" in
		linux) kname=linux ;;
		linux-lts) kname=linux-lts ;;
		linux-zen) kname=linux-zen ;;
		*) die "unknown kernel package: $kpkg" ;;
	esac

	[ -f "$KAWORI_TARGET/boot/vmlinuz-$kname" ] ||
		die "kernel image not found: /boot/vmlinuz-$kname"

	if is_uefi && ! mountpoint -q "$KAWORI_TARGET/boot/efi"; then
		die "ESP is not mounted at $KAWORI_TARGET/boot/efi"
	fi

	configure_initramfs
	[ -f "$KAWORI_TARGET/boot/initramfs-$kname.img" ] ||
		die "initramfs image not found: /boot/initramfs-$kname.img"

	log "Installing GRUB"
	grub_disk="${GRUB_DISK:-$TARGET_DISK}"
	if [ -f "$KAWORI_TARGET/etc/default/grub" ]; then
		set_grub_var GRUB_DISTRIBUTOR "Kawori"
		# grub-probe cannot see the target as "/" inside the chroot, so pin
		# the root device explicitly.
		set_grub_var GRUB_DEVICE "${ROOT_DEV:-$ROOT_PART}"
		set_grub_var GRUB_DEVICE_UUID "$ROOT_UUID"
		if [ "${USE_LUKS:-0}" -eq 1 ]; then
			set_grub_var GRUB_CMDLINE_LINUX \
				"cryptdevice=UUID=$LUKS_UUID:$LUKS_NAME"
		fi
	fi
	if [ -f "$KAWORI_TARGET/usr/share/kawori/boot/splash.png" ] &&
		[ -f "$KAWORI_TARGET/etc/default/grub" ]; then
		log "Installing the Kawori GRUB background"
		mkdir -p "$KAWORI_TARGET/boot/grub"
		cp -f "$KAWORI_TARGET/usr/share/kawori/boot/splash.png" \
			"$KAWORI_TARGET/boot/grub/kawori-splash.png"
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
	# Optional GRUB scripts can fail inside a chroot. Artix's 31_efi_bootnext
	# inspects firmware entries and aborts grub-mkconfig after grub-install
	# has already succeeded; 30_uefi-firmware, os-prober, custom and memtest
	# scripts are also unnecessary for the initial Kawori entry. Disable every
	# script except the header and the Linux/Xen kernel generators, then
	# restore the executable bits.
	local grub_disabled="" f base
	for f in "$KAWORI_TARGET"/etc/grub.d/*; do
		[ -x "$f" ] || continue
		base="$(basename "$f")"
		case "$base" in
			00_header|10_linux|20_linux_xen) continue ;;
		esac
		chmod -x "$f"
		grub_disabled="$grub_disabled $f"
	done
	if ! target_chroot grub-mkconfig -o /boot/grub/grub.cfg; then
		for f in $grub_disabled; do chmod +x "$f"; done
		die "grub-mkconfig failed"
	fi
	for f in $grub_disabled; do chmod +x "$f"; done

	[ -f "$KAWORI_TARGET/boot/grub/grub.cfg" ] ||
		die "GRUB config was not created"
}
