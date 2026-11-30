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
	warn "user" "running as root; xbps-src must run as a normal user"
else
	ok "user"
fi

for c in git curl tar xz sha256sum awk sed grep unshare; do
	if command -v "$c" >/dev/null 2>&1; then ok "$c"; else bad "$c"; fi
done

if unshare -Ur true >/dev/null 2>&1; then
	ok "user namespaces"
else
	warn "user namespaces" "unshare -Ur failed; xbps-src needs bwrap or userns"
fi

if [ -e /dev/kvm ]; then ok "/dev/kvm"; else warn "/dev/kvm" "no KVM; QEMU will be slow"; fi

for c in qemu-system-x86_64 qemu-img virt-manager; do
	if command -v "$c" >/dev/null 2>&1; then ok "$c"; else warn "$c" "install for VM testing"; fi
done

avail_mb="$(df -Pm "$ROOT" | awk 'NR==2 {print $4}')"
if [ "${avail_mb:-0}" -ge 20480 ]; then
	ok "free space (${avail_mb} MiB)"
else
	warn "free space" "${avail_mb} MiB available; 20 GiB recommended"
fi

echo
if [ "$fail" -ne 0 ]; then
	echo "Install missing build tools, then re-run." >&2
	echo "On Artix/Arch:" >&2
	echo "  sudo pacman -S --needed git curl tar xz qemu-desktop edk2-ovmf swtpm libvirt libvirt-openrc virt-manager dnsmasq openbsd-netcat" >&2
	echo "  sudo rc-update add libvirtd default && sudo rc-service libvirtd start" >&2
	echo "  sudo usermod -aG libvirt,kvm \"\$USER\"" >&2
	exit 1
fi

echo "Host looks usable. Next: ./scripts/fetch-upstream.sh"
