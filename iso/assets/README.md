# Boot assets

`splash.svg` is the Kawori boot splash source. `splash.png` is the 640×480
render used by void-mklive for the Syslinux/GRUB background.

Regenerate after editing the SVG:

```sh
rsvg-convert -w 640 -h 480 -o splash.png splash.svg
```

`iso/build-iso.sh` copies `splash.png` over mklive's `data/splash.png` in the
disposable build tree; the Void splash is never shipped.
