# shellcheck shell=bash
# Network checks and a small Wi-Fi helper for kawori-install.
if [ -n "${KAWORI_NETWORK_SH:-}" ]; then
	return 0
fi
KAWORI_NETWORK_SH=1

KAWORI_NET_CHECK_HOST="${KAWORI_NET_CHECK_HOST:-repo-default.voidlinux.org}"

# A TCP connect is enough: the Void mirror must be reachable before XBPS can
# install anything.  bash is always present; curl/wget are not guaranteed on
# the live image.
network_online() {
	timeout 6 bash -c "exec 3<>/dev/tcp/${KAWORI_NET_CHECK_HOST}/443" \
		2>/dev/null
}

network_diagnose() {
	if ! ip route get 1.1.1.1 >/dev/null 2>&1; then
		warn "no default route; connect Ethernet or Wi-Fi first"
	elif [[ ! "$KAWORI_NET_CHECK_HOST" =~ ^[0-9.]+$ ]] &&
		! getent hosts "$KAWORI_NET_CHECK_HOST" >/dev/null 2>&1; then
		warn "DNS lookup for $KAWORI_NET_CHECK_HOST failed"
	else
		warn "TCP/443 to $KAWORI_NET_CHECK_HOST failed"
	fi
}

wifi_devices() {
	nmcli -t -f DEVICE,TYPE device status 2>/dev/null |
		awk -F: '$2 == "wifi" { print $1 }'
}

wifi_connect() {
	local ssid choice password security i
	local -a ssids=() securities=()

	command -v rfkill >/dev/null 2>&1 && rfkill unblock wifi >/dev/null 2>&1 || true
	nmcli radio wifi on >/dev/null 2>&1 || true
	log "Scanning for Wi-Fi networks"
	nmcli device wifi rescan >/dev/null 2>&1 || true
	sleep 2

	while IFS= read -r line; do
		[ -n "$line" ] || continue
		ssid="${line%%:*}"
		security="${line#*:}"
		ssids+=("$ssid")
		securities+=("$security")
	done < <(nmcli -t -f SSID,SECURITY device wifi list 2>/dev/null |
		awk -F: 'NF >= 2 && $1 != "" && !seen[$1]++')

	if [ "${#ssids[@]}" -eq 0 ]; then
		warn "no Wi-Fi networks found"
		return 1
	fi

	i=1
	for ssid in "${ssids[@]}"; do
		security="${securities[$((i - 1))]}"
		[ "$security" = "--" ] && security="open"
		printf '  %s%2d)%s %-32s %s\n' "$C_CYAN" "$i" "$C_RESET" \
			"$ssid" "$security" >&2
		i=$((i + 1))
	done

	printf '%sWi-Fi network (number or SSID):%s ' "$C_BOLD" "$C_RESET" >&2
	read -r choice
	[ -n "$choice" ] || return 1

	if [[ "$choice" =~ ^[0-9]+$ ]]; then
		if [ "$choice" -lt 1 ] || [ "$choice" -gt "${#ssids[@]}" ]; then
			warn "invalid network number"
			return 1
		fi
		ssid="${ssids[$((choice - 1))]}"
		security="${securities[$((choice - 1))]}"
	else
		ssid="$choice"
		security=""
	fi

	log "Connecting to $ssid"
	network_online && return 0
	if [ "$security" = "--" ] || [ -z "$security" ] || [ "$security" = "open" ]; then
		nmcli device wifi connect "$ssid" || return 1
	else
		password="$(prompt_secret "Wi-Fi password for $ssid")"
		nmcli device wifi connect "$ssid" password "$password" || return 1
	fi

	for i in $(seq 1 15); do
		network_online && return 0
		sleep 1
	done
	return 1
}

network_setup() {
	local choice

	if network_online; then
		log "Network is online"
		return 0
	fi

	warn "No internet connection detected."
	network_diagnose

	if ! command -v nmcli >/dev/null 2>&1; then
		warn "nmcli is not available; connect a cable or configure Wi-Fi manually"
		return 1
	fi

	if ! nmcli -t general status >/dev/null 2>&1; then
		if command -v rc-service >/dev/null 2>&1; then
			log "Starting NetworkManager"
			rc-service NetworkManager start >/dev/null 2>&1 || true
			sleep 2
		fi
	fi

	while :; do
		section "Network setup"
		if [ -n "$(wifi_devices)" ]; then
			printf '  %s1)%s connect to Wi-Fi\n' "$C_CYAN" "$C_RESET" >&2
		else
			printf '  %s-%s no Wi-Fi device detected\n' "$C_DIM" "$C_RESET" >&2
		fi
		printf '  %s2)%s open the NetworkManager TUI (nmtui)\n' \
			"$C_CYAN" "$C_RESET" >&2
		printf '  %s3)%s retry\n' "$C_CYAN" "$C_RESET" >&2
		printf '  %s4)%s abort\n' "$C_CYAN" "$C_RESET" >&2
		printf '%sChoice [3]:%s ' "$C_BOLD" "$C_RESET" >&2
		read -r choice
		[ -n "$choice" ] || choice=3

		case "$choice" in
			1)
				if [ -n "$(wifi_devices)" ]; then
					if wifi_connect; then
						return 0
					fi
					warn "could not connect"
				else
					warn "no Wi-Fi device detected; use Ethernet or nmtui"
				fi
				;;
			2)
				if command -v nmtui >/dev/null 2>&1; then
					nmtui || true
				else
					warn "nmtui is not installed"
				fi
				;;
			3)
				if network_online; then
					log "Network is online"
					return 0
				fi
				network_diagnose
				;;
			4)
				return 1
				;;
			*)
				warn "enter 1, 2, 3 or 4"
				;;
		esac
	done
}
