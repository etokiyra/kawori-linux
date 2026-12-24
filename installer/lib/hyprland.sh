# shellcheck shell=bash
# Hyprland profile and shell installation helpers for kawori-install.
if [ -n "${KAWORI_HYPRLAND_SH:-}" ]; then
	return 0
fi
KAWORI_HYPRLAND_SH=1

hypr_run_user() {
	target_run_user "$USERNAME" "$@"
}

hypr_theme_hook_body() {
	cat <<'EOF'
-- Kawori desktop defaults.
hl.on("hyprland.start", function()
    hl.exec_cmd("/usr/bin/kawori-rice-apply")
end)
EOF
}

hypr_add_theme_hook() {
	local rel="$1" file="$KAWORI_TARGET/home/$USERNAME/$1" dir
	mkdir -p "$(dirname "$file")"
	if [ ! -e "$file" ]; then
		hypr_theme_hook_body > "$file"
	elif ! grep -q 'kawori-rice-apply' "$file"; then
		{
			printf '\n'
			hypr_theme_hook_body
		} >> "$file"
	fi
	dir="$(dirname "$rel")"
	target_chroot chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/$dir" \
		2>/dev/null || true
}

hypr_remove_fallback_config() {
	local f="$KAWORI_TARGET/home/$USERNAME/.config/hypr/hyprland.conf"
	if [ -f "$f" ] &&
		head -n 1 "$f" 2>/dev/null | grep -q '^# Kawori fallback'; then
		rm -f "$f"
	fi
}

hypr_sudo_askpass_setup() {
	local askpass_dir="$KAWORI_TARGET/tmp/kawori-askpass.$$" encoded
	# SUDO_ASKPASS must be a path inside the chroot where the helper runs.
	KAWORI_ASKPASS_DIR="$askpass_dir"
	KAWORI_ASKPASS_PATH="/tmp/kawori-askpass.$$/askpass"
	mkdir -p "$KAWORI_TARGET/tmp" "$KAWORI_TARGET/usr/local/bin"
	rm -rf "$askpass_dir"
	mkdir -m 700 "$askpass_dir"
	encoded="$(printf '%s' "${USER_PASSWORD:-}" | base64 -w0)"
	cat > "$askpass_dir/askpass" <<EOF
#!/bin/sh
printf '%s' '$encoded' | base64 -d
printf '\n'
EOF
	# sudo runs the askpass helper as the invoking user, so the private
	# directory and helper are owned by that user; 0700 keeps the encoded
	# password unreadable by anyone else.
	chmod 700 "$askpass_dir/askpass"
	target_chroot chown "$USERNAME:$USERNAME" "/tmp/kawori-askpass.$$" \
		"/tmp/kawori-askpass.$$/askpass" 2>/dev/null ||
		die "could not hand the sudo askpass helper to $USERNAME"

	# Some sudo builds ignore SUDO_ASKPASS unless -A is explicit. Shadow
	# sudo for the duration of the shell install and force askpass mode.
	cat > "$KAWORI_TARGET/usr/local/bin/sudo" <<'EOF'
#!/usr/bin/env bash
if [ -z "${SUDO_ASKPASS:-}" ]; then
	SUDO_ASKPASS=__KAWORI_ASKPASS__
fi
export SUDO_ASKPASS
args=()
seen_a=0
seen_cmd=0
skip_next=0
for arg in "$@"; do
	if [ "$skip_next" -eq 1 ]; then
		args+=("$arg")
		skip_next=0
		continue
	fi
	if [ "$seen_cmd" -eq 0 ]; then
		case "$arg" in
			--) args+=("$arg"); seen_cmd=1; continue ;;
			-S|--stdin) continue ;;
			-A|--askpass) seen_a=1; continue ;;
			-u|--user|-g|--group|-p|--prompt|-C|--close-from|-h|--host|-r|--role|-t|--type|-T|--command-timeout|-R|--chroot|-D|--chdir)
				args+=("$arg"); skip_next=1; continue ;;
			-*) args+=("$arg"); continue ;;
			*) seen_cmd=1; args+=("$arg"); continue ;;
		esac
	fi
	args+=("$arg")
done
if [ "$seen_a" -eq 0 ]; then
	set -- -A "${args[@]}"
else
	set -- "${args[@]}"
fi
exec /usr/bin/sudo "$@"
EOF
	sed -i "s|__KAWORI_ASKPASS__|$KAWORI_ASKPASS_PATH|" \
		"$KAWORI_TARGET/usr/local/bin/sudo"
	chmod 755 "$KAWORI_TARGET/usr/local/bin/sudo"
	export SUDO_ASKPASS="$KAWORI_ASKPASS_PATH"
	export SUDO_ASKPASS_REQUIRE=force
}

hypr_sudo_askpass_cleanup() {
	unset SUDO_ASKPASS SUDO_ASKPASS_REQUIRE
	rm -rf "${KAWORI_ASKPASS_DIR:-${KAWORI_TARGET:-/mnt}/tmp/kawori-askpass.$$}" \
		2>/dev/null || true
	rm -f "${KAWORI_TARGET:-/mnt}/usr/local/bin/sudo" 2>/dev/null || true
	unset KAWORI_ASKPASS_DIR KAWORI_ASKPASS_PATH
}

hypr_write_fallback_config() {
	# If the shell installer failed before deploying its Hyprland config,
	# leave a small usable session so the user can open a terminal and run
	# kawori-hyprland-setup. Never overwrite an upstream config.
	local hypr="$KAWORI_TARGET/home/$USERNAME/.config/hypr"
	if [ -e "$hypr/hyprland.lua" ] || [ -e "$hypr/hyprland.conf" ]; then
		return 0
	fi
	mkdir -p "$hypr"
	cat > "$hypr/hyprland.conf" <<'EOF'
# Kawori fallback Hyprland config.
# The chosen shell did not finish installing; run kawori-hyprland-setup
# from a terminal and log out/in afterwards.
monitor = , preferred, auto, 1
exec-once = gnome-keyring-daemon --start --components=secrets
exec-once = /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1
exec-once = /usr/bin/kawori-rice-apply
EOF
	case "${HYPR_SHELL:-}" in
		caelestia) printf 'exec-once = caelestia shell -d\n' >> "$hypr/hyprland.conf" ;;
		end4) printf 'exec-once = qs -c ii\n' >> "$hypr/hyprland.conf" ;;
	esac
	cat >> "$hypr/hyprland.conf" <<'EOF'

$mod = SUPER
bind = $mod, Return, exec, kitty
bind = $mod, Q, killactive,
bind = $mod, M, exit,
bind = $mod, F, fullscreen,
bind = $mod, V, togglefloating,
bind = $mod, left, movefocus, l
bind = $mod, right, movefocus, r
bind = $mod, up, movefocus, u
bind = $mod, down, movefocus, d
bind = $mod, 1, workspace, 1
bind = $mod, 2, workspace, 2
bind = $mod, 3, workspace, 3
bind = $mod, 4, workspace, 4
bind = $mod, 5, workspace, 5
bind = $mod+SHIFT, 1, movetoworkspace, 1
bind = $mod+SHIFT, 2, movetoworkspace, 2
bind = $mod+SHIFT, 3, movetoworkspace, 3
bind = $mod+SHIFT, 4, movetoworkspace, 4
bind = $mod+SHIFT, 5, movetoworkspace, 5
EOF
	target_chroot chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/.config/hypr" \
		2>/dev/null || true
}

hypr_finish_end4() {
	# The end-4 installer skips its system setup step inside a chroot (it
	# looks for /run/openrc/softlevel), so provide the OpenRC pieces here.
	target_chroot getent group i2c >/dev/null 2>&1 ||
		target_chroot groupadd -r i2c >/dev/null 2>&1 || true
	target_chroot usermod -aG video,input,i2c "$USERNAME" >/dev/null 2>&1 || true

	# The Python packages end-4 needs live in a uv-managed venv.
	hypr_run_user bash -lc '
		set -eu
		mkdir -p "$HOME/.local/state/quickshell"
		uv venv --prompt .venv "$HOME/.local/state/quickshell/.venv" -p 3.12
		. "$HOME/.local/state/quickshell/.venv/bin/activate"
		uv pip install -r "$HOME/.cache/dots-hyprland/sdata/uv/requirements.txt"
	' || warn "end-4 Python environment setup failed; run kawori-hyprland-setup later (see /var/log/kawori-install.log)"

	hypr_add_theme_hook ".config/hypr/custom/execs.lua"
}

hypr_install_end4() {
	local home="/home/$USERNAME" script="$KAWORI_TARGET/tmp/kawori-end4-setup.sh"
	mkdir -p "$KAWORI_TARGET/tmp"
	cat > "$script" <<'EOF'
#!/usr/bin/env bash
set -eu
if [ -n "${KAWORI_SUDO_ASKPASS:-}" ] && [ -x "$KAWORI_SUDO_ASKPASS" ]; then
	export SUDO_ASKPASS="$KAWORI_SUDO_ASKPASS"
	export SUDO_ASKPASS_REQUIRE=force
fi
rm -rf "$HOME/.cache/dots-hyprland"
git clone --depth=1 https://github.com/end-4/dots-hyprland.git "$HOME/.cache/dots-hyprland"
cd "$HOME/.cache/dots-hyprland"
git submodule update --init --recursive
# With --force the helper normally ignores failures, but a failure prompt
# cannot read from a non-interactive stdin. Treat failures as ignored so the
# rest of the install still runs; the final validation below catches breakage.
python3 - <<'PY'
from pathlib import Path
path = Path("sdata/lib/functions.sh")
text = path.read_text()
old = 'local p; read -p " [R/e/i]: " p'
new = 'local p; if $ask; then read -p " [R/e/i]: " p; else p=i; fi'
path.write_text(text.replace(old, new))
PY
./setup install --force --skip-allgreeting --skip-sysupdate \
  --skip-plasmaintg --skip-backup --skip-allsetups
EOF
	chmod 755 "$script"
	if target_chroot timeout 7200 runuser -u "$USERNAME" -- env \
		HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_CACHE_HOME="$home/.cache" \
		XDG_DATA_HOME="$home/.local/share" XDG_STATE_HOME="$home/.local/state" \
		XDG_RUNTIME_DIR="/tmp" \
		KAWORI_SUDO_ASKPASS="${KAWORI_ASKPASS_PATH:-}" \
		PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
		bash /tmp/kawori-end4-setup.sh; then
		hypr_finish_end4
		if target_chroot test -x /usr/bin/qs &&
			[ -d "$KAWORI_TARGET/home/$USERNAME/.config/quickshell/ii" ]; then
			hypr_remove_fallback_config
			ok "end-4 / illogical-impulse installed"
		else
			warn "end-4 finished but the shell is incomplete; run kawori-hyprland-setup later (see /var/log/kawori-install.log)"
			hypr_write_fallback_config
		fi
	else
		warn "end-4 setup did not finish; run kawori-hyprland-setup in Hyprland to retry (see /var/log/kawori-install.log)"
		hypr_write_fallback_config
	fi
	rm -f "$script"
}

hypr_install_caelestia() {
	local home="/home/$USERNAME"
	# caelestia-cli is in the AUR. rei builds it as the target user and uses
	# sudo only for the final libalpm transaction.
	if ! hypr_run_user bash -c 'rei -y -ai caelestia-cli'; then
		warn "caelestia-cli could not be built; run kawori-hyprland-setup in Hyprland to retry (see /var/log/kawori-install.log)"
		hypr_write_fallback_config
		return 0
	fi

	# Use yay-bin from the Kawori repo instead of letting the Caelestia
	# installer compile paru from source. Fall back to the AUR if the
	# package is missing for some reason.
	hypr_run_user bash -c '
		command -v yay >/dev/null 2>&1 || rei -y -ai yay-bin
	' || warn "yay is not available; Caelestia will try to install an AUR helper"

	if target_chroot timeout 7200 runuser -u "$USERNAME" -- env \
		HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_CACHE_HOME="$home/.cache" \
		XDG_DATA_HOME="$home/.local/share" XDG_STATE_HOME="$home/.local/state" \
		XDG_RUNTIME_DIR="/tmp" \
		KAWORI_SUDO_ASKPASS="${KAWORI_ASKPASS_PATH:-}" \
		PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
		bash -c '
			if [ -n "${KAWORI_SUDO_ASKPASS:-}" ] && [ -x "$KAWORI_SUDO_ASKPASS" ]; then
				export SUDO_ASKPASS="$KAWORI_SUDO_ASKPASS"
				export SUDO_ASKPASS_REQUIRE=force
			fi
			caelestia install --noconfirm --aur-helper yay
		'; then
		# The Hanami scheme must live in caelestia-cli's package data.
		if [ -x "$KAWORI_TARGET/usr/bin/kawori-caelestia-scheme-install" ]; then
			target_chroot /usr/bin/kawori-caelestia-scheme-install ||
				warn "could not install the Hanami Caelestia scheme"
			# Pre-seed the scheme and wallpaper so the first Hyprland start
			# already uses Hanami; compositor-free commands only.
			hypr_run_user bash -lc '
				caelestia scheme set -n hanami -m dark
				caelestia wallpaper -f /usr/share/backgrounds/kawori/kawori-dark-3840x2160.png
			' >/dev/null 2>&1 ||
				warn "could not pre-seed the Caelestia Hanami scheme"
		fi
		hypr_remove_fallback_config
		hypr_add_theme_hook ".config/caelestia/hypr-user.lua"
		if [ -x "$KAWORI_TARGET/usr/bin/caelestia" ] &&
			[ -x "$KAWORI_TARGET/usr/bin/qs" ] &&
			[ -f "$KAWORI_TARGET/home/$USERNAME/.config/hypr/hyprland.lua" ]; then
			ok "Caelestia installed"
		else
			warn "Caelestia finished but the dotfiles are incomplete; run kawori-hyprland-setup later (see /var/log/kawori-install.log)"
			hypr_write_fallback_config
		fi
	else
		warn "Caelestia dotfiles did not finish; run kawori-hyprland-setup in Hyprland to retry (see /var/log/kawori-install.log)"
		hypr_write_fallback_config
	fi
}

install_hypr_shell() {
	[ "${PROFILE:-}" = hyprland ] || return 0
	if [ "${INSTALL_MODE:-online}" != online ]; then
		die "Hyprland is only available in online mode"
	fi
	case "${HYPR_SHELL:-caelestia}" in
		caelestia|end4) ;;
		*) die "unknown Hyprland shell: ${HYPR_SHELL:-}" ;;
	esac

	log "Preparing the Hyprland shell build environment"
	# These are required by the AUR/end-4 installers even when the shell
	# pulls most of its own dependencies.
	install_pkgs base-devel git curl jq rsync python uv

	# The shells build large C++/Qt code. A 4 GiB VM with the default
	# -j$(nproc) runs out of memory in quickshell-git, so cap parallel
	# jobs in the target's makepkg configuration.
	local jobs="${KAWORI_BUILD_JOBS:-2}" makepkg_conf
	makepkg_conf="$KAWORI_TARGET/etc/makepkg.conf"
	if [ -f "$makepkg_conf" ]; then
		if grep -q '^MAKEFLAGS=' "$makepkg_conf"; then
			sed -i "s|^MAKEFLAGS=.*|MAKEFLAGS=\"-j${jobs}\"|" "$makepkg_conf"
		else
			printf 'MAKEFLAGS="-j%s"\n' "$jobs" >> "$makepkg_conf"
		fi
		grep -q '^CMAKE_BUILD_PARALLEL_LEVEL=' "$makepkg_conf" ||
			printf 'export CMAKE_BUILD_PARALLEL_LEVEL=%s\n' "$jobs" >> "$makepkg_conf"
		grep -q '^CARGO_BUILD_JOBS=' "$makepkg_conf" ||
			printf 'export CARGO_BUILD_JOBS=%s\n' "$jobs" >> "$makepkg_conf"
	fi

	local sudoers="$KAWORI_TARGET/etc/sudoers.d/99-kawori-hyprland"
	mkdir -p "$KAWORI_TARGET/etc/sudoers.d"
	# `sudo -v` still prompts when the user is also in wheel (whose entry
	# requires a password) unless verifypw is relaxed for this temporary run.
	# rei validates sudo with -v before installing AUR build dependencies.
	printf 'Defaults:%s verifypw=never\n%s ALL=(ALL) NOPASSWD: ALL\n' \
		"$USERNAME" "$USERNAME" > "$sudoers"
	chmod 440 "$sudoers"

	# If the temporary rule is not honoured (for example a sudoers
	# drop-in parser difference), feed the known install password through
	# SUDO_ASKPASS so the upstream installers never block on a TTY.
	if [ -n "${USER_PASSWORD:-}" ]; then
		if ! target_run_user "$USERNAME" sudo -n true >/dev/null 2>&1; then
			warn "temporary sudo rule is not active; using an askpass helper"
		fi
		# Set this unconditionally: a working timestamp can expire during
		# the long AUR builds, and askpass is not used when NOPASSWD applies.
		hypr_sudo_askpass_setup
	fi

	mkdir -p "$KAWORI_TARGET/etc/kawori" \
		"$KAWORI_TARGET/home/$USERNAME/.cache" \
		"$KAWORI_TARGET/home/$USERNAME/.config" \
		"$KAWORI_TARGET/home/$USERNAME/.local/share" \
		"$KAWORI_TARGET/home/$USERNAME/.local/state"
	target_chroot chown -R "$USERNAME:$USERNAME" "/home/$USERNAME"
	printf '%s\n' "$HYPR_SHELL" > "$KAWORI_TARGET/etc/kawori/hyprland-shell"

	case "$HYPR_SHELL" in
		end4) hypr_install_end4 ;;
		caelestia) hypr_install_caelestia ;;
	esac

	# Refresh the intermediate log so AUR/end-4 failures are visible even if a
	# later bootloader step aborts the install.
	copy_install_log

	rm -f "$sudoers"
	hypr_sudo_askpass_cleanup
}

# Remove the temporary sudoers file even if the installer aborts later.
hypr_cleanup() {
	rm -f "${KAWORI_TARGET:-/mnt}/etc/sudoers.d/99-kawori-hyprland" 2>/dev/null || true
	hypr_sudo_askpass_cleanup
}
