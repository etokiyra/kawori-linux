#!/bin/sh
# Based on void-mklive dracut/vmklive/getty-serial.sh (BSD-2-Clause).
# Kawori: enable an OpenRC agetty service for the requested serial console.
# -*- mode: shell-script; indent-tabs-mode: nil; sh-basic-offset: 4; -*-
# ex: ts=8 sw=4 sts=4 et filetype=sh

type getarg >/dev/null 2>&1 || . /lib/dracut-lib.sh

CONSOLE=$(getarg console)
case "$CONSOLE" in
	*ttyS0*) port=ttyS0 ;;
	*hvc0*)  port=hvc0 ;;
	*hvsi0*) port=hvsi0 ;;
	*) exit 0 ;;
esac

mkdir -p "${NEWROOT}/etc/init.d" "${NEWROOT}/etc/conf.d" "${NEWROOT}/etc/runlevels/default"
ln -sf agetty "${NEWROOT}/etc/init.d/agetty.${port}"
ln -sf "/etc/init.d/agetty.${port}" "${NEWROOT}/etc/runlevels/default/agetty.${port}"
cat > "${NEWROOT}/etc/conf.d/agetty.${port}" <<_EOF
agetty_options="--noclear"
_EOF
