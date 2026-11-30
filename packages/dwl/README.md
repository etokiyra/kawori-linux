# dwl overlay (not yet implemented)

`dwl` is not in Void's binary repository. It is a small wlroots-based Wayland
compositor, but like dwm it is configured by editing `config.h` and rebuilding.

## Before packaging

- Confirm the upstream license. dwl is GPL-3.0 upstream; the **template** must be
  GPL-3.0, not GPL-2.0. This is a deliberate exception to the repo default and
  must be documented in the package metadata.
- Pick a pinned release/commit and a source mirror.
- Build against Void's `wlroots` and `wayland` stack.
- Add a default `config.h` or document that users must provide one.

Do not enable `kawori-desktop-dwl` in `BUILD_ORDER` until the package builds and
the ISO boots with it.
