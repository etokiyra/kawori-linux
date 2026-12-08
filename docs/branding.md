# Kawori branding

## The mark

The Kawori mark is **Hanami**: three interlocking Y-shaped arms around a central
octagonal negative space.

- The three arms represent the Void base, the Kawori overlay, and the
  desktop/community layer.
- The interlocking geometry is the OpenRC dependency cycle and the XBPS package
  graph.
- The central octagon is the package core and a compact sun.
- Hanami is the spring cherry-blossom season: the palette is warm magenta,
  purple and red rather than a dark terminal badge.

## Palette

| Name | Hex | Use |
| --- | --- | --- |
| Hanami Magenta | `#d45c92` | Top arm |
| Hanami Purple | `#ab76e4` | Right arm |
| Hanami Red | `#d64f5d` | Bottom-left arm |
| Wordmark Plum | `#3a1f38` | Wordmark on light backgrounds |
| Paper | `#f4f0e8` | Background only |

The mark itself contains no black or white. The paper tone is only a background
and contrast reference.

## Files

Installed under `/usr/share/kawori/logo`:

```text
kawori-logo.svg             primary mark
kawori-logo-dark.svg        lighter Hanami colors for dark backgrounds
kawori-logo-mono.svg        currentColor mark
kawori-wordmark.svg         outlined KAWORI wordmark
kawori-wordmark-dark.svg    wordmark for dark backgrounds
kawori-lockup.svg           mark + wordmark
kawori-lockup-dark.svg      mark + wordmark for dark backgrounds
```

The primary mark is also installed as:

```text
/usr/share/icons/hicolor/scalable/apps/kawori.svg
```

## Usage

- Keep clear space around the mark equal to the central octagon's width.
- Do not stretch, rotate or add a shadow.
- Use the dark lockup on dark backgrounds.
- Use the mono mark when only one ink color is available.
- Do not recolor the three arms arbitrarily; the Hanami distribution is part of
  the identity.

## Terminal art

`design/ascii/` contains the mark rendered with Unicode half blocks at three
sizes, in 24-bit ANSI and in the terminal's default color. `motd-preview.png`
shows the small 22x10 mark beside the login text.

The branding package does not install the ASCII art yet.

The branding package is CC0-1.0.
