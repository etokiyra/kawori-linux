#!/usr/bin/env bash
# Build the self-contained offline package repository for the no-desktop ISO.
#
# The repo contains the Artix base, the no-desktop profile and their complete
# dependency closure. It is intentionally separate from build/repo: the normal
# Kawori repo stays small and is always shipped, while this bundle is only
# copied into the offline ISO.
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
REPO="$ROOT/build/repo"
OUT="$ROOT/build/offline"
WORK="$ROOT/build/offline-work"
KEYS="$ROOT/build/keys"
GNUPGHOME="$KEYS/gnupg"
KEYID_FILE="$KEYS/kawori-keyid"
export GNUPGHOME

WITH_FIRMWARE="${KAWORI_OFFLINE_FIRMWARE:-1}"

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[ -f "$REPO/kawori.db.tar.gz" ] || die "missing $REPO/kawori.db.tar.gz; run make packages first"
[ -s "$KEYID_FILE" ] || die "missing $KEYID_FILE; run make packages first"
[ -f /etc/pacman.conf ] || die "no /etc/pacman.conf on this build host"
command -v repo-add >/dev/null 2>&1 || die "missing repo-add"
command -v fakeroot >/dev/null 2>&1 || die "missing fakeroot (install base-devel)"

KEYID="$(cat "$KEYID_FILE")"

log "collecting the no-desktop package set"
pkgs=(base openrc elogind-openrc dbus-openrc linux-lts grub efibootmgr)
if [ "$WITH_FIRMWARE" -eq 1 ]; then
	pkgs+=(linux-firmware)
fi
# The installer auto-detects VMs and enables these guest services.
pkgs+=(spice-vdagent spice-vdagent-openrc qemu-guest-agent qemu-guest-agent-openrc)
while IFS= read -r pkg; do
	[ -n "$pkg" ] && pkgs+=("$pkg")
done < <(
	sed -e 's/#.*//' -e 's/[[:space:]]//g' \
		"$ROOT/installer/profiles/common.list" \
		"$ROOT/installer/profiles/none.list" |
		grep -v '^$'
)

rm -rf "$OUT" "$WORK"
mkdir -p "$OUT" "$WORK/root" "$WORK/db" "$WORK/cache"

conf="$WORK/pacman.conf"
cp -f /etc/pacman.conf "$conf"
# Drop any existing kawori stanza so the local snapshot is the only one.
sed -i '/^\[kawori\]/,/^$/d' "$conf"
cat >> "$conf" <<EOF

[kawori]
SigLevel = Never
Server = file://$REPO
EOF

if [ "$(id -u)" -eq 0 ]; then
	pacman_cmd=(pacman)
else
	pacman_cmd=(fakeroot -- pacman)
fi

log "syncing the build-host repositories"
"${pacman_cmd[@]}" --root "$WORK/root" \
	--dbpath "$WORK/db" --cachedir "$WORK/cache" \
	--config "$conf" -Sy --noconfirm --disable-sandbox

log "downloading ${#pkgs[@]} requested packages and their dependencies"
"${pacman_cmd[@]}" --root "$WORK/root" \
	--dbpath "$WORK/db" --cachedir "$WORK/cache" \
	--config "$conf" -Sw --noconfirm --needed --disable-sandbox \
	"${pkgs[@]}"

log "copying packages into $OUT"
shopt -s nullglob
packages=("$WORK/cache"/*.pkg.tar.*)
[ "${#packages[@]}" -gt 0 ] || die "pacman downloaded no packages"
for pkg in "${packages[@]}"; do
	cp -f "$pkg" "$OUT/"
done

# file:// packages are not always copied into the cache. Resolve the package
# names again and copy only the Kawori packages in the dependency closure; do
# not pull every desktop metapackage or the rice into the offline bundle.
mapfile -t resolved < <(
	"${pacman_cmd[@]}" --root "$WORK/root" \
		--dbpath "$WORK/db" --cachedir "$WORK/cache" \
		--config "$conf" -Sp --print-format '%n' "${pkgs[@]}" 2>/dev/null
)
for name in "${resolved[@]}"; do
	for pkg in "$REPO/$name"-*.pkg.tar.zst; do
		[ -f "$pkg" ] || continue
		cp -f "$pkg" "$OUT/"
		[ -f "$pkg.sig" ] && cp -f "$pkg.sig" "$OUT/"
	done
done
shopt -u nullglob

# Every package in the bundle must be signed and its signature must verify
# before the index itself is signed. Kawori packages use the Kawori keyring in
# GNUPGHOME; upstream Artix/Arch packages are checked against the host keyring.
verify_sig() {
	local pkg="$1"
	[ -f "$pkg.sig" ] || die "missing signature for $(basename "$pkg")"
	if gpg --quiet --verify "$pkg.sig" "$pkg" >/dev/null 2>&1; then
		return 0
	fi
	if [ -d /etc/pacman.d/gnupg ] &&
		gpg --homedir /etc/pacman.d/gnupg --quiet \
			--verify "$pkg.sig" "$pkg" >/dev/null 2>&1; then
		return 0
	fi
	die "bad signature for $(basename "$pkg")"
}

shopt -s nullglob
offline_pkgs=("$OUT"/*.pkg.tar.zst)
shopt -u nullglob
[ "${#offline_pkgs[@]}" -gt 0 ] || die "no packages in $OUT"
for pkg in "${offline_pkgs[@]}"; do
	verify_sig "$pkg"
done

cp -f "$REPO/kawori.asc" "$OUT/kawori.asc" 2>/dev/null || true
cp -f "$REPO/kawori.gpg" "$OUT/kawori.gpg" 2>/dev/null || true
cp -f "$KEYID_FILE" "$OUT/kawori-keyid" 2>/dev/null || true

log "creating and signing kawori-offline.db"
rm -f "$OUT"/kawori-offline.db* "$OUT"/kawori-offline.files*
repo-add --sign --key "$KEYID" \
	"$OUT/kawori-offline.db.tar.gz" "${offline_pkgs[@]}"

ls_count="$(find "$OUT" -maxdepth 1 -name '*.pkg.tar.zst' | wc -l)"
ls_size="$(du -sh "$OUT" | cut -f1)" || die "could not measure $OUT"
log "done: $ls_count packages, $ls_size in $OUT"
log "offline firmware: $([ "$WITH_FIRMWARE" -eq 1 ] && echo included || echo excluded)"
log "next: sudo make iso-offline"
