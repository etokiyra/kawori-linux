#!/bin/sh
# Install the narrow NOPASSWD build helper used by the OpenCode e2e agent.
#
# Run once with sudo:
#   sudo ./scripts/priv/install-sudo-helper.sh
#
# This grants kawori (or SUDO_USER) the ability to run only
# `/usr/local/libexec/kawori-build-iso offline` and `... online` as root.
# It does not grant general sudo and does not store a password.
set -eu

[ "$(id -u)" -eq 0 ] || {
	echo "run this with sudo: sudo $0" >&2
	exit 1
}

SOURCE_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
REPO="$(cd "$SOURCE_DIR/../.." && pwd)"
HELPER=/usr/local/libexec/kawori-build-iso
SUDOERS=/etc/sudoers.d/50-kawori-build-iso
TARGET_USER="${SUDO_USER:-${KAWORI_USER:-}}"

[ -n "$TARGET_USER" ] || {
	echo "could not determine the user; set KAWORI_USER" >&2
	exit 1
}
id "$TARGET_USER" >/dev/null 2>&1 || {
	echo "unknown user: $TARGET_USER" >&2
	exit 1
}

command -v visudo >/dev/null 2>&1 || {
	echo "visudo is required" >&2
	exit 1
}

install -Dm755 "$SOURCE_DIR/kawori-build-iso" "$HELPER"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT HUP INT TERM
cat > "$tmp" <<EOF
Cmnd_Alias KAWORI_BUILD_ISO = \\
	$HELPER offline, \\
	$HELPER online

$TARGET_USER ALL=(root) NOPASSWD: KAWORI_BUILD_ISO
EOF
chmod 440 "$tmp"
visudo -cf "$tmp" >/dev/null
install -Dm440 "$tmp" "$SUDOERS"

printf 'Installed %s\n' "$HELPER"
printf 'Installed %s for %s\n' "$SUDOERS" "$TARGET_USER"
printf 'Test: sudo -n %s offline\n' "$HELPER"
