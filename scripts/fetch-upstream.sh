#!/usr/bin/env bash
# Fetch and verify the pinned Artix base image used to build Kawori ISOs.
# Idempotent: an already verified image is left alone.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# shellcheck source=../upstream/versions.env
. "$ROOT/upstream/versions.env"

ISO_DIR="${KAWORI_ISO_CACHE:-$ROOT/build/iso}"
ISO="$ISO_DIR/$ARTIX_ISO_NAME"

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

mkdir -p "$ISO_DIR"

if [ -f "$ISO" ]; then
	actual="$(sha256sum "$ISO")"
	actual="${actual%% *}"
	if [ "$actual" = "$ARTIX_ISO_SHA256" ]; then
		log "Artix base image already verified: $ISO"
	else
		log "checksum mismatch on $ISO; downloading again"
		rm -f "$ISO"
	fi
fi

if [ ! -f "$ISO" ]; then
	log "downloading $ARTIX_ISO_NAME"
	part="$ISO.part"
	if ! curl -fL --retry 3 --continue-at - --progress-bar \
		-o "$part" "$ARTIX_ISO_URL"; then
		# Keep the partial file: the next run resumes it.
		die "download failed; re-run to resume from $part"
	fi
	# Never move an unverified image into place.
	if ! printf '%s  %s\n' "$ARTIX_ISO_SHA256" "$part" | sha256sum -c -; then
		rm -f "$part"
		die "checksum mismatch for the downloaded image; removed $part"
	fi
	mv -f "$part" "$ISO"
fi

log "verifying SHA-256"
if ! printf '%s  %s\n' "$ARTIX_ISO_SHA256" "$ISO" | sha256sum -c -; then
	die "checksum mismatch on $ISO; delete it and run this script again"
fi

# Verify the release signature against the user's GPG keyring. Artix signs the
# ISOs with a release key that is not part of the pacman keyring. A missing key
# is a warning because the SHA-256 pin still protects the download; a bad
# signature is fatal.
if command -v gpg >/dev/null 2>&1; then
	if [ ! -f "$ISO.sig" ]; then
		curl -fL --retry 3 -o "$ISO.sig" "$ARTIX_ISO_SIG_URL" ||
			rm -f "$ISO.sig"
	fi
	if [ -f "$ISO.sig" ]; then
		log "checking the Artix release signature"
		status="$(mktemp)"
		if gpg --batch --status-fd 1 --verify "$ISO.sig" "$ISO" \
			>"$status" 2>/dev/null; then
			log "signature OK"
		elif grep -q '^\[GNUPG:\] NO_PUBKEY' "$status"; then
			keyid="$(awk '/^\[GNUPG:\] NO_PUBKEY/ { print $3; exit }' "$status")"
			printf 'warning: Artix release key %s is not in your GPG keyring; signature not checked (the pinned SHA-256 still matched)\n' "$keyid" >&2
		else
			rm -f "$status" "$ISO.sig"
			die "bad Artix ISO signature; removed $ISO.sig, re-run to fetch it again"
		fi
		rm -f "$status"
	else
		printf 'warning: no Artix ISO signature available for %s\n' "$ISO" >&2
	fi
else
	printf 'warning: gpg is unavailable; not checking the ISO signature\n' >&2
fi

log "base image ready: $ISO"
