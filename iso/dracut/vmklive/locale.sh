#!/bin/sh
# Based on void-mklive dracut/vmklive/locale.sh (BSD-2-Clause).
# Kawori: write OpenRC keymap config as well as /etc/vconsole.conf.
# -*- mode: shell-script; indent-tabs-mode: nil; sh-basic-offset: 4; -*-
# ex: ts=8 sw=4 sts=4 et filetype=sh

type getarg >/dev/null 2>&1 || . /lib/dracut-lib.sh

LOCALE=$(getarg locale.LANG)
[ -z "$LOCALE" ] && LOCALE="en_US.UTF-8"

echo "LANG=$LOCALE" > "${NEWROOT}/etc/locale.conf"
echo "LC_COLLATE=C" >> "${NEWROOT}/etc/locale.conf"

KEYMAP=$(getarg vconsole.keymap)
[ -z "$KEYMAP" ] && KEYMAP="us"

echo "KEYMAP=$KEYMAP" > "${NEWROOT}/etc/vconsole.conf"
mkdir -p "${NEWROOT}/etc/conf.d"
if [ -f "${NEWROOT}/etc/conf.d/keymaps" ]; then
	sed -e "s|^keymap=.*|keymap=\"$KEYMAP\"|" -i "${NEWROOT}/etc/conf.d/keymaps"
else
	echo "keymap=\"$KEYMAP\"" > "${NEWROOT}/etc/conf.d/keymaps"
fi
