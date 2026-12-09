#!/usr/bin/env bash
# Build a Kawori live ISO by remastering the pinned Artix base image.
#
# The Artix image is Debian-live style: a GRUB boot tree plus a squashfs/erofs
# rootfs under LiveOS/. We unpack the rootfs, add the Kawori installer and
# branding inside a chroot, repack it and rewrite the ISO with xorriso. The
# Artix kernel, initramfs and El Torito/hybrid boot layout are kept as-is.
#
# Must run as root (chroot, mounts, mksquashfs).
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# shellcheck source=../upstream/versions.env
. "$ROOT/upstream/versions.env"

ISO="${KAWORI_BASE_ISO:-$ROOT/build/iso/$ARTIX_ISO_NAME}"
REPO="$ROOT/build/repo"
KEYS="$ROOT/build/keys"
OUT="${KAWORI_OUT:-$ROOT/out/kawori-x86_64-$(date -u +%Y%m%d).iso}"
WORK="$ROOT/build/iso-work"
TREE="$WORK/iso"
ROOTFS="$WORK/rootfs"
VOLID="KAWORI"

if [ "$(id -u)" -ne 0 ]; then
	echo "the ISO remaster needs root for chroot and mounts. Run: sudo $0" >&2
	exit 1
fi

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[ -f "$ISO" ] || die "missing base image $ISO; run ./scripts/fetch-upstream.sh"
[ -f "$REPO/kawori.db.tar.gz" ] || die "missing repo index; run ./scripts/build-packages.sh"
[ -s "$KEYS/kawori-keyid" ] || die "missing signing key id; run ./scripts/build-packages.sh"

for c in xorriso chroot mksquashfs unsquashfs bsdtar; do
	if ! command -v "$c" >/dev/null 2>&1; then
		printf 'error: missing command: %s\n' "$c" >&2
		printf 'On Artix: sudo pacman -S --needed xorriso squashfs-tools libarchive\n' >&2
		printf 'Add erofs-utils only if the base image uses an EROFS rootfs.\n' >&2
		exit 1
	fi
done

log "extracting $ISO"
rm -rf "$WORK"
mkdir -p "$TREE" "$ROOT/out" "$WORK"
xorriso -osirrox on -indev "$ISO" -extract / "$TREE" >/dev/null 2>&1
chmod -R u+w "$TREE"

ROOTIMG="$TREE/LiveOS/rootfs.img"
[ -f "$ROOTIMG" ] || die "no LiveOS/rootfs.img in the base image"

log "unpacking the live rootfs"
rm -rf "$ROOTFS"
if unsquashfs -s "$ROOTIMG" >/dev/null 2>&1; then
	ROOTFS_FMT=squashfs
	unsquashfs -no-progress -d "$ROOTFS" "$ROOTIMG" >/dev/null
elif command -v fsck.erofs >/dev/null 2>&1 &&
	fsck.erofs --extract="$ROOTFS" "$ROOTIMG" >/dev/null 2>&1; then
	ROOTFS_FMT=erofs
else
	die "unsupported rootfs image format (expected squashfs or erofs)"
fi
log "rootfs format: $ROOTFS_FMT"

log "adding the Kawori repo and key to the live rootfs"
mkdir -p "$ROOTFS/var/db/kawori/repo" "$ROOTFS/usr/share/kawori"
cp -a "$REPO"/. "$ROOTFS/var/db/kawori/repo/"
cp -f "$REPO/kawori.gpg" "$ROOTFS/usr/share/kawori/kawori.gpg"
cp -f "$KEYS/kawori-keyid" "$ROOTFS/usr/share/kawori/kawori-keyid"

log "running the live-rootfs setup in a chroot"
mount_pseudo() {
	mkdir -p "$ROOTFS"/{dev,proc,sys,run}
	mountpoint -q "$ROOTFS/dev" || mount --rbind /dev "$ROOTFS/dev"
	mountpoint -q "$ROOTFS/proc" || mount --rbind /proc "$ROOTFS/proc"
	mountpoint -q "$ROOTFS/sys" || mount --rbind /sys "$ROOTFS/sys"
}
cleanup() {
	set +e
	for d in sys proc dev; do
		mountpoint -q "$ROOTFS/$d" && umount -R "$ROOTFS/$d"
	done
}
trap cleanup EXIT INT TERM
mount_pseudo
mount --make-rslave "$ROOTFS/dev" 2>/dev/null || true
mount --make-rslave "$ROOTFS/proc" 2>/dev/null || true
mount --make-rslave "$ROOTFS/sys" 2>/dev/null || true
[ -f /etc/resolv.conf ] && cp -L /etc/resolv.conf "$ROOTFS/etc/resolv.conf"

install -m755 "$ROOT/iso/rootfs-setup.sh" "$ROOTFS/root/kawori-setup.sh"
KAWORI_SERIAL="${KAWORI_SERIAL:-0}" \
	chroot "$ROOTFS" /usr/bin/env KAWORI_SERIAL="$KAWORI_SERIAL" \
	/bin/bash /root/kawori-setup.sh
rm -f "$ROOTFS/root/kawori-setup.sh"
cleanup
trap - EXIT INT TERM

log "repacking the live rootfs"
NEWIMG="$ROOTIMG.new"
case "$ROOTFS_FMT" in
	squashfs)
		mksquashfs "$ROOTFS" "$NEWIMG" -noappend -no-progress \
			-comp zstd -Xcompression-level 19 -b 128K -xattrs >/dev/null
		;;
	erofs)
		mkfs.erofs -zlz4hc,12 "$NEWIMG" "$ROOTFS" >/dev/null
		;;
esac
mv -f "$NEWIMG" "$ROOTIMG"

log "writing the Kawori boot menu"
cp -f "$ROOT/packages/kawori-branding/files/boot/splash.png" \
	"$TREE/boot/grub/kawori.png"
{
	cat <<'EOF'
set timeout=10
set default=0
insmod all_video
insmod png
insmod gfxterm
set gfxmode=auto
terminal_output gfxterm
set menu_color_normal=white/black
set menu_color_highlight=black/white
background_image /boot/grub/kawori.png
EOF
	if [ "${KAWORI_SERIAL:-0}" = "1" ]; then
		cat <<'EOF'
insmod serial
serial --unit=0 --speed=115200
terminal_output gfxterm serial
EOF
	fi
	cat <<'EOF'

menuentry "Kawori Linux (live)" --class=kawori {
	linux /boot/vmlinuz-x86_64 x86_64 label=KAWORI quiet
	initrd /boot/intel-ucode.img /boot/amd-ucode.img /boot/initramfs-x86_64.img
}

menuentry "Kawori Linux (live, verbose)" --class=kawori {
	linux /boot/vmlinuz-x86_64 x86_64 label=KAWORI
	initrd /boot/intel-ucode.img /boot/amd-ucode.img /boot/initramfs-x86_64.img
}

menuentry "Reboot" --class=reboot {
	reboot
}

menuentry "Power off" --class=halt {
	halt
}
EOF
} > "$TREE/boot/grub/grub.cfg"

log "rebuilding $OUT"
rm -f "$OUT" "$TREE/boot.catalog"
ISO_ARGS=(
	-as mkisofs
	-iso-level 3 -full-iso9660-filenames -rock -joliet
	-volid "$VOLID"
	-b boot/grub/i386-pc/eltorito.img -no-emul-boot -boot-load-size 4 -boot-info-table
	-eltorito-alt-boot -e boot/efi.img -no-emul-boot
)
# A hybrid MBR lets the ISO boot from USB in BIOS mode as well as from CD and
# UEFI. It is optional because it needs syslinux's isohdpfx.bin on the host.
for MBR in /usr/lib/syslinux/bios/isohdpfx.bin \
	/usr/share/syslinux/isohdpfx.bin \
	/usr/lib/syslinux/isohdpfx.bin; do
	if [ -f "$MBR" ]; then
		ISO_ARGS+=(-isohybrid-mbr "$MBR" -isohybrid-gpt-basdat)
		break
	fi
done
xorriso "${ISO_ARGS[@]}" -o "$OUT" "$TREE" >/dev/null

[ -f "$OUT" ] || die "xorriso did not produce $OUT"
sha256sum "$OUT" > "$OUT.sha256"
log "created $OUT"
log "checksum: $(cat "$OUT.sha256")"

if [ "${KAWORI_KEEP_BUILD:-0}" != "1" ]; then
	rm -rf "$WORK"
fi
