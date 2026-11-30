#!/usr/bin/env bash
# Fetch and pin every upstream input.  Idempotent.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# shellcheck source=../upstream/versions.env
. "$ROOT/upstream/versions.env"
VENDOR="$ROOT/vendor"
mkdir -p "$VENDOR"

log() { printf '==> %s\n' "$*"; }

fetch_commit() {
	local name="$1" repo="$2" commit="$3" dir="$VENDOR/$1"

	if [ -d "$dir/.git" ] && [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" = "$commit" ]; then
		log "$name already at $commit"
		return 0
	fi

	if [ ! -d "$dir/.git" ]; then
		rm -rf "$dir"
		mkdir -p "$dir"
		git -C "$dir" init -q
		git -C "$dir" remote add origin "$repo"
	fi

	log "$name -> $commit"
	git -C "$dir" fetch -q --depth 1 origin "$commit"
	git -C "$dir" checkout -q --detach FETCH_HEAD
}

verify_sha256() {
	local file="$1" expected="$2"
	printf '%s  %s\n' "$expected" "$file" | sha256sum -c - >/dev/null
}

fetch_commit "void-packages" "$VOID_PACKAGES_REPO" "$VOID_PACKAGES_COMMIT"
fetch_commit "void-mklive" "$VOID_MKLIVE_REPO" "$VOID_MKLIVE_COMMIT"
fetch_commit "alpine-conf" "$ALPINE_CONF_REPO" "$ALPINE_CONF_COMMIT"

XBPS_TAR="$VENDOR/xbps-static-latest.x86_64-musl.tar.xz"
if [ ! -f "$XBPS_TAR" ]; then
	log "downloading static XBPS"
	curl -fL --retry 3 -o "$XBPS_TAR" "$XBPS_STATIC_URL"
else
	log "static XBPS already downloaded"
fi
verify_sha256 "$XBPS_TAR" "$XBPS_STATIC_SHA256" || {
	echo "static XBPS checksum mismatch" >&2
	exit 1
}
if [ ! -x "$VENDOR/xbps-static/usr/bin/xbps-install" ]; then
	rm -rf "$VENDOR/xbps-static"
	mkdir -p "$VENDOR/xbps-static"
	tar -xJf "$XBPS_TAR" -C "$VENDOR/xbps-static"
fi

if [ "${KAWORI_FETCH_IMAGES:-0}" = "1" ]; then
	ROOTFS="$VENDOR/void-x86_64-ROOTFS-20250202.tar.xz"
	ISO="$VENDOR/void-live-x86_64-20250202-base.iso"
	if [ ! -f "$ROOTFS" ]; then
		log "downloading Void ROOTFS"
		curl -fL --retry 3 -o "$ROOTFS" "$VOID_ROOTFS_URL"
	fi
	verify_sha256 "$ROOTFS" "$VOID_ROOTFS_SHA256"
	if [ ! -f "$ISO" ]; then
		log "downloading Void base ISO"
		curl -fL --retry 3 -o "$ISO" "$VOID_BASE_ISO_URL"
	fi
	verify_sha256 "$ISO" "$VOID_BASE_ISO_SHA256"
fi

log "upstreams ready in $VENDOR"
