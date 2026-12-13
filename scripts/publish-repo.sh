#!/usr/bin/env bash
# Publish the signed local Kawori repo into the website tree.
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
REPO="$ROOT/build/repo"
SITE="${KAWORI_SITE_REPO:-$HOME/Projects/etokiyra.github.io/site/repo}"

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[ -d "$REPO" ] || { echo "missing $REPO; build packages first" >&2; exit 1; }
[ -f "$REPO/kawori.db.tar.gz" ] || { echo "missing repo index in $REPO" >&2; exit 1; }

# Refuse to touch anything that looks like a home directory, the repo itself
# or a shallow path: the old tree is deleted as part of the swap below.
[ -n "$SITE" ] || die "KAWORI_SITE_REPO is empty"
SITE="$(realpath -m -- "$SITE")"
case "$SITE" in
	""|/|"$HOME"|"$ROOT") die "refusing to publish into $SITE" ;;
esac
case "$SITE" in
	"$HOME"/*|"$(dirname "$ROOT")"/*) ;;
	*) die "refusing to publish outside \$HOME or the repo tree: $SITE" ;;
esac
depth="$(printf '%s\n' "${SITE#/}" | awk -F/ '{print NF}')"
[ "$depth" -ge 3 ] || die "refusing to publish into a shallow path: $SITE"
# The old tree is deleted after the swap. Require the documented .../repo
# layout unless the operator explicitly confirms another directory.
if [ "${KAWORI_ALLOW_SITE_PATH:-0}" != "1" ] &&
	[ "$(basename "$SITE")" != "repo" ]; then
	die "refusing to publish into $SITE; expected a directory named repo (or set KAWORI_ALLOW_SITE_PATH=1)"
fi

log "verifying local repo"
"$ROOT/scripts/verify-repo.sh"

STAGE="$SITE.new.$$"
OLD="$SITE.old.$$"
cleanup() {
	rm -rf "$STAGE"
	# If a signal arrived between the two moves, put the old site back.
	if [ -e "${OLD:-}" ] && [ ! -e "$SITE" ]; then
		mv "$OLD" "$SITE"
	fi
	rm -rf "${OLD:-}"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

log "staging $SITE"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -a "$REPO"/. "$STAGE"/

# repo-add creates kawori.db / kawori.files and their signatures as symlinks.
# GitHub Pages may serve a symlink as a text file, so publish real copies.
while IFS= read -r link; do
	target="$(readlink -f "$link")"
	rm -f "$link"
	cp -f "$target" "$link"
done < <(find "$STAGE" -maxdepth 1 -type l)

# Never publish private material.
find "$STAGE" -maxdepth 2 \( -name '*.key' -o -name '*.pem' -o -name 'gnupg' \) -exec rm -rf {} +

count="$(find "$STAGE" -maxdepth 1 -name '*.pkg.tar.*' ! -name '*.sig' | wc -l)"
size="$(du -sh "$STAGE" | cut -f1)"

# The website repository owns the presentation of the repo index. Reuse its
# builder when it is present, so package metadata and branding stay in sync.
SITE_ROOT="$(dirname "$(dirname "$SITE")")"
PAGE_TOOL="$SITE_ROOT/scripts/build-repo-page.py"
if [ -f "$PAGE_TOOL" ]; then
	log "rendering repository page"
	python3 "$PAGE_TOOL" "$STAGE"
else
	cat > "$STAGE/index.html" <<EOF
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><title>Kawori package repository</title></head>
<body>
<h1>Kawori package repository</h1>
<p>Signed pacman repository for Kawori Linux, built for Artix OpenRC.</p>
<pre>[kawori]
SigLevel = Required DatabaseOptional
Server = https://kaworilinux.org/repo</pre>
<p>${count} packages, ${size}.</p>
<p>Public key: <a href="kawori.asc">kawori.asc</a></p>
<p>Import it with <code>sudo pacman-key --add kawori.asc &amp;&amp; sudo pacman-key --lsign-key &lt;fingerprint&gt;</code>.</p>
</body>
</html>
EOF
fi

[ -n "$(find "$STAGE" -mindepth 1 -maxdepth 1 -print -quit)" ] ||
	die "staging directory $STAGE is empty"

# Swap in the new tree. The previous site stays intact until the new one is
# ready, and is restored if the final move fails.
if [ -e "$SITE" ]; then
	mv "$SITE" "$OLD" || die "could not move the old site aside"
fi
if ! mv "$STAGE" "$SITE"; then
	if [ -e "$OLD" ]; then mv "$OLD" "$SITE"; fi
	die "could not move the new site into place"
fi
if [ -e "$OLD" ]; then rm -rf "$OLD"; fi
trap - EXIT INT TERM

log "published $count packages (${size}) to $SITE"
log "next: cd $HOME/Projects/etokiyra.github.io && git add -A site/repo && git commit && git push"
