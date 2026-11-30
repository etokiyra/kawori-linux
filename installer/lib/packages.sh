# Package selection/install backend for kawori-install.
if [ -n "${KAWORI_PACKAGES_SH:-}" ]; then
	return 0
fi
KAWORI_PACKAGES_SH=1

profile_packages() {
	local profile="$1" f
	for f in "${PROFILEDIR}/common.list" "${PROFILEDIR}/${profile}.list"; do
		[ -r "$f" ] || continue
		sed -e 's/#.*//' -e 's/[[:space:]]//g' "$f" | grep -v '^$'
	done | awk '!seen[$0]++'
}

install_base() {
	die "install_base() is not implemented yet (xbps-install into ${KAWORI_TARGET})"
}

install_profile() {
	die "install_profile() is not implemented yet (profile: ${PROFILE})"
}
