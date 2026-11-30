#!/usr/bin/env bash
# Verify the built Kawori xbps repo: packages, signatures, key and index.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
REPO="$ROOT/build/repo"
XBPS="$ROOT/vendor/xbps-static/usr/bin"

[ -d "$REPO" ] || { echo "missing $REPO; run ./scripts/build-packages.sh" >&2; exit 1; }
[ -x "$XBPS/xbps-query" ] || { echo "missing static XBPS; run ./scripts/fetch-upstream.sh" >&2; exit 1; }

shopt -s nullglob
pkgs=("$REPO"/*.xbps)
[ "${#pkgs[@]}" -gt 0 ] || { echo "no packages in $REPO" >&2; exit 1; }

echo "==> packages: ${#pkgs[@]}"
for pkg in "${pkgs[@]}"; do
	[ -f "$pkg.sig2" ] || { echo "unsigned package: $pkg" >&2; exit 1; }
done
echo "all packages have .sig2 signatures"

keys=("$ROOT/build/keys"/*.plist)
[ "${#keys[@]}" -gt 0 ] || { echo "no public key in build/keys" >&2; exit 1; }
echo "public key: $(basename "${keys[0]}")"

echo "==> querying repo"
"$XBPS/xbps-query" -r / -R --repository="$REPO" -s kawori-base >/dev/null
"$XBPS/xbps-query" -r / -R --repository="$REPO" -s openrc >/dev/null
echo "repo query OK"
