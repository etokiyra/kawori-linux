#!/bin/sh
# Based on void-mklive dracut/vmklive/nomodeset.sh (BSD-2-Clause).
# Kawori: disable display managers by removing OpenRC runlevel links.
# -*- mode: shell-script; indent-tabs-mode: nil; sh-basic-offset: 4; -*-
# ex: ts=8 sw=4 sts=4 et filetype=sh

type getargbool >/dev/null 2>&1 || . /lib/dracut-lib.sh

if getargbool 0 nomodeset; then
	for dm in lightdm sddm greetd; do
		rm -f "${NEWROOT}/etc/runlevels/default/${dm}"
	done
fi
