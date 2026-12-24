# shellcheck shell=bash
# Package selection/install backend for kawori-install (pacman).
if [ -n "${KAWORI_PACKAGES_SH:-}" ]; then
	return 0
fi
KAWORI_PACKAGES_SH=1

KAWORI_LIVE_REPO="${KAWORI_LIVE_REPO:-/var/db/kawori/repo}"
KAWORI_OFFLINE_REPO="${KAWORI_OFFLINE_REPO:-/var/db/kawori/offline}"
KAWORI_REMOTE_REPO="${KAWORI_REMOTE_REPO:-https://kaworilinux.org/repo}"
KAWORI_KEY="${KAWORI_KEY:-/usr/share/kawori/kawori.gpg}"
KAWORI_KEYID_FILE="${KAWORI_KEYID_FILE:-/usr/share/kawori/kawori-keyid}"
KAWORI_ISO_VARIANT="${KAWORI_ISO_VARIANT:-$(cat /usr/share/kawori/iso-variant 2>/dev/null || echo online)}"
KAWORI_PACKAGE_REPO="${KAWORI_PACKAGE_REPO:-$KAWORI_LIVE_REPO}"
KAWORI_TARGET_PACMAN_CONF="${KAWORI_TARGET_PACMAN_CONF:-}"
# Sync the package databases once per installer run, not on every transaction.
KAWORI_PACMAN_SYNCED="${KAWORI_PACMAN_SYNCED:-0}"

offline_available() {
	[ "${KAWORI_ISO_VARIANT:-online}" = offline ] &&
		[ -f "$KAWORI_OFFLINE_REPO/kawori-offline.db.tar.gz" ]
}

profile_packages() {
	local profile="$1" f
	for f in "${PROFILEDIR}/common.list" "${PROFILEDIR}/${profile}.list"; do
		[ -r "$f" ] || continue
		sed -e 's/#.*//' -e 's/[[:space:]]//g' "$f" | grep -v '^$'
	done | awk '!seen[$0]++'
}

kawori_repo_siglevel() {
	# Package signatures are mandatory. Never turn a missing key into an
	# unauthenticated remote repository on the installed system.
	printf 'Required DatabaseOptional'
}

target_prepare() {
	[ -d "$KAWORI_LIVE_REPO" ] || die "Kawori package repo not found at $KAWORI_LIVE_REPO"
	[ -r "$KAWORI_KEY" ] ||
		die "Kawori public key not found at $KAWORI_KEY; refusing to configure an untrusted repository"
	if [ "${INSTALL_MODE:-online}" = offline ]; then
		[ -d "$KAWORI_OFFLINE_REPO" ] ||
			die "offline package repo not found at $KAWORI_OFFLINE_REPO"
	fi
	mkdir -p "$KAWORI_TARGET"/etc/pacman.d \
		"$KAWORI_TARGET"/var/lib/pacman \
		"$KAWORI_TARGET"/var/cache/pacman/pkg \
		"$KAWORI_TARGET"/{dev,proc,sys,run,tmp}
	chmod 1777 "$KAWORI_TARGET/tmp"

	# pacman needs a keyring in the target. The live image already has an
	# initialised Artix keyring, so copy it instead of fetching keys again.
	if [ -d /etc/pacman.d/gnupg ]; then
		rm -rf "$KAWORI_TARGET/etc/pacman.d/gnupg"
		cp -a /etc/pacman.d/gnupg "$KAWORI_TARGET/etc/pacman.d/"
	else
		pacman-key --gpgdir "$KAWORI_TARGET/etc/pacman.d/gnupg" --init
		pacman-key --gpgdir "$KAWORI_TARGET/etc/pacman.d/gnupg" --populate artix
	fi

	# Mirrorlists are shared by every Artix repository.
	[ -f /etc/pacman.d/mirrorlist ] &&
		cp -f /etc/pacman.d/mirrorlist "$KAWORI_TARGET/etc/pacman.d/mirrorlist"
	if [ -f /etc/pacman.d/mirrorlist-arch ]; then
		cp -f /etc/pacman.d/mirrorlist-arch "$KAWORI_TARGET/etc/pacman.d/"
	fi

	if [ "${INSTALL_MODE:-online}" = offline ]; then
		write_offline_pacman_conf
		KAWORI_TARGET_PACMAN_CONF="$KAWORI_TARGET/etc/pacman-offline.conf"
	else
		write_target_pacman_conf
		KAWORI_TARGET_PACMAN_CONF="$KAWORI_TARGET/etc/pacman.conf"
	fi

	# Trust the Artix and Arch master keys in the copied keyring.
	if [ "${ENABLE_ARCH_REPOS:-1}" -eq 1 ] ||
		[ "${INSTALL_MODE:-online}" = offline ]; then
		pacman-key --gpgdir "$KAWORI_TARGET/etc/pacman.d/gnupg" \
			--populate archlinux >/dev/null 2>&1 ||
			warn "could not populate the Arch Linux keyring in the target"
	fi
	pacman-key --gpgdir "$KAWORI_TARGET/etc/pacman.d/gnupg" \
		--populate artix >/dev/null 2>&1 ||
		warn "could not populate the Artix keyring in the target"

	pacman-key --gpgdir "$KAWORI_TARGET/etc/pacman.d/gnupg" \
		--add "$KAWORI_KEY" >/dev/null 2>&1 ||
		die "could not import the Kawori public key into the target keyring"
	local keyid=""
	[ -r "$KAWORI_KEYID_FILE" ] && keyid="$(head -1 "$KAWORI_KEYID_FILE")"
	if [ -z "$keyid" ]; then
		keyid="$(gpg --with-colons --import-options show-only \
			--import "$KAWORI_KEY" 2>/dev/null |
			awk -F: '/^fpr:/ {print $10; exit}')"
	fi
	[ -n "$keyid" ] || die "could not determine the Kawori signing key fingerprint"
	pacman-key --gpgdir "$KAWORI_TARGET/etc/pacman.d/gnupg" \
		--lsign-key "$keyid" >/dev/null 2>&1 ||
		die "could not locally trust the Kawori signing key"
}

write_offline_pacman_conf() {
	local conf="$KAWORI_TARGET/etc/pacman-offline.conf"
	cat > "$conf" <<EOF
[options]
Architecture = $(uname -m)
SigLevel = Required DatabaseOptional

[kawori-offline]
SigLevel = Required DatabaseOptional
Server = file://$KAWORI_OFFLINE_REPO
EOF
}

finalize_target_repos() {
	# The ISO snapshot makes installation predictable. Once every package
	# transaction is done, prefer the remote database so normal updates are not
	# pinned forever to the snapshot shipped on the image.
	write_target_pacman_conf remote-first
	if [ "${INSTALL_MODE:-online}" = offline ]; then
		rm -f "$KAWORI_TARGET/etc/pacman-offline.conf"
		# Offline installs only synced kawori-offline. Seed the configured
		# repositories from the ISO snapshot so pacman works before the first
		# online `pacman -Sy`, and use the target's copied Kawori repo for its
		# database and signature.
		local sync_dir="$KAWORI_TARGET/var/lib/pacman/sync"
		mkdir -p "$sync_dir"
		rm -f "$sync_dir"/kawori-offline.db "$sync_dir"/kawori-offline.db.sig \
			"$sync_dir"/kawori-offline.files "$sync_dir"/kawori-offline.files.sig
		if [ -d /var/lib/pacman/sync ]; then
			cp -a /var/lib/pacman/sync/. "$sync_dir/"
		fi
		if [ -f "$KAWORI_TARGET/var/db/kawori/repo/kawori.db.tar.gz" ]; then
			cp -f "$KAWORI_TARGET/var/db/kawori/repo/kawori.db.tar.gz" \
				"$sync_dir/kawori.db"
			if [ -f "$KAWORI_TARGET/var/db/kawori/repo/kawori.db.tar.gz.sig" ]; then
				cp -f "$KAWORI_TARGET/var/db/kawori/repo/kawori.db.tar.gz.sig" \
					"$sync_dir/kawori.db.sig"
			fi
		fi
	fi
}

write_target_pacman_conf() {
	local order="${1:-local-first}"
	local conf="$KAWORI_TARGET/etc/pacman.conf"
	if [ -f /etc/pacman.conf ]; then
		cp -f /etc/pacman.conf "$conf"
	else
		die "no /etc/pacman.conf on the live image"
	fi

	ensure_repo() {
		local repo="$1"
		grep -q "^\[${repo}\]" "$conf" && return 0
		[ -f "$KAWORI_TARGET/etc/pacman.d/mirrorlist-arch" ] || return 0
		printf '\n[%s]\nInclude = /etc/pacman.d/mirrorlist-arch\n' "$repo" \
			>> "$conf"
	}
	# Comment a whole stanza, up to the next section header.
	comment_repo() {
		local repo="$1"
		awk -v repo="$repo" '
			$0 == "[" repo "]" { inrepo = 1; print "#" $0; next }
			inrepo && /^\[/ { inrepo = 0 }
			inrepo { print "#" $0; next }
			{ print }
		' "$conf" > "$conf.tmp" && mv "$conf.tmp" "$conf"
	}

	# Arch extra/multilib are enabled from the start, matching
	# artix-archlinux-support. `--no-arch-repos` disables them.
	if [ "${ENABLE_ARCH_REPOS:-1}" -eq 1 ]; then
		ensure_repo extra
		ensure_repo multilib
	else
		comment_repo extra
		comment_repo multilib
	fi

	# Artix ships lib32 disabled by default; enable it when the user asked.
	if [ "${ENABLE_MULTILIB:-1}" -eq 0 ]; then
		comment_repo lib32
	fi
	# Drop any repository stanza a previous run added, then append cleanly.
	sed -i '/^\[kawori\]/,/^$/d' "$conf"
	{
		printf '\n[kawori]\nSigLevel = %s\n' "$(kawori_repo_siglevel)"
		[ "$order" = remote-first ] && printf 'Server = %s\n' "$KAWORI_REMOTE_REPO"
		printf 'Server = file://%s\n' "$KAWORI_LIVE_REPO"
		[ "$order" = remote-first ] || printf 'Server = %s\n' "$KAWORI_REMOTE_REPO"
	} >> "$conf"
}

remote_repo_online() {
	local host port
	[ -n "${KAWORI_REMOTE_REPO:-}" ] || return 1
	host="${KAWORI_REMOTE_REPO#*://}"
	host="${host%%/*}"
	port=443
	case "$KAWORI_REMOTE_REPO" in
		http://*) port=80 ;;
	esac
	host="${host%%:*}"
	[ -n "$host" ] || return 1
	timeout 6 bash -c "exec 3<>/dev/tcp/${host}/${port}" 2>/dev/null
}

install_pkgs() {
	local -a pkgs=("$@")
	local sync=-S first_sync=0
	[ "${#pkgs[@]}" -gt 0 ] || return 0
	mount_pseudo "$KAWORI_TARGET"
	if [ "${KAWORI_PACMAN_SYNCED:-0}" -eq 0 ]; then
		sync=-Sy
		first_sync=1
	fi
	log "Installing: ${pkgs[*]}"
	local attempt
	for attempt in 1 2 3; do
		if pacman --root "$KAWORI_TARGET" \
			--dbpath "$KAWORI_TARGET/var/lib/pacman" \
			--cachedir "$KAWORI_TARGET/var/cache/pacman/pkg" \
			--config "$KAWORI_TARGET_PACMAN_CONF" \
			--disable-sandbox --noconfirm --needed \
			"$sync" "${pkgs[@]}"; then
			[ "$first_sync" -eq 0 ] || KAWORI_PACMAN_SYNCED=1
			return 0
		fi
		if [ "$attempt" -lt 3 ]; then
			warn "pacman transaction failed (attempt $attempt of 3); retrying"
			sleep 5
			sync=-Sy
		fi
	done
	die "pacman failed to install after 3 attempts: ${pkgs[*]}"
}

install_base() {
	target_prepare
	# Artix's `base` only requires the virtual `init-logind`; the repository
	# also offers elogind-dinit/runit/s6 as providers. Request the OpenRC
	# providers explicitly or pacman may pick elogind-dinit for `base` and then
	# conflict with the elogind-openrc that kawori-base requires.
	install_pkgs base openrc elogind-openrc dbus-openrc kawori-base
}

kernel_package() {
	case "${KERNEL:-linux-lts}" in
		linux-lts|stable|lts) printf 'linux-lts' ;;
		linux|mainline|latest) printf 'linux' ;;
		linux-zen|zen) printf 'linux-zen' ;;
		*) die "unknown kernel selection: $KERNEL" ;;
	esac
}

install_kernel() {
	install_pkgs "$(kernel_package)"
	if is_uefi; then
		install_pkgs grub efibootmgr
	else
		install_pkgs grub
	fi
	if [ "${ENABLE_FIRMWARE:-0}" -eq 1 ]; then
		install_pkgs linux-firmware
	fi
}

install_profile() {
	local -a pkgs
	mapfile -t pkgs < <(profile_packages "$PROFILE" | grep -v '^kawori-base$')
	install_pkgs "${pkgs[@]}"
}

install_recommended() {
	local -a pkgs
	[ "${INSTALL_RECOMMENDED:-1}" -eq 1 ] || return 0
	mapfile -t pkgs < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' \
		"${PROFILEDIR}/recommended.list" | grep -v '^$')
	install_pkgs "${pkgs[@]}"
}

install_vm_guest() {
	[ "${ENABLE_VM_GUEST:-0}" -eq 1 ] || return 0
	install_pkgs spice-vdagent spice-vdagent-openrc \
		qemu-guest-agent qemu-guest-agent-openrc
}

install_rias() {
	[ "${INSTALL_RIAS:-0}" -eq 1 ] || return 0
	if [ "${INSTALL_MODE:-online}" != online ]; then
		warn "rias setup needs network access; skipping"
		return 0
	fi

	log "Installing rias and bootstrapping Nix"
	install_pkgs rias ca-certificates

	local sudoers="$KAWORI_TARGET/etc/sudoers.d/99-kawori-rias"
	mkdir -p "$KAWORI_TARGET/etc/sudoers.d"
	printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$USERNAME" > "$sudoers"
	chmod 440 "$sudoers"

	if target_run_user "$USERNAME" timeout 3600 \
		rias setup --yes --no-self-install; then
		ok "rias installed; Nix store and channels are ready"
	else
		warn "rias is installed, but setup did not finish; run 'rias setup' as $USERNAME"
	fi
	rm -f "$sudoers"

	copy_install_log
}

install_repo_copy() {
	log "Copying the signed Kawori repo into the target"
	mkdir -p "$KAWORI_TARGET/var/db/kawori/repo" "$KAWORI_TARGET/usr/share/kawori"
	cp -a "$KAWORI_LIVE_REPO"/. "$KAWORI_TARGET/var/db/kawori/repo/"
	chown -R root:root "$KAWORI_TARGET/var/db/kawori/repo"
	if [ -f "$KAWORI_KEY" ]; then
		cp -f "$KAWORI_KEY" "$KAWORI_TARGET/usr/share/kawori/kawori.gpg"
	fi
	if [ -f "$KAWORI_KEYID_FILE" ]; then
		cp -f "$KAWORI_KEYID_FILE" "$KAWORI_TARGET/usr/share/kawori/kawori-keyid"
	fi
	if [ "${INSTALL_MODE:-online}" = offline ] && [ -d "$KAWORI_OFFLINE_REPO" ]; then
		log "Copying the offline package snapshot into the target"
		mkdir -p "$KAWORI_TARGET/var/db/kawori/offline"
		cp -a "$KAWORI_OFFLINE_REPO"/. "$KAWORI_TARGET/var/db/kawori/offline/"
		chown -R root:root "$KAWORI_TARGET/var/db/kawori/offline"
	fi
}
