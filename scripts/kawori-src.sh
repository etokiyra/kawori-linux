#!/usr/bin/env bash
# kawori-src - small bridge between Kawori overlays and Void's xbps-src.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
VP="$ROOT/vendor/void-packages"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
log() { printf '==> %s\n' "$*"; }

usage() {
	cat <<'EOF'
Usage: kawori-src <command> [args]

Commands:
  import <pkg> [--force]  Copy a Void template into packages/<pkg> for patching.
  build <pkg>...          Build selected package(s) and refresh/sign the repo.
  all                     Build the normal Kawori BUILD_ORDER.
  shell                   Enter the xbps-src chroot.
  update                  Fetch pinned upstreams and bootstrap xbps-src.
  list                    List Kawori overlay packages.

Examples:
  ./scripts/kawori-src.sh import NetworkManager
  $EDITOR packages/NetworkManager/template
  ./scripts/kawori-src.sh build NetworkManager
  ./scripts/kawori-src.sh all
EOF
}

cmd="${1:-}"
[ -n "$cmd" ] || { usage; exit 1; }
shift || true

case "$cmd" in
	import)
		pkg="${1:-}"
		[ -n "$pkg" ] || die "usage: kawori-src import <pkg> [--force]"
		force="${2:-}"
		src="$VP/srcpkgs/$pkg"
		dst="$ROOT/packages/$pkg"
		[ -d "$src" ] || die "no upstream template: $src"
		if [ -e "$dst" ] && [ "$force" != "--force" ]; then
			die "packages/$pkg already exists (use --force to overwrite)"
		fi
		rm -rf "$dst"
		cp -a "$src" "$dst"
		log "imported $pkg into packages/$pkg"
		log "edit packages/$pkg/template (and files/) then run:"
		log "  ./scripts/kawori-src.sh build $pkg"
		;;

	build)
		[ "$#" -gt 0 ] || die "usage: kawori-src build <pkg>..."
		[ -d "$VP" ] || die "missing vendor/void-packages; run: ./scripts/kawori-src.sh update"
		KAWORI_PACKAGES="$*" "$ROOT/scripts/build-packages.sh"
		;;

	all)
		"$ROOT/scripts/build-packages.sh"
		;;

	shell)
		[ -d "$VP" ] || die "missing vendor/void-packages; run: ./scripts/kawori-src.sh update"
		cd "$VP"
		exec ./xbps-src chroot
		;;

	update)
		"$ROOT/scripts/fetch-upstream.sh"
		"$ROOT/scripts/bootstrap.sh"
		;;

	list)
		find "$ROOT/packages" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort
		;;

	help|-h|--help)
		usage
		;;

	*)
		usage >&2
		exit 2
		;;
esac
