#!/usr/bin/env bash
# Local lint pass: shell syntax on tracked scripts, voice, optional ShellCheck,
# shfmt and namcap. CI runs the same checks where the tools exist.
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
cd "$ROOT"

have() { command -v "$1" >/dev/null 2>&1; }
warn() { printf 'warning: %s\n' "$*" >&2; }
note() { printf '  %s\n' "$*"; }

status=0

printf '== voice ==\n'
if ! ./scripts/check-voice.sh; then
	status=1
fi

printf '\n== shell syntax ==\n'
if ! git rev-parse --git-dir >/dev/null 2>&1; then
	warn "not a git checkout; cannot list tracked files"
	exit 1
fi
syntax_files=0
while IFS= read -r -d '' f; do
	[ -f "$f" ] || continue
	first="$(head -n 1 "$f" 2>/dev/null || true)"
	case "$first" in
		'#!'*bash*) interp=bash ;;
		'#!'*dash*) interp=sh ;;
		'#!'*'/sh') interp=sh ;;
		'#!'*' sh') interp=sh ;;
		'#!'*openrc-run*) interp=sh ;;
		'# shellcheck shell=bash'*) interp=bash ;;
		'# shellcheck shell=sh'*|'# shellcheck shell=dash'*) interp=sh ;;
		*)
			case "$f" in
				*.initd|*.sh) interp=sh ;;
				*) continue ;;
			esac
			;;
	esac
	"$interp" -n "$f"
	syntax_files=$((syntax_files + 1))
	if have shellcheck; then
		if ! shellcheck -S error -s "$interp" "$f"; then
			status=1
		fi
	fi
done < <(git ls-files -z)
note "checked $syntax_files files"
if ! have shellcheck; then
	warn "shellcheck not installed; syntax only"
fi

if have shfmt; then
	printf '\n== shfmt ==\n'
	while IFS= read -r -d '' f; do
		[ -f "$f" ] || continue
		case "$f" in
			*.sh|*.bash)
				if ! shfmt -d -s "$f"; then
					status=1
				fi
				;;
		esac
	done < <(git ls-files -z)
else
	warn "shfmt not installed; formatting not checked"
fi

if have namcap; then
	printf '\n== namcap ==\n'
	for pkgbuild in packages/*/PKGBUILD; do
		[ -f "$pkgbuild" ] || continue
		if ! namcap "$pkgbuild"; then
			status=1
		fi
	done
else
	warn "namcap not installed; PKGBUILDs not checked"
fi

printf '\n'
if [ "$status" -eq 0 ]; then
	printf 'test-lint: clean\n'
else
	printf 'test-lint: failed\n' >&2
fi
exit "$status"
