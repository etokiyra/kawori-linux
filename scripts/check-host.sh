#!/usr/bin/env bash
# Verify the host can build and test Kawori.  Changes nothing.
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
fail=0

say()  { printf '  %-24s %s\n' "$1" "$2"; }
ok()   { say "$1" "ok"; }
bad()  { say "$1" "MISSING"; fail=1; }
warn() { say "$1" "warning: $2"; }

echo "Kawori host check"
echo

if [ "$(id -u)" -eq 0 ]; then
	warn "user" "running as root; package builds must run as a normal user"
else
	ok "user"
fi

for c in git curl tar zstd bsdtar sha256sum awk sed grep gpg; do
	if command -v "$c" >/dev/null 2>&1; then ok "$c"; else bad "$c"; fi
done

for c in pacman makepkg repo-add; do
	if command -v "$c" >/dev/null 2>&1; then ok "$c"; else bad "$c"; fi
done

# ISO remastering needs xorriso plus at least one complete rootfs tool pair:
# unsquashfs + mksquashfs, or fsck.erofs + mkfs.erofs.
if command -v xorriso >/dev/null 2>&1; then ok "xorriso"; else bad "xorriso"; fi
have_unsquashfs=0; have_mksquashfs=0; have_fsck_erofs=0; have_mkfs_erofs=0
command -v unsquashfs >/dev/null 2>&1 && have_unsquashfs=1
command -v mksquashfs >/dev/null 2>&1 && have_mksquashfs=1
command -v fsck.erofs >/dev/null 2>&1 && have_fsck_erofs=1
command -v mkfs.erofs >/dev/null 2>&1 && have_mkfs_erofs=1
complete_sq=0; complete_er=0
[ "$have_unsquashfs" -eq 1 ] && [ "$have_mksquashfs" -eq 1 ] && complete_sq=1
[ "$have_fsck_erofs" -eq 1 ] && [ "$have_mkfs_erofs" -eq 1 ] && complete_er=1
if [ "$complete_sq" -eq 1 ]; then
	ok "squashfs (unsquashfs + mksquashfs)"
elif [ "$have_unsquashfs" -eq 1 ] || [ "$have_mksquashfs" -eq 1 ]; then
	warn "squashfs" "incomplete pair; need both unsquashfs and mksquashfs"
fi
if [ "$complete_er" -eq 1 ]; then
	ok "erofs (fsck.erofs + mkfs.erofs)"
elif [ "$have_fsck_erofs" -eq 1 ] || [ "$have_mkfs_erofs" -eq 1 ]; then
	warn "erofs" "incomplete pair; need both fsck.erofs and mkfs.erofs"
fi
[ "$complete_sq" -eq 1 ] || [ "$complete_er" -eq 1 ] || bad "squashfs/erofs tools"

# The rei package is written in Rust and needs this toolchain.
for c in rustc cargo pkgconf; do
	if command -v "$c" >/dev/null 2>&1; then ok "$c"; else bad "$c"; fi
done

if [ -e /dev/kvm ]; then ok "/dev/kvm"; else warn "/dev/kvm" "no KVM; QEMU will be slow"; fi

for c in qemu-system-x86_64 qemu-img; do
	if command -v "$c" >/dev/null 2>&1; then ok "$c"; else warn "$c" "install for VM testing"; fi
done

if [ -f /usr/share/edk2/x64/OVMF_CODE.4m.fd ] ||
	[ -f /usr/share/edk2/x64/OVMF_CODE.fd ] ||
	[ -f /usr/share/OVMF/OVMF_CODE.4m.fd ] ||
	[ -f /usr/share/OVMF/OVMF_CODE.fd ] ||
	[ -f /usr/share/edk2-ovmf/x64/OVMF_CODE.fd ]; then
	ok "OVMF firmware"
else
	warn "OVMF firmware" "install edk2-ovmf for UEFI testing"
fi

avail_mb="$(df -Pm "$ROOT" | awk 'NR==2 {print $4}')"
if [ "${avail_mb:-0}" -ge 15360 ]; then
	ok "free space (${avail_mb} MiB)"
else
	warn "free space" "${avail_mb} MiB available; 15 GiB recommended"
fi

echo
if [ "$fail" -ne 0 ]; then
	echo "Install missing build tools, then re-run." >&2
	echo "On Artix/Arch:" >&2
	echo "  sudo pacman -S --needed base-devel git rust pkgconf curl xorriso squashfs-tools erofs-utils \\" >&2
	echo "    syslinux qemu-desktop edk2-ovmf swtpm libvirt libvirt-openrc virt-manager dnsmasq openbsd-netcat" >&2
	echo "  sudo rc-update add libvirtd default && sudo rc-service libvirtd start" >&2
	echo "  sudo usermod -aG libvirt,kvm \"\$USER\"" >&2
	exit 1
fi

echo "Host looks usable. Next: ./scripts/fetch-upstream.sh"
