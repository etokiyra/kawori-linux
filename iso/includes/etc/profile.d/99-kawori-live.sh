# shellcheck shell=sh
# Kawori live environment: after a root login, offer the installer once.
# Only on a local interactive terminal, never over SSH or in a non-interactive
# root shell started by a script.

if [ -f /etc/kawori-live ] &&
	[ "$(id -u)" -eq 0 ] &&
	[ -t 0 ] && [ -t 1 ] &&
	[ -z "${SSH_CONNECTION:-}" ] &&
	[ -z "${KAWORI_LIVE_PROMPTED:-}" ] &&
	command -v kawori-install >/dev/null 2>&1; then
	KAWORI_LIVE_PROMPTED=1
	export KAWORI_LIVE_PROMPTED

	printf '\nKawori Linux live environment.\n'
	printf 'Start the installer now? [Y/n] '
	answer=''
	read -r answer || answer=n
	case "$answer" in
		n|N|no|NO)
			printf 'Run kawori-install when you are ready.\n'
			;;
		*)
			printf '\n'
			kawori-install
			;;
	esac
fi
