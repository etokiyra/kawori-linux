#!/usr/bin/env bash
# Fail on the copywriting tells listed in docs/voice.md.
# This is a blunt grep, not a style oracle. It catches the obvious stuff.
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
cd "$ROOT"

files=(
	README.md
	ROADMAP.md
	CONTRIBUTING.md
	installer/README.md
	packages/kawori-branding/files/motd
	packages/kawori-branding/files/issue
	packages/kawori-branding/files/os-release
)
while IFS= read -r f; do
	files+=("$f")
done < <(find docs -maxdepth 1 -name '*.md' ! -name 'voice.md' -print)

pattern='seamless|effortless|empower|empowering|unleash|cutting-edge|next-generation|game-changing|unapologetic|whether you.re a beginner|whether you.re a power user|the code wins'

grep_status=0
grep -InE "$pattern" "${files[@]}" || grep_status=$?
case "$grep_status" in
	0)
		printf '\nerror: voice check failed; rewrite the lines above\n' >&2
		exit 1
		;;
	1) ;;
	*)
		printf 'error: grep failed with status %s\n' "$grep_status" >&2
		exit 1
		;;
esac

echo "voice check: clean"
