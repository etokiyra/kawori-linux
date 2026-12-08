# Boot assets

`splash.png` is the Kawori boot background: a 1024×768 black canvas with the
Hanami mark and wordmark on the right, and `kaworilinux.org` in the corner. The
GRUB and Syslinux menus write their entries on the left, so the lockup stays
clear.

The same file lives in `packages/kawori-branding/files/boot/splash.png` for the
installed system. `build-iso.sh` prefers that packaged copy, falls back to this
one, and copies it to `data/splash.png` in the mklive tree. It keeps the GRUB
`background_image` / `insmod png` directives and the Syslinux `MENU BACKGROUND`
directive enabled. Menu colors use Hanami magenta and red.

Regenerate the source logo pieces with:

```sh
rsvg-convert -w 230 -h 230 \
  -o /tmp/kawori-splash-logo.png \
  packages/kawori-branding/files/logo/kawori-logo-dark.svg
rsvg-convert -w 290 \
  -o /tmp/kawori-splash-word.png \
  packages/kawori-branding/files/logo/kawori-wordmark-dark.svg
magick -size 1024x768 xc:'#0b0b0e' \
  /tmp/kawori-splash-logo.png -geometry +735+150 -composite \
  /tmp/kawori-splash-word.png -geometry +705+425 -composite \
  -font "$(fc-match -f '%{file}' 'DejaVu Sans')" -pointsize 18 \
  -fill '#8b8590' -annotate +760+735 'kaworilinux.org' \
  iso/assets/splash.png
```
