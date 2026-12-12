#!/usr/bin/env bash
# Fail on the copywriting tells listed in docs/voice.md.
# This is a blunt grep, not a style oracle. It catches the obvious stuff.
set -eu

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

if grep -InE "$pattern" "${files[@]}"; then
	printf '\nerror: voice check failed; rewrite the lines above\n' >&2
	exit 1
fi

echo "voice check: clean"
