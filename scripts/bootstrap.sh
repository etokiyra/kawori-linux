#!/usr/bin/env bash
# Bootstrap the xbps-src masterdir.  Runs as the normal user.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# shellcheck source=../upstream/versions.env
. "$ROOT/upstream/versions.env"
VP="$ROOT/vendor/void-packages"

if [ "$(id -u)" -eq 0 ]; then
	echo "Do not run this as root; xbps-src builds as a normal user." >&2
	exit 1
fi

[ -d "$VP" ] || { echo "missing $VP; run ./scripts/fetch-upstream.sh first" >&2; exit 1; }
[ -x "$ROOT/vendor/xbps-static/usr/bin/xbps-install" ] || {
	echo "missing static XBPS; run ./scripts/fetch-upstream.sh first" >&2
	exit 1
}

export PATH="$ROOT/vendor/xbps-static/usr/bin:$PATH"
cd "$VP"

if [ ! -d "masterdir-${KAWORI_ARCH}" ]; then
	echo "==> bootstrapping xbps-src masterdir-${KAWORI_ARCH}"
	./xbps-src binary-bootstrap
else
	echo "==> masterdir-${KAWORI_ARCH} already exists"
fi

echo "xbps-src is ready. Next: ./scripts/build-packages.sh"
