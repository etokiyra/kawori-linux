# Boot assets

`splash.png` is a plain 640×480 black image. `build-iso.sh` removes the
Syslinux and GRUB background directives, so the live boot menu is a plain
terminal-style menu with no Void or Kawori logo and no visible background.

The black image is kept only because void-mklive expects a splash file.

Regenerate with:

```sh
magick -size 640x480 xc:black PNG24:splash.png
```
