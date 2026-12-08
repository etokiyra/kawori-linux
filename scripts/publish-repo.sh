#!/usr/bin/env bash
# Publish the signed local Kawori repo into the website tree.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
REPO="$ROOT/build/repo"
SITE="${KAWORI_SITE_REPO:-$HOME/Projects/etokiyra.github.io/site/repo}"

[ -d "$REPO" ] || { echo "missing $REPO; build packages first" >&2; exit 1; }
[ -f "$REPO/x86_64-repodata" ] || { echo "missing repo index in $REPO" >&2; exit 1; }

log() { printf '==> %s\n' "$*"; }

log "verifying local repo"
"$ROOT/scripts/verify-repo.sh"

log "replacing $SITE"
rm -rf "$SITE"
mkdir -p "$SITE"
cp -a "$REPO"/. "$SITE"/

# Ship the public key for manual setup and keep private material out.
cp -f "$ROOT"/build/keys/*.plist "$SITE"/ 2>/dev/null || true
find "$SITE" -maxdepth 1 -type f \( -name '*.pem' -o -name '*.key' \) -delete

key="$(find "$SITE" -maxdepth 1 -name '*.plist' -printf '%f\n' | head -1)"
count="$(find "$SITE" -maxdepth 1 -name '*.xbps' | wc -l)"
size="$(du -sh "$SITE" | cut -f1)"

cat > "$SITE/index.html" <<EOF
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><title>Kawori package repository</title></head>
<body>
<h1>Kawori package repository</h1>
<p>Signed XBPS repository for Kawori Linux.</p>
<pre>repository=https://kaworilinux.org/repo</pre>
<p>${count} packages, ${size}.</p>
<p>Public key: <code>${key}</code></p>
</body>
</html>
EOF

log "published $count packages (${size}) to $SITE"
log "next: cd $HOME/Projects/etokiyra.github.io && git add site/repo && git commit && git push"
