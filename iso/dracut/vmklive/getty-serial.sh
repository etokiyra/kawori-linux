#!/bin/sh
# Based on void-mklive dracut/vmklive/getty-serial.sh (BSD-2-Clause).
# Kawori: enable an OpenRC agetty service for the requested serial console.
# dracut sources pre-pivot hooks into PID 1's shell, so this hook must return,
# not exit: an exit here would trigger dracut's EXIT trap and drop to the debug
# shell on every boot without a serial console.
# -*- mode: shell-script; indent-tabs-mode: nil; sh-basic-offset: 4; -*-
# ex: ts=8 sw=4 sts=4 et filetype=sh

type getarg >/dev/null 2>&1 || . /lib/dracut-lib.sh

CONSOLE=$(getarg console)
case "$CONSOLE" in
	*ttyS0*) port=ttyS0 ;;
	*hvc0*)  port=hvc0 ;;
	*hvsi0*) port=hvsi0 ;;
	*) return 0 ;;
esac

mkdir -p "${NEWROOT}/etc/init.d" "${NEWROOT}/etc/conf.d" "${NEWROOT}/etc/runlevels/default"
ln -sf agetty "${NEWROOT}/etc/init.d/agetty.${port}"
ln -sf "/etc/init.d/agetty.${port}" "${NEWROOT}/etc/runlevels/default/agetty.${port}"
cat > "${NEWROOT}/etc/conf.d/agetty.${port}" <<_EOF
agetty_options="--noclear"
_EOF
