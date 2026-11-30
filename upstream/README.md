# Upstream sources

`vendor/` is git-ignored. Everything is pinned in [`versions.env`](versions.env)
and fetched by `scripts/fetch-upstream.sh`.

| Input | Why we need it |
| --- | --- |
| `void-packages` | Provides `xbps-src`, the build templates, and the `vsv` conventions we are replacing. |
| `void-mklive` | The live ISO builder. We reuse it but patch its runit-specific dracut hooks. |
| Static `xbps` | Lets us run `xbps-src` on Artix/other hosts via user namespaces. |
| `openrc` tarball | Upstream init; packaged by `packages/openrc`. |
| `alpine-conf` | Reference for the prompt-driven installer (`setup-*` scripts). |
| Void ROOTFS / ISO | Reference images for behaviour, file paths and rescue/testing. |

## Updating

1. Change the commit/version/checksum in `versions.env`.
2. Run `./scripts/fetch-upstream.sh`.
3. Run `./scripts/bootstrap.sh` and rebuild.
4. Boot the ISO in QEMU before merging.

Do not commit `vendor/`, built packages, ISOs or VM disks.

## Patches

Patches that must be applied to an upstream tree belong in
`upstream/patches/<project>/`. The first expected set is for `void-mklive`'s
OpenRC boot integration; see `iso/dracut/vmklive/README.md`.
