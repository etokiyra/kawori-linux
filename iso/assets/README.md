# Boot assets

`splash.png` is the Kawori boot background: a 1024×768 black canvas with the
Hanami mark and wordmark centered. The GRUB and Syslinux menus write their
entries over the top-left, above the mark.

The same file lives in `packages/kawori-branding/files/boot/splash.png` for the
installed system. `build-iso.sh` prefers that packaged copy, falls back to this
one, and copies it to `data/splash.png` in the mklive tree. It keeps the GRUB
`background_image` / `insmod png` directives and the Syslinux `MENU BACKGROUND`
directive enabled. Menu colors stay black and white.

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
