#!/usr/bin/env bash
# Verify the host can build and test Kawori.  Changes nothing.
set -eu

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

# ISO remastering needs both an ISO tool and a squashfs/erofs tool.
if command -v xorriso >/dev/null 2>&1; then ok "xorriso"; else bad "xorriso"; fi
if command -v unsquashfs >/dev/null 2>&1; then
	ok "unsquashfs"
elif command -v fsck.erofs >/dev/null 2>&1; then
	ok "fsck.erofs"
else
	bad "unsquashfs/fsck.erofs"
fi
if command -v mksquashfs >/dev/null 2>&1; then
	ok "mksquashfs"
elif command -v mkfs.erofs >/dev/null 2>&1; then
	ok "mkfs.erofs"
else
	bad "mksquashfs/mkfs.erofs"
fi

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
	echo "  sudo pacman -S --needed base-devel git curl xorriso squashfs-tools erofs-utils \\" >&2
	echo "    syslinux qemu-desktop edk2-ovmf swtpm libvirt libvirt-openrc virt-manager dnsmasq openbsd-netcat" >&2
	echo "  sudo rc-update add libvirtd default && sudo rc-service libvirtd start" >&2
	echo "  sudo usermod -aG libvirt,kvm \"\$USER\"" >&2
	exit 1
fi

echo "Host looks usable. Next: ./scripts/fetch-upstream.sh"
