# Upstream inputs

Kawori pins one upstream image; everything else comes from the live Artix
repositories.

| Input | Role |
| --- | --- |
| `artix-base-openrc-<date>-x86_64.iso` | Live ISO base. Kawori remasters its rootfs and boot menu. |
| Artix `system`/`world`/`galaxy`/`lib32` | Kernel, desktop, service and runtime packages. |
| Artix release key | Verifies the base image signature when present in your GPG keyring. |

`upstream/versions.env` is the source of truth for the pinned image: its name,
URL, SHA-256 and signature URL. Do not copy the hash into other files; read it
from there.

`scripts/fetch-upstream.sh` downloads into `build/iso/<name>.part` and only
moves the file into place after the SHA-256 matches. It then checks the release
signature when gpg and the Artix release key are available. A bad Artix
signature is fatal. A missing key, or no gpg, is only a warning, because the
hash check still ran. Artix publishes the release key on its download page; the
pacman keyring does not include it.

`iso/build-iso.sh` verifies the base image hash again before remastering. To
build from a different image, set `KAWORI_BASE_ISO`. That image is not pinned,
so the build refuses it unless `KAWORI_ALLOW_UNVERIFIED_ISO=1` is also set.

There is no vendored source tree and no XBPS/XBPS-static tooling. The old
`vendor/` directory, if present locally, is ignored by git and is not used.

See [`docs/upstream-assets.md`](../docs/upstream-assets.md) for the full
rationale.
