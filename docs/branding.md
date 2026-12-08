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

The mark is rendered with Unicode half blocks at three sizes. The plain
versions are installed by `kawori-branding`:

```text
/usr/share/kawori/logo.txt          small, compatibility name
/usr/share/kawori/logo-small.txt    22 x 10
/usr/share/kawori/logo-medium.txt   32 x 14
/usr/share/kawori/logo-large.txt    34 x 16
```

`/etc/issue` uses the small mark, so the pre-login console shows the logo.
`/etc/motd` is text-only to avoid repeating the art after login. The 24-bit ANSI variants stay in
`design/ascii/` for terminal emulators and the website; they are not installed
because the raw Linux console only supports 16 colors.

## Wallpapers

`kawori-rice` installs light and dark Hanami wallpapers at three sizes:

```text
/usr/share/backgrounds/kawori/kawori-dark-1920x1080.png
/usr/share/backgrounds/kawori/kawori-dark-2560x1440.png
/usr/share/backgrounds/kawori/kawori-dark-3840x2160.png
/usr/share/backgrounds/kawori/kawori-light-1920x1080.png
/usr/share/backgrounds/kawori/kawori-light-2560x1440.png
/usr/share/backgrounds/kawori/kawori-light-3840x2160.png
```

The composition combines the paper-poster layout with the Hanami drift: an
oversized mark, a thin sun ring, a flowing trail of Y-shaped petals, and the
Kawori wordmark. The dark version is the default; the light version is selected
with:

```sh
kawori-wallpaper light
```

## Boot splash

`packages/kawori-branding/files/boot/splash.png` is the 1024x768 black boot
background with the dark Hanami mark and wordmark centered. It is installed
as `/usr/share/kawori/boot/splash.png` and copied by the installer to
`/boot/grub/kawori-splash.png`, where `/etc/default/grub` points
`GRUB_BACKGROUND` at it. `iso/assets/splash.png` is the same image for the live
media; `iso/build-iso.sh` prefers the packaged copy.

GRUB and Syslinux use the image through void-mklive's `background_image` /
`MENU BACKGROUND` directives. Menu text stays monochrome: white on black with
a white selection bar.

The branding package is CC0-1.0.
