# Boot assets

`splash.png` is a plain 640×480 black image. void-mklive uses it as the
Syslinux/GRUB background; Kawori does not ship the Void splash or a Kawori logo
in the boot menu yet.

Regenerate with:

```sh
convert -size 640x480 xc:black splash.png
```
