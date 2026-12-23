#!/usr/bin/env bash
# Kawori installed-system smoke test.
#
# Read-only: it does not install, remove or reconfigure anything.
# Run it as the desktop user (it asks for sudo once for root-only checks):
#
#   ssh -t -p 2222 test@127.0.0.1 'bash -s' < scripts/vm/smoke-test.sh
#
# or copy it into the guest and run:
#
#   bash /tmp/kawori-smoke-test.sh
set -u
set -o pipefail

JSON_PATH="${KAWORI_SMOKE_JSON:-}"
while [ "$#" -gt 0 ]; do
	case "$1" in
		--json)
			if [ "$#" -ge 2 ] && [ "${2#-}" = "$2" ]; then
				JSON_PATH="$2"
				shift 2
			else
				JSON_PATH=/tmp/kawori-smoke.json
				shift
			fi
			;;
		--json=*) JSON_PATH="${1#--json=}"; shift ;;
		-h|--help)
			cat <<'EOF'
usage: smoke-test.sh [--json [FILE]]

  --json [FILE]  also write machine-readable results (default /tmp/kawori-smoke.json)
EOF
			exit 0
			;;
		*) echo "unknown option: $1" >&2; exit 2 ;;
	esac
done

PASS=0
WARN=0
FAIL=0
REQUIRE_SESSION="${KAWORI_SMOKE_REQUIRE_SESSION:-0}"
CURRENT_SECTION="general"
declare -a RESULTS=()

json_escape() {
	local s="$1"
	s="${s//\\/\\\\}"
	s="${s//\"/\\\"}"
	s="${s//$'\n'/\\n}"
	s="${s//$'\r'/\\r}"
	s="${s//$'\t'/\\t}"
	printf '%s' "$s"
}

record() {
	local status="$1"
	shift
	RESULTS+=("{\"status\":\"$status\",\"section\":\"$(json_escape "$CURRENT_SECTION")\",\"message\":\"$(json_escape "$*")\"}")
}

section() { CURRENT_SECTION="$*"; printf '\n== %s ==\n' "$*"; }
ok() { PASS=$((PASS + 1)); record pass "$*"; printf '  ok    %s\n' "$*"; }
warn() { WARN=$((WARN + 1)); record warn "$*"; printf '  warn  %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); record fail "$*"; printf '  fail  %s\n' "$*"; }
session_problem() {
	if [ "$REQUIRE_SESSION" = 1 ]; then
		fail "$@"
	else
		warn "$@"
	fi
}
note() { printf '        %s\n' "$*"; }

write_json() {
	[ -n "$JSON_PATH" ] || return 0
	local status=pass joined="" result
	[ "$FAIL" -gt 0 ] && status=fail
	for result in "${RESULTS[@]}"; do
		[ -n "$joined" ] && joined+=,
		joined+="$result"
	done
	mkdir -p "$(dirname "$JSON_PATH")" 2>/dev/null || true
	if ! {
		printf '{"schema":"kawori-smoke-v1","generated_at":"%s","host":"%s","user":"%s","status":"%s","counts":{"pass":%d,"warn":%d,"fail":%d},"results":[%s]}\n' \
			"$(date -Is)" "$(hostname 2>/dev/null || echo unknown)" \
			"${TARGET_USER:-unknown}" "$status" "$PASS" "$WARN" "$FAIL" "$joined"
	} > "$JSON_PATH"; then
		printf 'smoke-test: could not write %s\n' "$JSON_PATH" >&2
	fi
}

have() { command -v "$1" >/dev/null 2>&1; }

run_shell() {
	local desc="$1" cmd="$2" out
	if out="$(bash -c "$cmd" 2>&1)"; then
		ok "$desc"
		[ -n "$out" ] && printf '%s\n' "$out" | head -3 | sed 's/^/        /'
	else
		fail "$desc"
		[ -n "$out" ] && printf '%s\n' "$out" | tail -5 | sed 's/^/        /'
	fi
}

if [ "$(id -u)" -eq 0 ]; then
	SUDO=""
	TARGET_USER="${SUDO_USER:-root}"
else
	TARGET_USER="${USER:-$(id -un)}"
	if sudo -v >/dev/null 2>&1; then
		SUDO="sudo"
	else
		SUDO=""
	fi
fi
UID_NUM="$(id -u "$TARGET_USER" 2>/dev/null || id -u)"
IS_ROOT=0
[ "$(id -u)" -eq 0 ] && IS_ROOT=1

# Over SSH there is no WAYLAND_DISPLAY/signature in the environment. Pick up
# the running Hyprland instance so hyprctl checks work from a remote shell.
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"
if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] &&
	[ -d "$XDG_RUNTIME_DIR/hypr" ]; then
	HYPRLAND_INSTANCE_SIGNATURE="$(ls -1t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null |
		head -1)"
	[ -n "$HYPRLAND_INSTANCE_SIGNATURE" ] &&
		export HYPRLAND_INSTANCE_SIGNATURE
fi

root_run() {
	if [ "$IS_ROOT" -eq 1 ]; then
		"$@"
	elif [ -n "$SUDO" ]; then
		$SUDO "$@"
	else
		return 1
	fi
}

user_run() {
	if [ "$IS_ROOT" -eq 1 ]; then
		runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR="/run/user/$UID_NUM" "$@"
	else
		env XDG_RUNTIME_DIR="/run/user/$UID_NUM" "$@"
	fi
}

printf 'Kawori smoke test\n'
printf '  user: %s (uid %s)\n' "$TARGET_USER" "$UID_NUM"
printf '  time: %s\n' "$(date -Is)"

section "System"
grep -E '^(NAME|VERSION|ID|PRETTY_NAME)=' /etc/os-release 2>/dev/null | sed 's/^/  /'
printf '  kernel:  %s\n' "$(uname -r)"
printf '  machine: %s\n' "$(uname -m)"
printf '  host:    %s\n' "$(hostname)"
printf '  cmdline: %s\n' "$(cat /proc/cmdline)"
if [ -d /sys/firmware/efi ]; then ok "booted via UEFI"; else warn "booted via BIOS/legacy"; fi
if [ -e /run/openrc/softlevel ]; then ok "OpenRC is running"; else fail "OpenRC softlevel missing"; fi

section "Disks and filesystems"
findmnt -no SOURCE,FSTYPE,SIZE,USED,AVAIL / 2>/dev/null | sed 's/^/  /'
findmnt -no SOURCE,FSTYPE,SIZE,USED,AVAIL /boot 2>/dev/null | sed 's/^/  /'
findmnt -no SOURCE,FSTYPE,SIZE,USED,AVAIL /boot/efi 2>/dev/null | sed 's/^/  /'
printf '  lsblk:\n'
lsblk -f 2>/dev/null | sed 's/^/    /'
run_shell "more than 1 GiB free on /" \
	"[ \$(df -Pm / | awk 'NR==2{print \$4}') -gt 1024 ]"
run_shell "swap is active" "swapon --show=NAME --noheadings | grep -q ."
free -h | sed 's/^/  /'

section "Packages"
run_shell "pacman database is consistent" "pacman -Dk"
qk_status=0
if [ "$IS_ROOT" -eq 1 ] || [ -n "$SUDO" ]; then
	root_run timeout 120 pacman -Qk >/dev/null 2>&1 || qk_status=$?
else
	timeout 120 pacman -Qk >/dev/null 2>&1 || qk_status=$?
fi
# pacman -Qk prints only per-package counts, so its tail is almost always
# healthy. When it fails, ask pacman -Qkk for the actual paths.
qk_problems=""
if [ "$qk_status" -ne 0 ]; then
	if [ "$IS_ROOT" -eq 1 ] || [ -n "$SUDO" ]; then
		qk_detail="$(root_run timeout 600 pacman -Qkk 2>&1)" || true
	else
		qk_detail="$(timeout 600 pacman -Qkk 2>&1)" || true
	fi
	qk_problems="$(printf '%s\n' "$qk_detail" |
		grep -E 'No such file or directory|^warning: .*missing' || true)"
	if grep -q hypervisor /proc/cpuinfo 2>/dev/null; then
		qk_problems="$(printf '%s\n' "$qk_problems" |
			grep -v '/etc/runlevels/boot/hwclock' || true)"
	fi
fi
if [ -n "$qk_problems" ]; then
	warn "pacman -Qk reported missing files (status $qk_status)"
	printf '%s\n' "$qk_problems" | head -20 | sed 's/^/        /'
elif [ "$qk_status" -ne 0 ]; then
	note "pacman -Qk exited $qk_status with no missing files"
else
	ok "installed files are present"
fi
run_shell "kawori-base installed" "pacman -Q kawori-base"
run_shell "rei installed" "pacman -Q rei"
run_shell "kawori repo visible" "pacman -Sl kawori | grep -q ."
orphans="$(pacman -Qdtq 2>/dev/null || true)"
if [ -n "$orphans" ]; then
	warn "orphaned dependency packages: $(printf '%s\n' "$orphans" | wc -l)"
	printf '%s\n' "$orphans" | head -10 | sed 's/^/        /'
else
	ok "no orphaned dependency packages"
fi
if grep -q '^\[kawori\]' /etc/pacman.conf 2>/dev/null; then
	ok "kawori repo configured"
	grep -A4 '^\[kawori\]' /etc/pacman.conf 2>/dev/null | sed 's/^/  /'
else
	fail "kawori repo missing from /etc/pacman.conf"
fi
repo_first_server="$(awk '
	$0 == "[kawori]" { inrepo = 1; next }
	/^\[/ { inrepo = 0 }
	inrepo && /^Server[[:space:]]*=/ { print $3; exit }
' /etc/pacman.conf 2>/dev/null)"
case "$repo_first_server" in
	http://*|https://*) ok "Kawori updates prefer the remote repository" ;;
	*) fail "Kawori update source is not remote-first: ${repo_first_server:-missing}" ;;
esac
[ -s /etc/pacman.d/gnupg/trustdb.gpg ] && ok "pacman keyring present" ||
	fail "pacman keyring missing"

section "rei"
run_shell "rei version" "rei -n -v"
run_shell "rei doctor" "rei -n doctor"
run_shell "rei search" "rei -n -f bash"
run_shell "rei info" "rei -n -q bash"
run_shell "rei files" "rei -n -p bash"
run_shell "rei list" "rei -n -l"
run_shell "rei AUR search" "rei -n -af yay"

section "Network"
ip -brief addr 2>/dev/null | sed 's/^/  /'
ip route 2>/dev/null | sed 's/^/  /'
run_shell "default route present" "ip route | grep -q '^default'"
run_shell "DNS resolution" "getent hosts archlinux.org"
run_shell "ICMP to 1.1.1.1" "ping -c1 -W2 1.1.1.1"
run_shell "HTTPS to archlinux.org" "curl -fsSI --max-time 8 https://archlinux.org"
run_shell "NetworkManager is running" "rc-service NetworkManager status"
nmcli device status 2>/dev/null | sed 's/^/  /'

section "OpenRC services"
rc-status --all 2>/dev/null | sed 's/^/  /'
for svc in dbus elogind NetworkManager chrony cronie acpid; do
	if root_run rc-service "$svc" status >/dev/null 2>&1; then
		ok "$svc running"
	else
		fail "$svc stopped"
	fi
done
for svc in bluetoothd sshd; do
	if root_run rc-service "$svc" status >/dev/null 2>&1; then
		ok "$svc running"
	elif [ "$svc" = bluetoothd ]; then
		warn "$svc stopped (optional or unavailable)"
	else
		note "sshd stopped (not enabled by default)"
	fi
done
for svc in lightdm sddm greetd ydotoold; do
	[ -e "/etc/init.d/$svc" ] || continue
	if root_run rc-service "$svc" status >/dev/null 2>&1; then
		ok "$svc running"
	else
		fail "$svc installed but not running"
	fi
done
if grep -q hypervisor /proc/cpuinfo 2>/dev/null; then
	for svc in qemu-guest-agent spice-vdagentd; do
		if root_run rc-service "$svc" status >/dev/null 2>&1 ||
			rc-service "$svc" status >/dev/null 2>&1; then
			ok "$svc running"
		else
			warn "$svc stopped (VM guest channel missing?)"
		fi
	done
fi

section "Session and desktop"
if have loginctl; then
	loginctl list-sessions --no-legend 2>/dev/null | sed 's/^/  /'
	sid="$(loginctl list-sessions --no-legend 2>/dev/null |
		awk -v u="$TARGET_USER" '$3 == u { print $1; exit }')"
	if [ -n "$sid" ]; then
		ok "login session for $TARGET_USER"
		loginctl show-session "$sid" -p Type -p Active -p Remote 2>/dev/null |
			sed 's/^/  /'
	else
		session_problem "no login session for $TARGET_USER"
	fi
else
	warn "loginctl is not available"
fi
ps -eo user,pid,comm,args 2>/dev/null |
	grep -E 'Xorg|Xwayland|Hyprland|hyprland|plasmashell|kwin|xfce4-session|lightdm|sddm|quickshell' |
	grep -v grep | head -10 | sed 's/^/  /'
[ -d /tmp/.X11-unix ] && ok "X11 socket directory present" ||
	warn "no /tmp/.X11-unix"
if pacman -Q kawori-rice >/dev/null 2>&1; then
	run_shell "Hanami rice assets present" "kawori-theme --check"
else
	note "kawori-rice is not installed; rice checks skipped"
fi

section "D-Bus session"
dbus_addr="${DBUS_SESSION_BUS_ADDRESS:-}"
if [ -z "$dbus_addr" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
	dbus_addr="unix:path=$XDG_RUNTIME_DIR/bus"
fi
if [ -z "$dbus_addr" ]; then
	for proc in Hyprland xfce4-session plasmashell cosmic-session cosmic-comp cinnamon cinnamon-session gnome-session-binary \
		mate-session lxqt-session; do
		sess_pid="$(pgrep -u "$UID_NUM" -x "$proc" 2>/dev/null | head -1)"
		[ -n "$sess_pid" ] && [ -r "/proc/$sess_pid/environ" ] || continue
		dbus_addr="$(tr '\0' '\n' < "/proc/$sess_pid/environ" |
			sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p' | head -1)"
		[ -n "$dbus_addr" ] && break
	done
fi
if [ -n "$dbus_addr" ]; then
	ok "graphical session bus address found"
	if user_run env DBUS_SESSION_BUS_ADDRESS="$dbus_addr" dbus-send --session --print-reply \
		--dest=org.freedesktop.DBus / org.freedesktop.DBus.ListNames \
		>/dev/null 2>&1; then
		ok "session bus reachable"
	else
		session_problem "session bus address exists but is not reachable"
	fi
else
	session_problem "could not find the graphical session bus address"
fi
if have Hyprland || have hyprctl; then
	if have hyprctl && hyprctl version >/dev/null 2>&1; then
		ok "Hyprland compositor responding"
		hyprctl version 2>/dev/null | head -2 | sed 's/^/  /'
	else
		session_problem "Hyprland is installed but hyprctl cannot reach a compositor"
	fi
	for tool in start-hyprland caelestia qs yay; do
		have "$tool" && ok "$tool installed"
	done
	[ -f /etc/greetd/config.toml ] && ok "greetd config present" ||
		warn "no /etc/greetd/config.toml"
	[ -f "$HOME/.config/hypr/custom/execs.lua" ] &&
		ok "end-4 custom execs present"
	[ -f "$HOME/.config/caelestia/hypr-user.lua" ] &&
		ok "Caelestia user config present"
fi
[ -d "/run/user/$UID_NUM" ] && ok "user runtime directory present" ||
	session_problem "no /run/user/$UID_NUM"

section "Audio"
if [ -d "/run/user/$UID_NUM" ]; then
	if user_run wpctl status >/dev/null 2>&1; then
		ok "PipeWire/WirePlumber responding"
		user_run wpctl status 2>/dev/null | head -8 | sed 's/^/  /'
	else
		session_problem "wpctl failed (is the desktop session running?)"
	fi
	if have pactl; then
		if user_run pactl info >/dev/null 2>&1; then
			ok "PulseAudio compatibility responding"
		else
			session_problem "pactl failed"
		fi
	else
		note "pactl is not installed (PipeWire only)"
	fi
else
	warn "no user runtime directory; skipping audio checks"
fi

section "Hardware"
lspci -k 2>/dev/null | grep -A3 -E 'VGA|3D|Network' | sed 's/^/  /'
rfkill list 2>/dev/null | sed 's/^/  /'
if have bluetoothctl; then
	timeout 5 bluetoothctl show 2>/dev/null | head -8 | sed 's/^/  /'
fi

section "Boot"
if [ -d /sys/firmware/efi ]; then
	if [ "$IS_ROOT" -eq 1 ] || [ -n "$SUDO" ]; then
		root_run efibootmgr -v 2>/dev/null | head -20 | sed 's/^/  /'
	else
		warn "efibootmgr needs root"
	fi
fi
ls -l /boot/vmlinuz-* /boot/initramfs-* 2>/dev/null | sed 's/^/  /'
run_shell "GRUB config exists" "test -s /boot/grub/grub.cfg"
grep -E '^menuentry' /boot/grub/grub.cfg 2>/dev/null | sed 's/^/  /'

section "Errors and logs"
if [ "$IS_ROOT" -eq 1 ] || [ -n "$SUDO" ]; then
	errs="$(root_run dmesg --level=err,crit,alert,emerg 2>/dev/null |
		grep -vE 'TDX not supported|sgx: There are zero EPC sections' |
		tail -20)"
	if [ -n "$errs" ]; then
		warn "recent kernel errors"
		printf '%s\n' "$errs" | sed 's/^/  /'
	else
		ok "no recent kernel errors"
	fi
else
	warn "dmesg needs root"
fi
if [ -f /var/log/kawori-install.log ]; then
	ok "installer log present"
	run_shell "installer log is private" \
		"test \"\$(stat -c %a /var/log/kawori-install.log)\" = 600"
	run_shell "installer log includes the bootloader stage" \
		"grep -q 'Installing GRUB' /var/log/kawori-install.log"
else
	warn "installer log missing"
fi
if [ -f /var/log/rc.log ]; then
	grep -iE 'error|failed' /var/log/rc.log 2>/dev/null | tail -10 |
		sed 's/^/  /'
fi

section "Summary"
printf '  pass: %d\n  warn: %d\n  fail: %d\n' "$PASS" "$WARN" "$FAIL"
write_json
[ -n "$JSON_PATH" ] && printf '  json: %s\n' "$JSON_PATH"
[ "$FAIL" -eq 0 ]
