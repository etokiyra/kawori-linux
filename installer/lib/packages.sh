# shellcheck shell=bash
# Package selection/install backend for kawori-install.
if [ -n "${KAWORI_PACKAGES_SH:-}" ]; then
	return 0
fi
KAWORI_PACKAGES_SH=1

KAWORI_LIVE_REPO="${KAWORI_LIVE_REPO:-/var/db/kawori/repo}"
KAWORI_REMOTE_REPO="${KAWORI_REMOTE_REPO:-https://kaworilinux.org/repo}"
VOID_REPO="${KAWORI_VOID_REPO:-https://repo-default.voidlinux.org/current}"
VOID_NONFREE="${KAWORI_VOID_NONFREE:-https://repo-default.voidlinux.org/current/nonfree}"
VOID_MULTILIB="${KAWORI_VOID_MULTILIB:-https://repo-default.voidlinux.org/current/multilib}"
VOID_MULTILIB_NONFREE="${KAWORI_VOID_MULTILIB_NONFREE:-https://repo-default.voidlinux.org/current/multilib/nonfree}"

profile_packages() {
	local profile="$1" f
	for f in "${PROFILEDIR}/common.list" "${PROFILEDIR}/${profile}.list"; do
		[ -r "$f" ] || continue
		sed -e 's/#.*//' -e 's/[[:space:]]//g' "$f" | grep -v '^$'
	done | awk '!seen[$0]++'
}

target_prepare() {
	[ -d "$KAWORI_LIVE_REPO" ] || die "Kawori package repo not found at $KAWORI_LIVE_REPO"
	mkdir -p "$KAWORI_TARGET"/var/db/xbps/keys "$KAWORI_TARGET"/etc/xbps.d
	# Void keys plus the Kawori public key.  Without these XBPS removes the
	# repositories as unsigned before it even looks for packages.
	if compgen -G "/var/db/xbps/keys/*.plist" >/dev/null; then
		cp -a /var/db/xbps/keys/*.plist "$KAWORI_TARGET/var/db/xbps/keys/"
	else
		die "no XBPS keys in /var/db/xbps/keys"
	fi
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

xbps_repo_args() {
	REPO_ARGS=(-R "$VOID_REPO")
	if [ "${ENABLE_NONFREE:-1}" -eq 1 ]; then
		REPO_ARGS+=(-R "$VOID_NONFREE")
	fi
	if [ "${ENABLE_MULTILIB:-0}" -eq 1 ]; then
		REPO_ARGS+=(-R "$VOID_MULTILIB" -R "$VOID_MULTILIB_NONFREE")
	fi
	REPO_ARGS+=(-R "$KAWORI_LIVE_REPO")
	if [ -n "${KAWORI_REMOTE_REPO:-}" ]; then
		if remote_repo_online; then
			REPO_ARGS+=(-R "$KAWORI_REMOTE_REPO")
		else
			warn "remote Kawori repo is unreachable; using the ISO snapshot"
		fi
	fi
}

install_pkgs() {
	local -a pkgs=("$@")
	[ "${#pkgs[@]}" -gt 0 ] || return 0
	xbps_repo_args
	log "Installing: ${pkgs[*]}"
	xbps-install -r "$KAWORI_TARGET" -S -y "${REPO_ARGS[@]}" "${pkgs[@]}"
}

install_base() {
	target_prepare
	install_pkgs kawori-base
}

install_kernel() {
	case "$KERNEL" in
		stable) install_pkgs linux ;;
		lts) install_pkgs linux-lts ;;
		mainline) install_pkgs linux-mainline ;;
		*) die "unknown kernel selection: $KERNEL" ;;
	esac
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
	install_pkgs spice-vdagent
}

write_target_repos() {
	local conf="$KAWORI_TARGET/etc/xbps.d/10-kawori.conf"
	{
		echo "repository=$VOID_REPO"
		if [ "${ENABLE_NONFREE:-1}" -eq 1 ]; then
			echo "repository=$VOID_NONFREE"
		fi
		if [ "${ENABLE_MULTILIB:-0}" -eq 1 ]; then
			echo "repository=$VOID_MULTILIB"
			echo "repository=$VOID_MULTILIB_NONFREE"
		fi
		echo "repository=/var/db/kawori/repo"
		if [ -n "${KAWORI_REMOTE_REPO:-}" ]; then
			echo "repository=$KAWORI_REMOTE_REPO"
		fi
	} > "$conf"
	chmod 644 "$conf"
}

install_repo_copy() {
	log "Copying the signed Kawori repo into the target"
	mkdir -p "$KAWORI_TARGET/var/db/kawori/repo"
	cp -a "$KAWORI_LIVE_REPO"/. "$KAWORI_TARGET/var/db/kawori/repo/"
	chown -R root:root "$KAWORI_TARGET/var/db/kawori/repo"
}
