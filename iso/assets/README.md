# Boot assets

`splash.png` is the Kawori boot background: a 1024x768 black canvas with the
Hanami mark and wordmark centered.

`iso/assets/splash.png` and `packages/kawori-branding/files/boot/splash.png`
are currently identical, but the ISO build reads the branding copy:
`iso/build-iso.sh` copies `packages/kawori-branding/files/boot/splash.png` into
the Artix GRUB tree as `/boot/grub/kawori.png` and points `background_image` at
it. It does not read `iso/assets/splash.png`. Keep the two files in sync if you
regenerate the asset. Menu colors stay black and white.

Regenerate the source logo pieces with:

```sh
rsvg-convert -w 220 -h 220 \
  -o /tmp/kawori-splash-logo.png \
  packages/kawori-branding/files/logo/kawori-logo-dark.svg
rsvg-convert -w 260 \
  -o /tmp/kawori-splash-word.png \
  packages/kawori-branding/files/logo/kawori-wordmark-dark.svg
magick -size 1024x768 xc:'#0b0b0e' \
  /tmp/kawori-splash-logo.png -geometry +402+240 -composite \
  /tmp/kawori-splash-word.png -geometry +382+485 -composite \
  -alpha remove -alpha off -depth 8 PNG24:iso/assets/splash.png
```
