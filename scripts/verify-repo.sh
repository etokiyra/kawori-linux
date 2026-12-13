#!/usr/bin/env bash
# Verify the signed Kawori pacman repository: packages, signatures and index.
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
REPO="$ROOT/build/repo"
KEYS="$ROOT/build/keys"
KEYID_FILE="$KEYS/kawori-keyid"

[ -d "$REPO" ] || { echo "missing $REPO; run ./scripts/build-packages.sh" >&2; exit 1; }
[ -f "$REPO/kawori.db.tar.gz" ] || { echo "missing repo index; run ./scripts/build-packages.sh" >&2; exit 1; }
[ -s "$KEYID_FILE" ] || { echo "missing $KEYID_FILE" >&2; exit 1; }
KEYID="$(cat "$KEYID_FILE")"
export GNUPGHOME="$KEYS/gnupg"

shopt -s nullglob
pkgs=("$REPO"/*.pkg.tar.zst)
[ "${#pkgs[@]}" -gt 0 ] || { echo "no packages in $REPO" >&2; exit 1; }

echo "==> packages: ${#pkgs[@]}"
for pkg in "${pkgs[@]}"; do
	[ -f "$pkg.sig" ] || { echo "unsigned package: $pkg" >&2; exit 1; }
	gpg --quiet --verify "$pkg.sig" "$pkg" >/dev/null 2>&1 ||
		{ echo "bad signature: $pkg" >&2; exit 1; }
done
echo "all package signatures OK"

for f in kawori.db.tar.gz kawori.files.tar.gz; do
	[ -f "$REPO/$f.sig" ] || { echo "unsigned index: $f" >&2; exit 1; }
	gpg --quiet --verify "$REPO/$f.sig" "$REPO/$f" >/dev/null 2>&1 ||
		{ echo "bad index signature: $f" >&2; exit 1; }
done
echo "repository signatures OK"

# Every package file must have a matching directory entry in the database.
db_list="$(mktemp)"
trap 'rm -f "$db_list"' EXIT
bsdtar -tf "$REPO/kawori.db.tar.gz" | sed 's:/$::' | sort -u > "$db_list"
for pkg in "${pkgs[@]}"; do
	info="$(bsdtar -xOf "$pkg" .PKGINFO 2>/dev/null | \
		awk -F' = ' '/^pkgname = /{n=$2} /^pkgver = /{v=$2} END{print n "-" v}')"
	[ -n "$info" ] || { echo "cannot read package metadata: $pkg" >&2; exit 1; }
	grep -qx "$info" "$db_list" ||
		{ echo "package missing from database: $info" >&2; exit 1; }
done
echo "database entries match package files"

# The public key must be importable and match the signing key.
key_info="$(gpg --quiet --with-colons --import-options show-only --import \
	"$REPO/kawori.asc" 2>/dev/null)" ||
	{ echo "kawori.asc is not a valid public key" >&2; exit 1; }
fpr="$(printf '%s\n' "$key_info" | awk -F: '/^fpr:/ {print $10; exit}')"
[ -n "$fpr" ] || { echo "could not read a fingerprint from kawori.asc" >&2; exit 1; }
norm_fpr="$(printf '%s' "$fpr" | tr '[:lower:]' '[:upper:]' | sed 's/^0X//')"
norm_keyid="$(printf '%s' "$KEYID" | tr '[:lower:]' '[:upper:]' | sed 's/^0X//')"
[ -n "$norm_keyid" ] || { echo "empty signing key id" >&2; exit 1; }
case "$norm_fpr" in
	*"$norm_keyid"*) ;;
	*) echo "kawori.asc ($fpr) does not match the signing key $KEYID" >&2; exit 1 ;;
esac
echo "public key OK ($KEYID)"
