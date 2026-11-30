#!/usr/bin/env bash
# Build the Kawori overlay into build/repo.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# shellcheck source=../upstream/versions.env
. "$ROOT/upstream/versions.env"
VP="$ROOT/vendor/void-packages"
REPO="$ROOT/build/repo"

if [ "$(id -u)" -eq 0 ]; then
	echo "Do not run this as root; xbps-src builds as a normal user." >&2
	exit 1
fi
[ -d "$VP/srcpkgs" ] || { echo "missing $VP; run ./scripts/fetch-upstream.sh first" >&2; exit 1; }
[ -d "$VP/masterdir-${KAWORI_ARCH}" ] || {
	echo "missing masterdir; run ./scripts/bootstrap.sh first" >&2
	exit 1
}

export PATH="$ROOT/vendor/xbps-static/usr/bin:$PATH"
mkdir -p "$REPO"

log() { printf '==> %s\n' "$*"; }

log "copying overlay templates into $VP/srcpkgs"
while IFS= read -r pkgdir; do
	pkg="$(basename "$pkgdir")"
	[ -f "$pkgdir/template" ] || continue
	rm -rf "$VP/srcpkgs/$pkg"
	cp -a "$pkgdir" "$VP/srcpkgs/$pkg"
done < <(find "$ROOT/packages" -mindepth 1 -maxdepth 1 -type d)

PKGS="$(sed -e 's/#.*//' -e 's/[[:space:]]//g' "$ROOT/packages/BUILD_ORDER" | grep -v '^$')"
if [ "${KAWORI_EXPERIMENTAL:-0}" = "1" ]; then
	PKGS="$PKGS kawori-desktop-hyprland kawori-desktop-dwl"
fi

log "building: $(echo "$PKGS" | tr '\n' ' ')"
cd "$VP"
# shellcheck disable=SC2086
./xbps-src pkg $PKGS

log "collecting packages"
shopt -s nullglob
built=("$VP"/hostdir/binpkgs/*.xbps)
shopt -u nullglob
[ "${#built[@]}" -gt 0 ] || { echo "no packages were produced" >&2; exit 1; }
cp -f "${built[@]}" "$REPO"/
for sig in "$VP"/hostdir/binpkgs/*.xbps.sig; do
	[ -e "$sig" ] && cp -f "$sig" "$REPO"/
done

log "indexing $REPO"
"$ROOT/vendor/xbps-static/usr/bin/xbps-rindex" -a "$REPO"/*.xbps

if [ -n "${KAWORI_SIGN_KEY:-}" ]; then
	log "signing repository with $KAWORI_SIGN_KEY"
	"$ROOT/vendor/xbps-static/usr/bin/xbps-rindex" --sign \
		--signedby "Kawori Linux" --privkey "$KAWORI_SIGN_KEY" "$REPO"
	"$ROOT/vendor/xbps-static/usr/bin/xbps-rindex" --sign-pkg \
		--privkey "$KAWORI_SIGN_KEY" "$REPO"/*.xbps
else
	log "repository is unsigned (dev mode); set KAWORI_SIGN_KEY for production"
fi

log "done: $(find "$REPO" -maxdepth 1 -name '*.xbps' | wc -l) packages in $REPO"
