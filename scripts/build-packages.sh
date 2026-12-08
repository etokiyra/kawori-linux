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

# Third-party sonames used by the Hyprland stack.  void-packages maps shlibs to
# package providers; add the Hyprland entries when the stack is present.
SHLIB_EXTRA="$ROOT/scripts/hyprland-void.shlibs"
if [ -f "$SHLIB_EXTRA" ]; then
	while read -r soname pkg; do
		[ -n "$soname" ] || continue
		grep -q "^${soname} " "$VP/common/shlibs" || printf '%s %s\n' "$soname" "$pkg" >> "$VP/common/shlibs"
	done < "$SHLIB_EXTRA"
fi

if [ -n "${KAWORI_PACKAGES:-}" ]; then
	PKGS="$KAWORI_PACKAGES"
else
	PKGS="$(sed -e 's/#.*//' -e 's/[[:space:]]//g' "$ROOT/packages/BUILD_ORDER" | grep -v '^$')"
fi

log "building: $(echo "$PKGS" | tr '\n' ' ')"
cd "$VP"
for pkg in $PKGS; do
	log "building package: $pkg"
	# -f forces the package stage even when the builddir already exists.
	./xbps-src -f pkg "$pkg"
done

log "collecting packages"
shopt -s nullglob
built=("$VP"/hostdir/binpkgs/*.xbps)
shopt -u nullglob
[ "${#built[@]}" -gt 0 ] || { echo "no packages were produced" >&2; exit 1; }
cp -f "${built[@]}" "$REPO"/
for sig in "$VP"/hostdir/binpkgs/*.xbps.sig; do
	[ -e "$sig" ] && cp -f "$sig" "$REPO"/
done

log "indexing $REPO (forcing hash refresh)"
# -f is required: rebuilt packages keep the same pkgver, and without it
# xbps-rindex skips them, leaving stale filename-sha256 entries.
"$ROOT/vendor/xbps-static/usr/bin/xbps-rindex" -a -f "$REPO"/*.xbps

# XBPS ignores unsigned repositories, so even the dev repo must be signed.
# Production should set KAWORI_SIGN_KEY to a passphrase-protected key.
SIGN_KEY="${KAWORI_SIGN_KEY:-$ROOT/build/keys/kawori-dev.pem}"
if [ ! -f "$SIGN_KEY" ]; then
	log "generating dev signing key: $SIGN_KEY"
	mkdir -p "$(dirname "$SIGN_KEY")"
	ssh-keygen -q -t rsa -b 4096 -m PEM -N "" -f "$SIGN_KEY"
fi

log "signing repository and packages"
"$ROOT/vendor/xbps-static/usr/bin/xbps-rindex" --sign --force \
	--signedby "Kawori Linux" --privkey "$SIGN_KEY" "$REPO"
rm -f "$REPO"/*.xbps.sig2
"$ROOT/vendor/xbps-static/usr/bin/xbps-rindex" --sign-pkg \
	--privkey "$SIGN_KEY" "$REPO"/*.xbps

# Extract the public key in XBPS's <fingerprint>.plist form so mklive can
# preload it into the live/rootfs keyring before installing from our repo.
KEYROOT="$ROOT/build/keys/keyroot"
rm -rf "$KEYROOT"
mkdir -p "$KEYROOT"
yes | "$ROOT/vendor/xbps-static/usr/bin/xbps-install" -y -r "$KEYROOT" \
	-R "$REPO" -S >/dev/null 2>&1 || true
cp -f "$KEYROOT"/var/db/xbps/keys/*.plist "$ROOT/build/keys/" 2>/dev/null || true

log "done: $(find "$REPO" -maxdepth 1 -name '*.xbps' | wc -l) packages in $REPO"
