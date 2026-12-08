# Kawori ASCII art

The Hanami mark rendered as terminal art.

The art uses Unicode half blocks (`▀`, `▄`, `█`) so each character cell carries
two vertical pixels. `*.ansi` files use 24-bit foreground/background colors;
`*.txt` files are the same shapes in the terminal's default color.

| File | Size | Notes |
| --- | --- | --- |
| `kawori-small.ansi` / `.txt` | 22 x 10 | fits beside text in an 80-column MOTD |
| `kawori-medium.ansi` / `.txt` | 32 x 14 | preferred standalone mark |
| `kawori-large.ansi` / `.txt` | 34 x 16 | most detail |

Previews:

- `preview-small.png`, `preview-medium.png`, `preview-large.png`
- `motd-preview.png` shows the small mark in an 80-column login layout

Try one in a terminal:

```sh
cat design/ascii/kawori-small.ansi
```

## Colors

| Arm | Hex |
| --- | --- |
| Top | `#d45c92` Hanami magenta |
| Right | `#ab76e4` Hanami purple |
| Bottom-left | `#d64f5d` Hanami red |

## Regenerating

The art is sampled from three single-arm renders of the Hanami SVG, each masked
by the central octagon, then composited in back-to-front order. The generator
lives outside this repository because it needs `rsvg-convert` and ImageMagick.
If the mark changes, regenerate rather than hand-editing the blocks.

The plain small/medium/large versions are installed by `kawori-branding` as
`/usr/share/kawori/logo-small.txt`, `logo-medium.txt` and `logo-large.txt`;
`/etc/issue` uses the small mark; `/etc/motd` is deliberately text-only. The
ANSI files remain design assets for terminal emulators and the website.
