#!/usr/bin/env bash
# Runs inside the Artix live rootfs during iso/build-iso.sh.
# Adds the Kawori identity, installer, repository and live defaults.
set -eu
set -o pipefail

log() { printf '  [live] %s\n' "$*"; }

REPO=/var/db/kawori/repo
KEY=/usr/share/kawori/kawori.gpg
KEYID_FILE=/usr/share/kawori/kawori-keyid

mkdir -p /var/cache/pacman/pkg /var/lib/pacman /var/log

# pacman's CheckSpace compares the cache path with /proc/self/mountinfo.
# Inside a chroot the mountinfo paths are host paths, so the comparison fails
# with "could not determine cachedir mount point". The build tree is on a
# large filesystem; disable the check for the build and restore it afterwards.
sed -i 's/^CheckSpace/#CheckSpace/' /etc/pacman.conf

# The Artix live image creates its pacman keyring at boot (gnupg-mount +
# pacman-init). During the ISO build there is no keyring yet, so create one
# from the packaged Artix keyring before using pacman.
if [ ! -s /etc/pacman.d/gnupg/pubring.gpg ]; then
	log "initialising the Artix keyring"
	mkdir -p /etc/pacman.d/gnupg
	pacman-key --init >/dev/null 2>&1 || log "warning: pacman-key --init failed"
	pacman-key --populate artix >/dev/null 2>&1 ||
		log "warning: pacman-key --populate artix failed"
fi

log "importing the Kawori signing key"
[ -f "$KEY" ] || {
	log "error: Kawori public key is missing"
	exit 1
}
[ -s "$KEYID_FILE" ] || {
	log "error: Kawori signing key ID is missing"
	exit 1
}
pacman-key --add "$KEY" >/dev/null 2>&1 || {
	log "error: could not import the Kawori public key"
	exit 1
}
pacman-key --lsign-key "$(head -1 "$KEYID_FILE")" >/dev/null 2>&1 || {
	log "error: could not locally trust the Kawori signing key"
	exit 1
}

# Artix's live image recreates the keyring in a tmpfs at boot, which would
# drop the Kawori key and make `pacman -Sy` fail on the Kawori database
# signature. The keyring is already populated and baked into the image, so the
# boot-time initialisation is not needed.
rc-update del pacman-init default >/dev/null 2>&1 || true

log "adding the Kawori repository"
if ! grep -q '^\[kawori\]' /etc/pacman.conf; then
	cat >> /etc/pacman.conf <<EOF

[kawori]
SigLevel = Required DatabaseOptional
Server = file://$REPO
Server = https://kaworilinux.org/repo
EOF
fi

ensure_arch_repos() {
	[ -f /etc/pacman.d/mirrorlist-arch ] || {
		log "warning: /etc/pacman.d/mirrorlist-arch is missing"
		return 0
	}
	for repo in extra multilib; do
		grep -q "^\[$repo\]" /etc/pacman.conf && continue
		cat >> /etc/pacman.conf <<EOF

[$repo]
Include = /etc/pacman.d/mirrorlist-arch
EOF
	done
}

log "refreshing package databases"
pacman -Sy --noconfirm --disable-sandbox --disable-download-timeout >/dev/null 2>&1 ||
	pacman -Sy --noconfirm --disable-sandbox >/dev/null 2>&1 ||
	log "warning: pacman -Sy failed"

log "installing Arch repository support"
pacman -S --needed --noconfirm --disable-sandbox --disable-download-timeout \
	artix-archlinux-support archlinux-keyring archlinux-mirrorlist >/dev/null 2>&1 ||
	pacman -S --needed --noconfirm --disable-sandbox \
		artix-archlinux-support archlinux-keyring archlinux-mirrorlist ||
	{
		log "error: could not install artix-archlinux-support"
		exit 1
	}

log "trusting the Arch Linux keys and enabling extra/multilib"
pacman-key --populate archlinux >/dev/null 2>&1 ||
	{
		log "error: pacman-key --populate archlinux failed"
		exit 1
	}
ensure_arch_repos
[ -f /etc/pacman.d/mirrorlist-arch ] ||
	{
		log "error: /etc/pacman.d/mirrorlist-arch is missing"
		exit 1
	}
pacman -Sy --noconfirm --disable-sandbox --disable-download-timeout >/dev/null 2>&1 ||
	pacman -Sy --noconfirm --disable-sandbox >/dev/null 2>&1 ||
	{
		log "error: pacman -Sy (Arch repositories) failed"
		exit 1
	}

log "installing the Kawori installer and branding"
pacman -S --needed --noconfirm --disable-sandbox --disable-download-timeout \
	kawori-branding kawori-installer rei >/dev/null 2>&1 ||
	pacman -S --needed --noconfirm --disable-sandbox \
		kawori-branding kawori-installer rei ||
	{
		log "error: could not install the Kawori packages"
		exit 1
	}
[ -x /usr/lib/kawori/installer/kawori-install ] ||
	{
		log "error: /usr/lib/kawori/installer/kawori-install was not installed"
		exit 1
	}

VARIANT="$(cat /usr/share/kawori/iso-variant 2>/dev/null || echo online)"
log "ISO variant: $VARIANT"
if [ "$VARIANT" = offline ]; then
	[ -f /var/db/kawori/offline/kawori-offline.db.tar.gz ] ||
		{
			log "error: the offline ISO is missing the offline package repo"
			exit 1
		}
fi

log "testing rei in the live image"
/usr/bin/rei -n -v >/dev/null 2>&1 ||
	{
		log "error: rei is not runnable in the live image"
		exit 1
	}
/usr/bin/rei -n -f bash >/dev/null 2>&1 ||
	{
		log "error: rei cannot query the live package database"
		exit 1
	}

log "applying live branding"
if [ -x /usr/bin/kawori-apply-branding ]; then
	/usr/bin/kawori-apply-branding || {
		log "error: could not apply Kawori branding"
		exit 1
	}
fi

# The Artix live image rewrites /etc/issue with fastfetch and appends its own
# "Welcome to Artix" banner from /etc/issue.live at every boot. Kawori keeps
# its own /etc/issue, so drop those hooks.
log "removing the Artix live branding hooks"
rm -f /etc/local.d/branding.start /etc/issue.live /etc/buildinfo

# The base image ships an `artix` live account with a known password. Kawori
# logs in as root/kawori, so remove it.
if id artix >/dev/null 2>&1; then
	userdel artix >/dev/null 2>&1 || {
		log "error: could not remove the Artix live account"
		exit 1
	}
	rm -rf /home/artix
fi

printf 'kawori-live\n' > /etc/hostname
printf 'root:kawori\n' | chpasswd || {
	log "error: could not set the live root password"
	exit 1
}

log "writing the live login notes"
# Idempotent: the script may run again on an already prepared rootfs.
if ! grep -q '^Username: root$' /etc/issue 2>/dev/null; then
	cat >> /etc/issue <<'EOF'

Username: root
Password: kawori
EOF
fi
if ! grep -q '^Run "kawori-install"' /etc/motd 2>/dev/null; then
	cat >> /etc/motd <<'EOF'

Run "kawori-install" to install Kawori Linux on this machine.
EOF
fi

log "enabling live services"
rc-update add dbus default >/dev/null 2>&1 || {
	log "error: could not enable dbus in the live image"
	exit 1
}
rc-update add elogind boot >/dev/null 2>&1 || {
	log "error: could not enable elogind in the live image"
	exit 1
}
rc-update add NetworkManager default >/dev/null 2>&1 || {
	log "error: could not enable NetworkManager in the live image"
	exit 1
}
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
	rc-update add agetty.ttyS0 default >/dev/null 2>&1 || {
		log "error: could not enable the serial getty"
		exit 1
	}
fi

# Artix ships its own installer launcher on the desktop ISOs; the base image
# does not, but remove it defensively so Kawori is the only installer offered.
rm -f /etc/xdg/autostart/artix*.desktop 2>/dev/null || true

printf 'Kawori Linux live environment\n' > /etc/kawori-live

# Restore the free-space check for the live image and the installed target.
sed -i 's/^#CheckSpace/CheckSpace/' /etc/pacman.conf

# Let the build script unmount /dev/pts and the keyring directory.
gpgconf --homedir /etc/pacman.d/gnupg --kill gpg-agent >/dev/null 2>&1 || true
gpgconf --homedir /etc/pacman.d/gnupg --kill dirmngr >/dev/null 2>&1 || true

log "live rootfs ready"
