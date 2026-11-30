#!/usr/bin/env bash
# Verify the built Kawori xbps repo: packages, signatures, key and index.
set -eu

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
REPO="$ROOT/build/repo"
XBPS="$ROOT/vendor/xbps-static/usr/bin"

[ -d "$REPO" ] || { echo "missing $REPO; run ./scripts/build-packages.sh" >&2; exit 1; }
[ -x "$XBPS/xbps-query" ] || { echo "missing static XBPS; run ./scripts/fetch-upstream.sh" >&2; exit 1; }

shopt -s nullglob
pkgs=("$REPO"/*.xbps)
[ "${#pkgs[@]}" -gt 0 ] || { echo "no packages in $REPO" >&2; exit 1; }

echo "==> packages: ${#pkgs[@]}"
for pkg in "${pkgs[@]}"; do
	[ -f "$pkg.sig2" ] || { echo "unsigned package: $pkg" >&2; exit 1; }
done
echo "all packages have .sig2 signatures"

keys=("$ROOT/build/keys"/*.plist)
[ "${#keys[@]}" -gt 0 ] || { echo "no public key in build/keys" >&2; exit 1; }
echo "public key: $(basename "${keys[0]}")"

# A stale xbps index is worse than a missing one: it makes installs fail with
# "SHA256 hash is not valid".  Always compare index hashes to the real files.
index_tmp="$(mktemp)"
trap 'rm -f "$index_tmp"' EXIT
tar --zstd -xOf "$REPO/x86_64-repodata" index.plist > "$index_tmp"
python3 - "$REPO" "$index_tmp" <<'PY'
import glob, hashlib, os, plistlib, sys

repo, index = sys.argv[1:3]
idx = plistlib.load(open(index, "rb"))
bad = 0
for name, entry in idx.items():
    pkgver = entry.get("pkgver", "")
    path = os.path.join(repo, pkgver + ".x86_64.xbps")
    if not os.path.exists(path):
        candidates = glob.glob(os.path.join(repo, name + "-*.x86_64.xbps"))
        if len(candidates) != 1:
            print(f"missing package file for {name} ({pkgver})", file=sys.stderr)
            bad = 1
            continue
        path = candidates[0]
    actual = hashlib.sha256(open(path, "rb").read()).hexdigest()
    expected = entry.get("filename-sha256")
    if actual != expected:
        print(f"hash mismatch: {name} ({pkgver})", file=sys.stderr)
        print(f"  index: {expected}", file=sys.stderr)
        print(f"  file:  {actual}", file=sys.stderr)
        bad = 1
if bad:
    sys.exit(1)
print(f"index hashes OK ({len(idx)} packages)")
PY

echo "==> querying repo"
"$XBPS/xbps-query" -r / -R --repository="$REPO" -s kawori-base >/dev/null
"$XBPS/xbps-query" -r / -R --repository="$REPO" -s openrc >/dev/null
echo "repo query OK"
