#!/bin/sh
# Based on void-mklive dracut/vmklive/adduser.sh (BSD-2-Clause).
# Kawori: OpenRC, hostname kawori-live, root login with password "kawori".
# There is no default live user: the login prompt asks for root.  A live user
# is created only when live.user is given, or when live.autologin requests the
# accessibility autologin account.
# -*- mode: shell-script; indent-tabs-mode: nil; sh-basic-offset: 4; -*-
# ex: ts=8 sw=4 sts=4 et filetype=sh

if ! type getarg >/dev/null 2>&1 && ! type getargbool >/dev/null 2>&1; then
	. /lib/dracut-lib.sh
fi

echo kawori-live > "${NEWROOT}/etc/hostname"

# Root is the normal live login.  The password is public by design on a live
# image; the installer and SSH both require it.
chroot "${NEWROOT}" sh -c 'echo "root:kawori" | chpasswd -c SHA512'

AUTOLOGIN=0
if getargbool 0 live.autologin; then
	AUTOLOGIN=1
fi

USERNAME=$(getarg live.user)
# Keep the accessibility entries working: they ask for autologin but do not
# pass live.user, so use the historical account name only in that case.
[ -z "$USERNAME" ] && [ "$AUTOLOGIN" -eq 1 ] && USERNAME=kawori

if [ -n "$USERNAME" ]; then
	USERSHELL=$(getarg live.shell)
	[ -x "${NEWROOT}/bin/bash" ] && [ -z "$USERSHELL" ] && USERSHELL=/bin/bash
	[ -z "$USERSHELL" ] && USERSHELL=/bin/sh

	mkdir -p "${NEWROOT}/etc/default"
	cat > "${NEWROOT}/etc/default/live.conf" <<_EOF
USERNAME=$USERNAME
_EOF
	chmod 644 "${NEWROOT}/etc/default/live.conf"

	if ! grep -q "${USERSHELL}" "${NEWROOT}/etc/shells"; then
		echo "${USERSHELL}" >> "${NEWROOT}/etc/shells"
	fi

	chroot "${NEWROOT}" useradd -m -c "$USERNAME" \
		-G audio,video,wheel -s "$USERSHELL" "$USERNAME"
	# Deliberately locked: this account is only for explicit autologin.
	chroot "${NEWROOT}" passwd -l "$USERNAME" >/dev/null 2>&1 || true

	if [ -f "${NEWROOT}/etc/sudoers" ]; then
		mkdir -p "${NEWROOT}/etc/sudoers.d"
		echo "${USERNAME} ALL=(ALL:ALL) NOPASSWD: ALL" \
			> "${NEWROOT}/etc/sudoers.d/99-kawori-live"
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
		chroot "${NEWROOT}" chown polkitd:polkitd \
			/etc/polkit-1/rules.d/99-kawori-live.rules 2>/dev/null || true
	fi
fi

# OpenRC getty autologin, only for the accessibility entries.
if [ "$AUTOLOGIN" -eq 1 ] && [ -n "$USERNAME" ]; then
	mkdir -p "${NEWROOT}/etc/conf.d"
	cat > "${NEWROOT}/etc/conf.d/agetty.tty1" <<_EOF
agetty_options="--noclear -a ${USERNAME}"
_EOF
fi
