#!/usr/bin/env bash
# Publish the signed local Kawori repo into the website tree.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
REPO="$ROOT/build/repo"
SITE="${KAWORI_SITE_REPO:-$HOME/Projects/etokiyra.github.io/site/repo}"

[ -d "$REPO" ] || { echo "missing $REPO; build packages first" >&2; exit 1; }
[ -f "$REPO/kawori.db.tar.gz" ] || { echo "missing repo index in $REPO" >&2; exit 1; }

log() { printf '==> %s\n' "$*"; }

log "verifying local repo"
"$ROOT/scripts/verify-repo.sh"

log "replacing $SITE"
rm -rf "$SITE"
mkdir -p "$SITE"
cp -a "$REPO"/. "$SITE"/

# repo-add creates kawori.db / kawori.files and their signatures as symlinks.
# GitHub Pages may serve a symlink as a text file, so publish real copies.
find "$SITE" -maxdepth 1 -type l | while IFS= read -r link; do
	target="$(readlink -f "$link")"
	rm -f "$link"
	cp -f "$target" "$link"
done

# Never publish private material.
find "$SITE" -maxdepth 2 \( -name '*.key' -o -name '*.pem' -o -name 'gnupg' \) -exec rm -rf {} +

count="$(find "$SITE" -maxdepth 1 -name '*.pkg.tar.*' ! -name '*.sig' | wc -l)"
size="$(du -sh "$SITE" | cut -f1)"

# The website repository owns the presentation of the repo index. Reuse its
# builder when it is present, so package metadata and branding stay in sync.
SITE_ROOT="$(dirname "$(dirname "$SITE")")"
PAGE_TOOL="$SITE_ROOT/scripts/build-repo-page.py"
if [ -f "$PAGE_TOOL" ]; then
	log "rendering repository page"
	python3 "$PAGE_TOOL" "$SITE"
else
	cat > "$SITE/index.html" <<EOF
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

log "published $count packages (${size}) to $SITE"
log "next: cd $HOME/Projects/etokiyra.github.io && git add -A site/repo && git commit && git push"
