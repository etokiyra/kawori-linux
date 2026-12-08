# Upstream inputs

Kawori pins one upstream image; everything else comes from the live Artix
repositories.

| Input | Role |
| --- | --- |
| `artix-base-openrc-<date>-x86_64.iso` | Live ISO base. Kawori remasters its rootfs and boot menu. |
| Artix `system`/`world`/`galaxy`/`lib32` | Kernel, desktop, service and runtime packages. |
| Artix GPG keyring | Verifies the base image signature when available. |

The pinned version, URL and SHA-256 live in `upstream/versions.env`.
`scripts/fetch-upstream.sh` downloads and verifies the image into `build/iso/`.

There is no vendored source tree and no XBPS/XBPS-static tooling. The old
`vendor/` directory, if present locally, is ignored by git and is not used.

See [`docs/upstream-assets.md`](../docs/upstream-assets.md) for the full
rationale.
