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
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# shellcheck source=../upstream/versions.env
. "$ROOT/upstream/versions.env"

# Reproducible timestamps for the repacked rootfs. git may be unavailable in a
# release tarball, so fall back to a fixed epoch.
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
	SOURCE_DATE_EPOCH="$(git -C "$ROOT" log -1 --format=%ct 2>/dev/null || true)"
	[ -n "$SOURCE_DATE_EPOCH" ] || SOURCE_DATE_EPOCH=1700000000
fi
export SOURCE_DATE_EPOCH

ISO_OVERRIDDEN=0
if [ -n "${KAWORI_BASE_ISO:-}" ]; then
	ISO_OVERRIDDEN=1
fi
ISO="${KAWORI_BASE_ISO:-$ROOT/build/iso/$ARTIX_ISO_NAME}"
REPO="$ROOT/build/repo"
KEYS="$ROOT/build/keys"
WORK="$ROOT/build/iso-work"
TREE="$WORK/iso"
ROOTFS="$WORK/rootfs"
VOLID="KAWORI"
VARIANT="${KAWORI_ISO_VARIANT:-offline}"
case "$VARIANT" in
	online|offline) ;;
	*) printf 'error: KAWORI_ISO_VARIANT must be online or offline\n' >&2; exit 2 ;;
esac
OUT="${KAWORI_OUT:-$ROOT/out/kawori-$VARIANT-x86_64-$(date -u +%Y%m%d).iso}"

if [ "$(id -u)" -ne 0 ]; then
	echo "the ISO remaster needs root for chroot and mounts. Run: sudo $0" >&2
	exit 1
fi

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

# True if anything is still mounted below the work tree.
work_has_mounts() {
	[ -n "$(findmnt -R -n "$WORK" 2>/dev/null)" ]
}

# Detach the pseudo filesystems a previous run may have left behind.
# Never run rm -rf before this: bind mounts share st_dev with their source,
# so rm would descend into the host's /dev and delete device nodes.
unmount_work() {
	local d
	for d in dev/shm dev/pts dev proc sys; do
		mountpoint -q "$ROOTFS/$d" && umount -l "$ROOTFS/$d" 2>/dev/null || true
	done
}

[ -f "$ISO" ] || die "missing base image $ISO; run ./scripts/fetch-upstream.sh"

# Never trust an unverified base image. A custom KAWORI_BASE_ISO is not pinned
# by versions.env, so it needs an explicit opt-in when its hash is unknown.
verify_base_iso() {
	local actual
	actual="$(sha256sum "$ISO")"
	actual="${actual%% *}"
	if [ "$actual" = "$ARTIX_ISO_SHA256" ]; then
		log "base image checksum verified"
		return 0
	fi
	if [ "$ISO_OVERRIDDEN" -eq 0 ]; then
		die "base image checksum mismatch for $ISO (expected $ARTIX_ISO_SHA256, got $actual); run ./scripts/fetch-upstream.sh or delete the file and fetch it again"
	fi
	printf 'warning: custom base image %s is not pinned (expected %s, got %s)\n' \
		"$ISO" "$ARTIX_ISO_SHA256" "$actual" >&2
	if [ "${KAWORI_ALLOW_UNVERIFIED_ISO:-0}" != "1" ]; then
		die "refusing to use an unverified custom base image; set KAWORI_ALLOW_UNVERIFIED_ISO=1 to override"
	fi
	log "continuing with an unverified custom base image (KAWORI_ALLOW_UNVERIFIED_ISO=1)"
}

[ -f "$REPO/kawori.db.tar.gz" ] || die "missing repo index; run ./scripts/build-packages.sh"
[ -s "$KEYS/kawori-keyid" ] || die "missing signing key id; run ./scripts/build-packages.sh"
if [ "$VARIANT" = offline ]; then
	[ -f "$ROOT/build/offline/kawori-offline.db.tar.gz" ] ||
		die "missing offline repo; run ./scripts/build-offline-repo.sh"
fi

for c in xorriso chroot bsdtar findmnt mountpoint mknod sha256sum; do
	if ! command -v "$c" >/dev/null 2>&1; then
		printf 'error: missing command: %s\n' "$c" >&2
		printf 'On Artix: sudo pacman -S --needed xorriso libarchive\n' >&2
		exit 1
	fi
done

verify_base_iso

log "building the $VARIANT ISO"
log "extracting $ISO"
if [ -e "$WORK" ]; then
	unmount_work
	if work_has_mounts; then
		die "$WORK still has mounted filesystems; unmount them and retry"
	fi
	rm -rf "$WORK"
fi
mkdir -p "$TREE" "$ROOT/out" "$WORK"
xorriso -osirrox on -indev "$ISO" -extract / "$TREE" >/dev/null 2>&1
chmod -R u+w "$TREE"

ROOTIMG="$TREE/LiveOS/rootfs.img"
[ -f "$ROOTIMG" ] || die "no LiveOS/rootfs.img in the base image"

log "unpacking the live rootfs"
rm -rf "$ROOTFS"
if command -v unsquashfs >/dev/null 2>&1 &&
	unsquashfs -s "$ROOTIMG" >/dev/null 2>&1; then
	command -v mksquashfs >/dev/null 2>&1 ||
		die "the base image uses squashfs but mksquashfs is missing; install squashfs-tools"
	ROOTFS_FMT=squashfs
	unsquashfs -no-progress -d "$ROOTFS" "$ROOTIMG" >/dev/null
elif command -v fsck.erofs >/dev/null 2>&1 &&
	fsck.erofs --extract="$ROOTFS" "$ROOTIMG" >/dev/null 2>&1; then
	command -v mkfs.erofs >/dev/null 2>&1 ||
		die "the base image uses erofs but mkfs.erofs is missing; install erofs-utils"
	ROOTFS_FMT=erofs
else
	die "unsupported rootfs image format (expected squashfs or erofs); install squashfs-tools or erofs-utils"
fi
log "rootfs format: $ROOTFS_FMT"

log "adding the Kawori repo and key to the live rootfs"
mkdir -p "$ROOTFS/var/db/kawori/repo" "$ROOTFS/usr/share/kawori"
cp -a "$REPO"/. "$ROOTFS/var/db/kawori/repo/"
cp -f "$REPO/kawori.gpg" "$ROOTFS/usr/share/kawori/kawori.gpg"
cp -f "$KEYS/kawori-keyid" "$ROOTFS/usr/share/kawori/kawori-keyid"
printf '%s\n' "$VARIANT" > "$ROOTFS/usr/share/kawori/iso-variant"
if [ "$VARIANT" = offline ]; then
	mkdir -p "$ROOTFS/var/db/kawori/offline"
	cp -a "$ROOT/build/offline"/. "$ROOTFS/var/db/kawori/offline/"
fi

log "running the live-rootfs setup in a chroot"
mkdir -p "$ROOTFS"/{proc,dev/pts,dev/shm} \
	"$ROOTFS"/{var/cache/pacman/pkg,var/lib/pacman,var/log}

# Build a minimal /dev inside the rootfs. Do NOT bind-mount the host /dev: if
# an unmount fails, a later rm -rf would delete the host's device nodes.
setup_chroot() {
	local node name major minor mode
	for node in "null 1 3 666" "zero 1 5 666" "full 1 7 666" \
		"random 1 8 666" "urandom 1 9 666" "tty 5 0 666" \
		"console 5 1 600" "ptmx 5 2 666"; do
		# shellcheck disable=SC2086
		set -- $node
		name="$1" major="$2" minor="$3" mode="$4"
		[ -e "$ROOTFS/dev/$name" ] ||
			mknod -m "$mode" "$ROOTFS/dev/$name" c "$major" "$minor"
	done
	# A few tools expect the /proc/self/fd aliases.
	[ -e "$ROOTFS/dev/fd" ] || ln -s /proc/self/fd "$ROOTFS/dev/fd"
	[ -e "$ROOTFS/dev/stdin" ] || ln -s /proc/self/fd/0 "$ROOTFS/dev/stdin"
	[ -e "$ROOTFS/dev/stdout" ] || ln -s /proc/self/fd/1 "$ROOTFS/dev/stdout"
	[ -e "$ROOTFS/dev/stderr" ] || ln -s /proc/self/fd/2 "$ROOTFS/dev/stderr"
	mountpoint -q "$ROOTFS/dev/pts" ||
		mount -t devpts devpts "$ROOTFS/dev/pts"
	mountpoint -q "$ROOTFS/dev/shm" ||
		mount -t tmpfs -o mode=1777 tmpfs "$ROOTFS/dev/shm"
	mountpoint -q "$ROOTFS/proc" || mount -t proc proc "$ROOTFS/proc"
}

cleanup() {
	local d
	set +e
	if command -v gpgconf >/dev/null 2>&1 &&
		[ -d "$ROOTFS/etc/pacman.d/gnupg" ]; then
		gpgconf --homedir "$ROOTFS/etc/pacman.d/gnupg" \
			--kill gpg-agent >/dev/null 2>&1
		gpgconf --homedir "$ROOTFS/etc/pacman.d/gnupg" \
			--kill dirmngr >/dev/null 2>&1
	fi
	for d in dev/shm dev/pts proc; do
		mountpoint -q "$ROOTFS/$d" && umount -l "$ROOTFS/$d" 2>/dev/null
	done
	set -e
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
setup_chroot
# The host resolver config is only needed during the chroot. Save whatever the
# rootfs shipped so it can be restored before the image is repacked.
RESOLV_SAVED=0
if [ -e "$ROOTFS/etc/resolv.conf" ] || [ -L "$ROOTFS/etc/resolv.conf" ]; then
	cp -a "$ROOTFS/etc/resolv.conf" "$WORK/resolv.conf.kawori"
	RESOLV_SAVED=1
fi
if [ -f /etc/resolv.conf ]; then
	cp -L /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
fi

install -m755 "$ROOT/iso/rootfs-setup.sh" "$ROOTFS/root/kawori-setup.sh"
KAWORI_SERIAL="${KAWORI_SERIAL:-0}"
chroot "$ROOTFS" /usr/bin/env KAWORI_SERIAL="$KAWORI_SERIAL" \
	/bin/bash /root/kawori-setup.sh
rm -f "$ROOTFS/root/kawori-setup.sh"
# Drop the host resolv.conf again; it must never ship in the released rootfs.
if [ "$RESOLV_SAVED" -eq 1 ]; then
	mv -f "$WORK/resolv.conf.kawori" "$ROOTFS/etc/resolv.conf"
else
	rm -f "$ROOTFS/etc/resolv.conf"
fi
# /usr/bin/kawori-install is an absolute symlink, so test the real payload
# inside the rootfs instead of following the link on the host.
[ -L "$ROOTFS/usr/bin/kawori-install" ] &&
	[ -x "$ROOTFS/usr/lib/kawori/installer/kawori-install" ] ||
	die "the live rootfs is missing the installer payload; the chroot setup failed"
cleanup
trap - EXIT INT TERM

log "repacking the live rootfs"
NEWIMG="$ROOTIMG.new"
case "$ROOTFS_FMT" in
	squashfs)
		# Older mksquashfs releases do not know -all-time; use it only when
		# supported so the rootfs timestamps follow SOURCE_DATE_EPOCH.
		SQUASHFS_ARGS=(-noappend -no-progress -comp zstd
			-Xcompression-level 19 -b 128K -xattrs
			-xattrs-exclude '^system\.posix_acl_')
		mksq_help="$(mksquashfs -help 2>&1 || true)"
		case "$mksq_help" in
			*-all-time*) SQUASHFS_ARGS+=(-all-time "$SOURCE_DATE_EPOCH") ;;
		esac
		mksquashfs "$ROOTFS" "$NEWIMG" "${SQUASHFS_ARGS[@]}" >/dev/null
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
		SERIAL_CONSOLE=" console=tty0 console=ttyS0,115200"
	else
		SERIAL_CONSOLE=""
	fi
	cat <<EOF

menuentry "Kawori Linux (live)" --class=kawori {
	linux /boot/vmlinuz-x86_64 x86_64 label=KAWORI lang=en_US keytable=us tz=UTC quiet$SERIAL_CONSOLE
	initrd /boot/intel-ucode.img /boot/amd-ucode.img /boot/initramfs-x86_64.img
}

menuentry "Kawori Linux (live, verbose)" --class=kawori {
	linux /boot/vmlinuz-x86_64 x86_64 label=KAWORI lang=en_US keytable=us tz=UTC$SERIAL_CONSOLE
	initrd /boot/intel-ucode.img /boot/amd-ucode.img /boot/initramfs-x86_64.img
}
EOF
	cat <<'EOF'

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
# xorriso still records some filesystem timestamps, so the ISO itself is not
# bit-for-bit reproducible yet; SOURCE_DATE_EPOCH covers the repacked rootfs.
xorriso "${ISO_ARGS[@]}" -o "$OUT" "$TREE" >/dev/null

[ -f "$OUT" ] || die "xorriso did not produce $OUT"
if ! (cd "$(dirname "$OUT")" &&
	sha256sum "$(basename "$OUT")" > "$(basename "$OUT").sha256"); then
	die "could not write the checksum for $OUT"
fi
log "created $OUT"
log "checksum: $(cat "$OUT.sha256")"

if [ "${KAWORI_KEEP_BUILD:-0}" != "1" ]; then
	cleanup
	trap - EXIT INT TERM
	if work_has_mounts; then
		log "warning: filesystems are still mounted under $WORK; leaving it in place"
	else
		rm -rf "$WORK"
	fi
fi
