"""Turn a photo into a clean pixel-art logo for fastfetch.

    python photo2logo.py <image> [--colors 12] [--tones 8] [--zoom 1.0] [--x 0.5] [--y 0.5] [--round]

Default: 8 Catppuccin grey tones, no dithering, 28x13 characters (about as tall as the info).
Writes fastfetch/logo.local.txt, which git ignores, so personal photos stay on this machine.
The shells use logo.local.txt when it exists, otherwise the default logo.txt (cat).
Delete logo.local.txt to go back.

  --tones N    number of grey tones (default 8; fewer = more "pixel art")
  --colors N   keep the photo's own colours, reduced to N colours (e.g. 12)
  --zoom       >1 zooms in (e.g. 1.3 for a tighter face crop)
  --x/--y      crop centre, 0..1 (default: middle of the photo)
  --round      round "avatar" crop instead of square
  --cols/--rows  logo size in characters (default 28 x 13)
"""
import argparse, os
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

CELL_ASPECT = 1.2                 # a half-block pixel is ~1.2x taller than wide
RAMP = ["#11111b", "#313244", "#585b70", "#9399b2", "#bac2de", "#f5e0dc"]   # Catppuccin Mocha

ap = argparse.ArgumentParser()
ap.add_argument("image")
ap.add_argument("--tones", type=int, default=8)
ap.add_argument("--colors", type=int, default=0)
ap.add_argument("--zoom", type=float, default=1.0)
ap.add_argument("--x", type=float, default=0.5)
ap.add_argument("--y", type=float, default=0.5)
ap.add_argument("--round", action="store_true")
ap.add_argument("--cols", type=int, default=28)
ap.add_argument("--rows", type=int, default=13)
ap.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "logo.local.txt"))
args = ap.parse_args()
args.image = os.path.expanduser(args.image)          # allow ~/Pictures/me.jpg
COLS, ROWS = args.cols, args.rows
PX_W, PX_H = COLS, ROWS * 2       # one half-block = one pixel

def hexc(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
def lerp(a, b, t): return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))
def ramp(n):
    stops = [hexc(s) for s in RAMP]; out = []
    for k in range(n):
        t = k / (n - 1) * (len(stops) - 1); i = min(int(t), len(stops) - 2)
        out.append(lerp(stops[i], stops[i + 1], t - i))
    return out

img = ImageOps.exif_transpose(Image.open(args.image)).convert("RGB")

# crop to the on-screen aspect ratio
target = PX_W / (PX_H * CELL_ASPECT)
w, h = img.size
cw = min(w, h * target) / args.zoom
ch = cw / target
left = max(0, min(w - cw, args.x * w - cw / 2)); top = max(0, min(h - ch, args.y * h - ch / 2))
img = img.crop((round(left), round(top), round(left + cw), round(top + ch)))
img = img.filter(ImageFilter.MedianFilter(3))          # flatten skin/noise into clean blocks

if args.colors:
    small = (ImageEnhance.Color(img).enhance(0.75).resize((PX_W, PX_H), Image.LANCZOS)
             .quantize(colors=args.colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
             .convert("RGB"))
else:
    g = ImageOps.autocontrast(img.convert("L"), cutoff=1).resize((PX_W, PX_H), Image.LANCZOS)
    pal = ramp(max(2, args.tones)); small = Image.new("RGB", (PX_W, PX_H))
    for y in range(PX_H):
        for x in range(PX_W):
            small.putpixel((x, y), pal[round(g.getpixel((x, y)) / 255 * (len(pal) - 1))])

mask = None
if args.round:
    big = Image.new("L", (PX_W * 8, PX_H * 8), 0)
    ImageDraw.Draw(big).ellipse((0, 0, PX_W * 8 - 1, PX_H * 8 - 1), fill=255)
    mask = big.resize((PX_W, PX_H), Image.LANCZOS)

def px(x, y):
    if mask is not None and mask.getpixel((x, y)) < 128:
        return None
    return small.getpixel((x, y))

lines = []
for r in range(0, PX_H, 2):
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
# the shells read this to tell fastfetch the logo size
with open(os.path.splitext(args.out)[0] + ".size", "w", newline="\n") as f:
    f.write("%d %d\n" % (COLS, ROWS))
print("wrote", args.out, "(%dx%d)" % (COLS, ROWS))
