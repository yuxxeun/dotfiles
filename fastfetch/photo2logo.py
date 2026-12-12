"""Turn any photo into a truecolor half-block logo for fastfetch.

    python photo2logo.py <image> [--square] [--zoom 1.0] [--x 0.5] [--y 0.5]

Writes fastfetch/logo.local.txt (ignored by git, so personal photos stay on this machine).
The shells use logo.local.txt when it exists, otherwise the synthwave logo.txt.
Delete logo.local.txt to go back.

  --square   square crop instead of the default round "avatar" crop
  --gray     black & white (high contrast)
  --pixel    chunky pixel-art (big square pixels, 5-tone palette, dithering)
  --palette  for --pixel: mocha (default), mono, lavender
  --dither   for --pixel: dithering strength 0..1.5 (0 = flat posterized)
  --chunky   for --pixel: extra-big pixels (half the resolution)
  --zoom     >1 zooms in (e.g. 1.4 for a tighter face crop)
  --x/--y    crop centre, 0..1 (default: middle of the photo)
"""
import argparse, os
from PIL import Image, ImageDraw, ImageEnhance, ImageOps

COLS, ROWS = 32, 15                # must match logo width/height in config.jsonc
PX_W, PX_H = COLS, ROWS * 2        # 2 pixels per text row
CELL_ASPECT = 1.2                  # a half-block "pixel" is ~1.2x taller than wide

# dark -> light tones for --pixel
PALETTES = {
    "mocha":    ["#11111b", "#313244", "#585b70", "#9399b2", "#cdd6f4"],   # Catppuccin greys
    "mono":     ["#0d0d0d", "#3a3a3a", "#7a7a7a", "#bdbdbd", "#f2f2f2"],   # true black & white
    "lavender": ["#11111b", "#45475a", "#7f849c", "#b4befe", "#f5e0dc"],   # greys + lavender glow
}

ap = argparse.ArgumentParser()
ap.add_argument("image")
ap.add_argument("--square", action="store_true")
ap.add_argument("--gray", action="store_true")
ap.add_argument("--pixel", action="store_true")
ap.add_argument("--palette", default="mocha", choices=["mocha", "mono", "lavender"])
ap.add_argument("--dither", type=float, default=0.8)
ap.add_argument("--chunky", action="store_true")
ap.add_argument("--zoom", type=float, default=1.0)
ap.add_argument("--x", type=float, default=0.5)
ap.add_argument("--y", type=float, default=0.5)
ap.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "logo.local.txt"))
args = ap.parse_args()

img = ImageOps.exif_transpose(Image.open(args.image)).convert("RGB")

# crop to the on-screen aspect ratio
target = PX_W / (PX_H * CELL_ASPECT)
w, h = img.size
cw = min(w, h * target) / args.zoom
ch = cw / target
cx, cy = args.x * w, args.y * h
left = max(0, min(w - cw, cx - cw / 2)); top = max(0, min(h - ch, cy - ch / 2))
img = img.crop((round(left), round(top), round(left + cw), round(top + ch)))

# a little punch so it reads well at low resolution
img = ImageEnhance.Contrast(img).enhance(1.15)
img = ImageEnhance.Color(img).enhance(1.15)
img = ImageEnhance.Sharpness(img).enhance(1.6)
if args.gray:
    g = ImageOps.autocontrast(img.convert("L"), cutoff=0.5)
    g = ImageEnhance.Contrast(g).enhance(0.95)
    img = g.convert("RGB")
small = img.resize((PX_W, PX_H), Image.LANCZOS)

# round avatar mask (ellipse in pixel space = circle on screen)
mask = None
if not args.square:
    big = Image.new("L", (PX_W * 8, PX_H * 8), 0)
    ImageDraw.Draw(big).ellipse((0, 0, PX_W * 8 - 1, PX_H * 8 - 1), fill=255)
    mask = big.resize((PX_W, PX_H), Image.LANCZOS)

def px(x, y):
    if mask is not None and mask.getpixel((x, y)) < 128:
        return None
    return small.getpixel((x, y))

lines = []
def quantize(gray, w, h):
    """Map a greyscale image to the palette with ordered (Bayer) dithering."""
    pal = [tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in PALETTES[args.palette]]
    g = ImageOps.autocontrast(gray, cutoff=1).resize((w, h), Image.LANCZOS)
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    n, q = len(pal), Image.new("RGB", (w, h))
    for y in range(h):
        for x in range(w):
            v = g.getpixel((x, y)) / 255 * (n - 1) + (bayer[y % 4][x % 4] / 16 - 0.47) * args.dither
            q.putpixel((x, y), pal[max(0, min(n - 1, round(v)))])
    return q

if args.pixel and args.chunky:
    # big pixels: each one is "██" (2 columns x 1 row)
    GW, GH = COLS // 2, ROWS
    q = quantize(img.convert("L"), GW, GH)
    gmask = mask.resize((GW, GH), Image.BOX) if mask is not None else None
    for y in range(GH):
        out = []
        for x in range(GW):
            if gmask is not None and gmask.getpixel((x, y)) < 128: out.append("\x1b[0m  ")
            else: out.append("\x1b[38;2;%d;%d;%dm\u2588\u2588" % q.getpixel((x, y)))
        lines.append("".join(out) + "\x1b[0m")
elif args.pixel:
    # half-block pixels, limited palette + dithering
    small = quantize(img.convert("L"), PX_W, PX_H)
for r in ([] if (args.pixel and args.chunky) else range(0, PX_H, 2)):
    out = []
    for x in range(PX_W):
        top, bot = px(x, r), px(x, r + 1)
        if top is None and bot is None: out.append("\x1b[0m ")
        elif top is None: out.append("\x1b[0m\x1b[38;2;%d;%d;%dm▄" % bot)
        elif bot is None: out.append("\x1b[0m\x1b[38;2;%d;%d;%dm▀" % top)
        else: out.append("\x1b[38;2;%d;%d;%dm\x1b[48;2;%d;%d;%dm▀" % (top + bot))
    lines.append("".join(out) + "\x1b[0m")

with open(args.out, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines) + "\n")
print("wrote", args.out)
