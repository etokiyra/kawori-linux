#!/usr/bin/env bash
# Build every Kawori PKGBUILD into build/repo and create a signed pacman repo.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
REPO="$ROOT/build/repo"
KEYS="$ROOT/build/keys"
GNUPGHOME="$KEYS/gnupg"
export GNUPGHOME

if [ "$(id -u)" -eq 0 ]; then
	echo "Do not run this as root; makepkg must run as a normal user." >&2
	exit 1
fi

command -v makepkg >/dev/null 2>&1 || { echo "missing makepkg" >&2; exit 1; }
command -v repo-add >/dev/null 2>&1 || { echo "missing repo-add" >&2; exit 1; }
command -v gpg >/dev/null 2>&1 || { echo "missing gpg" >&2; exit 1; }

log() { printf '==> %s\n' "$*"; }

mkdir -p "$REPO" "$GNUPGHOME"
chmod 700 "$GNUPGHOME"

# A development signing key is generated on first use. Production should set
# KAWORI_SIGN_KEY_FPR to an offline, passphrase-protected key.
KEYID_FILE="$KEYS/kawori-keyid"
if [ -n "${KAWORI_SIGN_KEY_FPR:-}" ]; then
	KEYID="$KAWORI_SIGN_KEY_FPR"
elif [ -s "$KEYID_FILE" ] && gpg --list-secret-keys "$(cat "$KEYID_FILE")" >/dev/null 2>&1; then
	KEYID="$(cat "$KEYID_FILE")"
else
	log "generating a Kawori development signing key"
	# --pinentry-mode loopback keeps this working on a headless build host.
	gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key \
		"Kawori Linux (package signing) <etokiyra@users.noreply.github.com>" \
		rsa4096 sign 0
	KEYID="$(gpg --list-keys --with-colons \
		"etokiyra@users.noreply.github.com" |
		awk -F: '/^fpr:/ {print $10; exit}')"
	[ -n "$KEYID" ] || { echo "could not determine signing key" >&2; exit 1; }
	printf '%s\n' "$KEYID" > "$KEYID_FILE"
fi
[ -n "$KEYID" ] || { echo "no signing key" >&2; exit 1; }
printf '%s\n' "$KEYID" > "$KEYID_FILE"
log "signing key: $KEYID"

log "cleaning $REPO"
rm -rf "$REPO"
mkdir -p "$REPO"

log "building packages"
for dir in "$ROOT"/packages/*/; do
	[ -f "$dir/PKGBUILD" ] || continue
	log "makepkg $(basename "$dir")"
	( cd "$dir" && PKGDEST="$REPO" makepkg -f --noconfirm --nodeps --nocheck )
	rm -rf "$dir/pkg" "$dir/src"
done

shopt -s nullglob
pkgs=("$REPO"/*.pkg.tar.*)
[ "${#pkgs[@]}" -gt 0 ] || { echo "no packages were produced" >&2; exit 1; }

log "signing ${#pkgs[@]} packages"
for pkg in "${pkgs[@]}"; do
	rm -f "$pkg.sig"
	gpg --batch --yes --detach-sign --no-armor --local-user "$KEYID" "$pkg"
done

log "creating repository index"
rm -f "$REPO"/kawori.db* "$REPO"/kawori.files*
repo-add --sign --key "$KEYID" "$REPO/kawori.db.tar.gz" "${pkgs[@]}"

# Export the public key next to the repo so the ISO and the installer can
# import it without a keyserver.
gpg --export --armor "$KEYID" > "$REPO/kawori.asc"
gpg --export "$KEYID" > "$REPO/kawori.gpg"
cp -f "$REPO/kawori.asc" "$KEYS/kawori.asc"

log "done: ${#pkgs[@]} packages in $REPO"
log "public key: $REPO/kawori.asc"
