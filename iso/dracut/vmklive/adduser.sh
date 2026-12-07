#!/bin/sh
# Based on void-mklive dracut/vmklive/adduser.sh (BSD-2-Clause).
# Kawori: OpenRC autologin via /etc/conf.d/agetty.tty1, hostname kawori-live.
# -*- mode: shell-script; indent-tabs-mode: nil; sh-basic-offset: 4; -*-
# ex: ts=8 sw=4 sts=4 et filetype=sh

if ! type getarg >/dev/null 2>&1 && ! type getargbool >/dev/null 2>&1; then
	. /lib/dracut-lib.sh
fi

echo kawori-live > "${NEWROOT}/etc/hostname"

USERNAME=$(getarg live.user)
USERSHELL=$(getarg live.shell)

[ -z "$USERNAME" ] && USERNAME=kawori
[ -x "${NEWROOT}/bin/bash" ] && [ -z "$USERSHELL" ] && USERSHELL=/bin/bash
[ -z "$USERSHELL" ] && USERSHELL=/bin/sh

mkdir -p "${NEWROOT}/etc/default"
echo "USERNAME=$USERNAME" >> "${NEWROOT}/etc/default/live.conf"
chmod 644 "${NEWROOT}/etc/default/live.conf"

if ! grep -q "${USERSHELL}" "${NEWROOT}/etc/shells"; then
	echo "${USERSHELL}" >> "${NEWROOT}/etc/shells"
fi

# Create the live user.  The account is passwordless for live use; sudo is
# enabled for the wheel group below.
chroot "${NEWROOT}" useradd -m -c "$USERNAME" -G audio,video,wheel -s "$USERSHELL" "$USERNAME"
chroot "${NEWROOT}" passwd -d "$USERNAME" >/dev/null 2>&1

# Default root/user password on the live image.
chroot "${NEWROOT}" sh -c 'echo "root:kawori" | chpasswd -c SHA512'
chroot "${NEWROOT}" sh -c "echo '${USERNAME}:kawori' | chpasswd -c SHA512"

if [ -f "${NEWROOT}/etc/sudoers" ]; then
	mkdir -p "${NEWROOT}/etc/sudoers.d"
	echo "${USERNAME} ALL=(ALL:ALL) NOPASSWD: ALL" > "${NEWROOT}/etc/sudoers.d/99-kawori-live"
	chmod 440 "${NEWROOT}/etc/sudoers.d/99-kawori-live"
fi

if [ -d "${NEWROOT}/etc/polkit-1" ]; then
	cat > "${NEWROOT}/etc/polkit-1/rules.d/99-kawori-live.rules" <<_EOF
polkit.addAdminRule(function(action, subject) {
    return ["unix-group:wheel"];
});
polkit.addRule(function(action, subject) {
    if (subject.isInGroup("wheel")) {
        return polkit.Result.YES;
    }
});
_EOF
	chroot "${NEWROOT}" chown polkitd:polkitd /etc/polkit-1/rules.d/99-kawori-live.rules 2>/dev/null || true
fi

# OpenRC getty autologin.  postsetup.sh has already enabled agetty.tty1.
if getargbool 0 live.autologin; then
	mkdir -p "${NEWROOT}/etc/conf.d"
	cat > "${NEWROOT}/etc/conf.d/agetty.tty1" <<_EOF
agetty_options="--noclear -a ${USERNAME}"
_EOF
fi
