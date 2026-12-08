#!/usr/bin/env bash
# Fetch and verify the pinned Artix base image used to build Kawori ISOs.
# Idempotent: an already verified image is left alone.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# shellcheck source=../upstream/versions.env
. "$ROOT/upstream/versions.env"

ISO_DIR="${KAWORI_ISO_CACHE:-$ROOT/build/iso}"
ISO="$ISO_DIR/$ARTIX_ISO_NAME"

log() { printf '==> %s\n' "$*"; }

mkdir -p "$ISO_DIR"

if [ -f "$ISO" ]; then
	actual="$(sha256sum "$ISO" | cut -d' ' -f1)"
	if [ "$actual" = "$ARTIX_ISO_SHA256" ]; then
		log "Artix base image already verified: $ISO"
	else
		log "checksum mismatch on $ISO; downloading again"
		rm -f "$ISO"
	fi
fi

if [ ! -f "$ISO" ]; then
	log "downloading $ARTIX_ISO_NAME"
	curl -fL --retry 3 --continue-at - --progress-bar \
		-o "$ISO" "$ARTIX_ISO_URL"
fi

log "verifying SHA-256"
printf '%s  %s\n' "$ARTIX_ISO_SHA256" "$ISO" | sha256sum -c -

if command -v gpg >/dev/null 2>&1 &&
	[ -f /usr/share/pacman/keyrings/artix.gpg ]; then
	log "checking the Artix release signature"
	if [ ! -f "$ISO.sig" ]; then
		curl -fL --retry 3 -o "$ISO.sig" "$ARTIX_ISO_SIG_URL" || true
	fi
	if [ -f "$ISO.sig" ]; then
		gpg --no-default-keyring --keyring /usr/share/pacman/keyrings/artix.gpg \
			--verify "$ISO.sig" "$ISO" >/dev/null 2>&1 &&
			log "signature OK" ||
			printf 'warning: could not verify the Artix ISO signature\n' >&2
	fi
fi

log "base image ready: $ISO"
