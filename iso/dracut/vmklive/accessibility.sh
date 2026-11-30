#!/bin/sh
# Based on void-mklive dracut/vmklive/accessibility.sh (BSD-2-Clause).
# Kawori: enable OpenRC accessibility services if their scripts exist.
# -*- mode: shell-script; indent-tabs-mode: nil; sh-basic-offset: 4; -*-
# ex: ts=8 sw=4 sts=4 et filetype=sh

type getargbool >/dev/null 2>&1 || . /lib/dracut-lib.sh

if getargbool 0 live.accessibility; then
	mkdir -p "${NEWROOT}/etc/runlevels/default"
	for svc in espeakup brltty; do
		if [ -e "${NEWROOT}/etc/init.d/${svc}" ]; then
			ln -sf "/etc/init.d/${svc}" "${NEWROOT}/etc/runlevels/default/${svc}"
		fi
	done
fi
