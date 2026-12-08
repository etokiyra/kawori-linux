#!/usr/bin/env bash
# Runs inside the Artix live rootfs during iso/build-iso.sh.
# Adds the Kawori identity, installer, repository and live defaults.
set -eu

log() { printf '  [live] %s\n' "$*"; }

REPO=/var/db/kawori/repo
KEY=/usr/share/kawori/kawori.gpg
KEYID_FILE=/usr/share/kawori/kawori-keyid

log "importing the Kawori signing key"
if [ -f "$KEY" ]; then
	pacman-key --add "$KEY" >/dev/null 2>&1 || true
	if [ -s "$KEYID_FILE" ]; then
		pacman-key --lsign-key "$(head -1 "$KEYID_FILE")" >/dev/null 2>&1 || true
	fi
fi

log "adding the Kawori repository"
if ! grep -q '^\[kawori\]' /etc/pacman.conf; then
	cat >> /etc/pacman.conf <<EOF

[kawori]
SigLevel = Required DatabaseOptional
Server = file://$REPO
Server = https://kaworilinux.org/repo
EOF
fi

log "refreshing package databases"
pacman -Sy --noconfirm --disable-download-timeout >/dev/null 2>&1 ||
	pacman -Sy --noconfirm >/dev/null 2>&1 || log "warning: pacman -Sy failed"

log "installing the Kawori installer and branding"
pacman -S --needed --noconfirm --disable-download-timeout \
	kawori-branding kawori-installer rei >/dev/null 2>&1 ||
	pacman -S --needed --noconfirm kawori-branding kawori-installer rei ||
	log "warning: could not install every Kawori package; check the build log"

log "applying live branding"
if [ -x /usr/bin/kawori-apply-branding ]; then
	/usr/bin/kawori-apply-branding || true
fi

printf 'kawori-live\n' > /etc/hostname
printf 'root:kawori\n' | chpasswd || true

log "writing the live login notes"
cat >> /etc/issue <<'EOF'

Username: root
Password: kawori
EOF
cat >> /etc/motd <<'EOF'

Run "kawori-install" to install Kawori Linux on this machine.
EOF

log "enabling live services"
rc-update add dbus default >/dev/null 2>&1 || true
rc-update add elogind boot >/dev/null 2>&1 || true
rc-update add NetworkManager default >/dev/null 2>&1 || true
# The base image may use dhcpcd for its own live network; NetworkManager owns
# networking on Kawori.
rc-update del dhcpcd default >/dev/null 2>&1 || true
# QEMU and other RTC-less devices make hwclock wait ~50 seconds. The kernel
# already reads the RTC at boot.
rc-update del hwclock boot >/dev/null 2>&1 || true

cat > /etc/conf.d/keymaps <<'EOF'
keymap="us"
windowkeys="YES"
extended_keymaps=""
dumpkeys_charset=""
fix_euro="NO"
EOF
printf 'KEYMAP=us\n' > /etc/vconsole.conf

if [ "${KAWORI_SERIAL:-0}" = "1" ]; then
	log "enabling a serial getty on ttyS0"
	ln -sf agetty /etc/init.d/agetty.ttyS0
	cat > /etc/conf.d/agetty.ttyS0 <<'EOF'
baud="115200"
term_type="vt100"
agetty_options="--noclear"
EOF
	rc-update add agetty.ttyS0 default >/dev/null 2>&1 || true
fi

# Artix ships its own installer launcher on the desktop ISOs; the base image
# does not, but remove it defensively so Kawori is the only installer offered.
rm -f /etc/xdg/autostart/artix*.desktop 2>/dev/null || true

printf 'Kawori Linux live environment\n' > /etc/kawori-live
log "live rootfs ready"
