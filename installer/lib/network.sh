# shellcheck shell=bash
# Network checks and a small Wi-Fi helper for kawori-install.
if [ -n "${KAWORI_NETWORK_SH:-}" ]; then
	return 0
fi
KAWORI_NETWORK_SH=1

# Try the Kawori site first, then two independent HTTPS endpoints. A TCP
# connect is enough to prove DNS and routing; curl/wget are not guaranteed on
# the live image. Set KAWORI_NET_CHECK_HOSTS to override the list.
KAWORI_NET_CHECK_HOSTS="${KAWORI_NET_CHECK_HOSTS:-${KAWORI_NET_CHECK_HOST:-kaworilinux.org dl.kaworilinux.org github.com}}"

network_online() {
	local host
	for host in $KAWORI_NET_CHECK_HOSTS; do
		timeout 6 bash -c "exec 3<>/dev/tcp/${host}/443" 2>/dev/null &&
			return 0
	done
	return 1
}

network_diagnose() {
	local host resolved=0

	if ! ip route get 1.1.1.1 >/dev/null 2>&1; then
		warn "no default route; connect Ethernet or Wi-Fi, then retry"
		return 0
	fi

	for host in $KAWORI_NET_CHECK_HOSTS; do
		[[ "$host" =~ ^[0-9.]+$ ]] && resolved=1 && continue
		getent hosts "$host" >/dev/null 2>&1 && resolved=1
	done
	if [ "$resolved" -eq 0 ]; then
		warn "DNS lookup failed for $KAWORI_NET_CHECK_HOSTS; check the resolver or captive portal"
		return 0
	fi

	warn "TCP/443 failed for $KAWORI_NET_CHECK_HOSTS; a firewall or captive portal may be blocking online mode"
}

wifi_devices() {
	nmcli -t -f DEVICE,TYPE device status 2>/dev/null |
		awk -F: '$2 == "wifi" { print $1 }'
}

wifi_valid_ssid() {
	local ssid="$1"
	# A bash pattern sees embedded newlines; a line-oriented grep does not.
	if [[ "$ssid" == *[[:cntrl:]]* ]]; then
		warn "Wi-Fi SSID contains control characters; refusing to connect"
		return 1
	fi
	case "$ssid" in
		-*)
			warn "Wi-Fi SSID starting with '-' is not supported"
			return 1
			;;
	esac
	return 0
}

# Split SSID:SECURITY without treating nmcli's escaped \\: and \\\\ sequences
# as field separators. Results are returned in globals to preserve all bytes
# except the control characters rejected by wifi_valid_ssid.
wifi_parse_network_line() {
	local raw="$1" char ssid="" security="" escaped=0 split=0 i
	WIFI_PARSED_SSID=""
	WIFI_PARSED_SECURITY=""
	for ((i = 0; i < ${#raw}; i++)); do
		char="${raw:i:1}"
		if [ "$split" -eq 1 ]; then
			security+="$char"
		elif [ "$escaped" -eq 1 ]; then
			ssid+="$char"
			escaped=0
		elif [ "$char" = "\\" ]; then
			escaped=1
		elif [ "$char" = ":" ]; then
			split=1
		else
			ssid+="$char"
		fi
	done
	[ "$split" -eq 1 ] || return 1
	[ "$escaped" -eq 0 ] || ssid+="\\"
	WIFI_PARSED_SSID="$ssid"
	WIFI_PARSED_SECURITY="$security"
}

# Values that the NetworkManager keyfile parser cannot represent safely:
# backslashes are escapes, newlines are control data, and leading/trailing
# spaces are trimmed.
wifi_keyfile_unsafe() {
	local value="$1"
	case "$value" in
		*\\*|*$'\n'*|*$'\r'*) return 0 ;;
	esac
	[ "${value# }" = "$value" ] || return 0
	[ "${value% }" = "$value" ] || return 0
	return 1
}

# Connect with a WPA PSK without putting the password on the nmcli command
# line. The keyfile lives in a private temporary directory that is removed in
# every path; the loaded connection itself stays in NetworkManager.
wifi_connect_psk() {
	local ssid="$1" password="$2" tmpdir="" keyfile conn_id
	if wifi_keyfile_unsafe "$ssid" || wifi_keyfile_unsafe "$password"; then
		tmpdir=""
	else
		tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/kawori-wifi.XXXXXX")" || tmpdir=""
	fi
	if [ -n "$tmpdir" ]; then
		conn_id="kawori-install-$$"
		keyfile="$tmpdir/$conn_id.nmconnection"
		(
			umask 077
			cat > "$keyfile" <<EOF
[connection]
id=$conn_id
type=wifi
autoconnect=false

[wifi]
mode=infrastructure
ssid=$ssid

[wifi-security]
key-mgmt=wpa-psk
psk=$password

[ipv4]
method=auto

[ipv6]
method=auto
EOF
		)
		chmod 600 "$keyfile"
		if nmcli connection load "$keyfile" >/dev/null 2>&1 &&
			nmcli connection up id "$conn_id" >/dev/null; then
			rm -rf "$tmpdir"
			return 0
		fi
		rm -rf "$tmpdir"
		nmcli connection delete "$conn_id" >/dev/null 2>&1 || true
		warn "could not connect with a keyfile; falling back to nmcli device wifi connect"
	fi
	# Keep the secret out of argv even for values the keyfile parser cannot
	# represent. printf is a bash builtin; nmcli reads the PSK from stdin.
	printf '%s\n' "$password" | nmcli --ask device wifi connect "$ssid"
}

wifi_connect() {
	local ssid choice password security i line
	local -a ssids=() securities=()
	local -A seen_ssids=()

	command -v rfkill >/dev/null 2>&1 && rfkill unblock wifi >/dev/null 2>&1 || true
	nmcli radio wifi on >/dev/null 2>&1 || true
	log "Scanning for Wi-Fi networks"
	nmcli device wifi rescan >/dev/null 2>&1 || true
	sleep 2

	while IFS= read -r line; do
		[ -n "$line" ] || continue
		wifi_parse_network_line "$line" || continue
		ssid="$WIFI_PARSED_SSID"
		security="$WIFI_PARSED_SECURITY"
		[ -n "$ssid" ] || continue
		[ -z "${seen_ssids[$ssid]+x}" ] || continue
		seen_ssids[$ssid]=1
		ssids+=("$ssid")
		securities+=("$security")
	done < <(nmcli -t -f SSID,SECURITY device wifi list 2>/dev/null)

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

	wifi_valid_ssid "$ssid" || return 1
	log "Connecting to $ssid"
	network_online && return 0
	if [ "$security" = "--" ] || [ -z "$security" ] || [ "$security" = "open" ]; then
		nmcli device wifi connect "$ssid" || return 1
	else
		password="$(prompt_secret "Wi-Fi password for $ssid")"
		wifi_connect_psk "$ssid" "$password" || return 1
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
