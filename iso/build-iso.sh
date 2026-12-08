#!/usr/bin/env bash
# Build a Kawori live ISO with a patched void-mklive tree.
# Must run as root (loop devices, mounts, mksquashfs).
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# shellcheck source=../upstream/versions.env
. "$ROOT/upstream/versions.env"

MKLIVE_SRC="$ROOT/vendor/void-mklive"
XBPS="$ROOT/vendor/xbps-static/usr/bin"
REPO="$ROOT/build/repo"
OUT="${KAWORI_OUT:-$ROOT/out/kawori-x86_64-$(date -u +%Y%m%d).iso}"
WORK="$ROOT/build/iso-work"

if [ "$(id -u)" -ne 0 ]; then
	echo "mklive needs root for mounts/loop devices. Run: sudo $0" >&2
	exit 1
fi
[ -d "$MKLIVE_SRC" ] || { echo "missing $MKLIVE_SRC; run ./scripts/fetch-upstream.sh" >&2; exit 1; }
[ -x "$XBPS/xbps-install" ] || { echo "missing static XBPS; run ./scripts/fetch-upstream.sh" >&2; exit 1; }
compgen -G "$REPO/*.xbps" >/dev/null || {
	echo "missing built packages in $REPO; run ./scripts/build-packages.sh" >&2
	exit 1
}

log() { printf '==> %s\n' "$*"; }

rm -rf "$WORK"
mkdir -p "$WORK" "$ROOT/out"
cp -a "$MKLIVE_SRC" "$WORK/mklive"
# Do not let mklive overwrite Kawori's /etc/issue and /etc/motd from its data/.
rm -f "$WORK/mklive/data/issue" "$WORK/mklive/data/motd"
SPLASH="$ROOT/packages/kawori-branding/files/boot/splash.png"
[ -f "$SPLASH" ] || SPLASH="$ROOT/iso/assets/splash.png"
if [ -f "$SPLASH" ]; then
	cp -f "$SPLASH" "$WORK/mklive/data/splash.png"
fi
# Boot menus use the centered Hanami splash on black.  Keep the text mono:
# white on black with a white selection bar, no purple/red accents.
sed -i \
	-e 's|^MENU COLOR title.*|MENU COLOR title        * #FFFFFFFF *|' \
	-e 's|^MENU COLOR sel.*|MENU COLOR sel          * #FF000000 #FFFFFFFF *|' \
	"$WORK/mklive/isolinux/isolinux.cfg.in"
sed -i '/^set pager=/a set color_normal=white/black\nset color_highlight=black/white' \
	"$WORK/mklive/grub/grub_void.cfg.pre"
# openrc-init treats unknown kernel argv as a runlevel, so mklive's rd.*
# arguments produce "rd.luks=0 is an invalid runlevel".  They are dracut
# options; drop them from the live-ISO boot entries.
sed -i 's/rd\.luks=0 rd\.md=0 rd\.dm=0 //' "$WORK/mklive/mklive.sh"

log "overlaying OpenRC dracut hooks"
cp -a "$ROOT/iso/dracut/vmklive/." "$WORK/mklive/dracut/vmklive/"

INCLUDE="$WORK/include"
mkdir -p "$INCLUDE/usr/lib/kawori" "$INCLUDE/usr/bin"
if [ -d "$ROOT/iso/includes" ]; then
	cp -a "$ROOT/iso/includes/." "$INCLUDE/"
fi
cp -a "$ROOT/installer" "$INCLUDE/usr/lib/kawori/installer"
chmod +x "$INCLUDE/usr/lib/kawori/installer/kawori-install"
ln -sf /usr/lib/kawori/installer/kawori-install "$INCLUDE/usr/bin/kawori-install"

# The live ISO carries its own signed Kawori repo so the installer can
# bootstrap a target and the installed system can reinstall/update Kawori
# packages without a network-hosted repo yet.
mkdir -p "$INCLUDE/var/db/kawori/repo"
cp -a "$REPO"/. "$INCLUDE/var/db/kawori/repo/"

compgen -G "$ROOT/build/keys/*.plist" >/dev/null || {
	echo "no repo public key; rebuild packages with ./scripts/build-packages.sh" >&2
	exit 1
}
for key in "$ROOT/build/keys/"*.plist; do
	cp -f "$key" "$WORK/mklive/keys/"
done

export PATH="$XBPS:$PATH"
# void-mklive hard-codes runit service enabling; disable it and let postsetup
# enable OpenRC services instead.  A single space is deliberate: mklive uses
# ${DEFAULT_SERVICE_LIST:=...}, so an empty string would restore its default.
export DEFAULT_SERVICE_LIST=" "

CMDLINE=()
if [ "${KAWORI_SERIAL:-0}" = "1" ]; then
	CMDLINE=(-C "console=tty0 console=ttyS0,115200")
fi

KEEP=()
if [ "${KAWORI_KEEP_BUILD:-0}" = "1" ]; then
	KEEP=(-K)
fi

PACKAGES=(-p spice-vdagent)
if [ -n "${KAWORI_LIVE_PROFILE:-}" ]; then
	PACKAGES+=(-p "kawori-desktop-${KAWORI_LIVE_PROFILE}")
fi

cd "$WORK/mklive"
log "running mklive -> $OUT"
./mklive.sh \
	-a x86_64 \
	-b kawori-base \
	-r "$REPO" \
	-I "$INCLUDE" \
	-x "$ROOT/iso/postsetup.sh" \
	-T "Kawori Linux" \
	-o "$OUT" \
	-e /bin/bash \
	-l en_US.UTF-8 \
	-k us \
	-g "runit runit-void" \
	"${CMDLINE[@]}" "${KEEP[@]}" "${PACKAGES[@]}"

[ -f "$OUT" ] || { echo "mklive did not produce $OUT" >&2; exit 1; }
sha256sum "$OUT" > "$OUT.sha256"
log "created $OUT"
log "checksum: $(cat "$OUT.sha256")"
