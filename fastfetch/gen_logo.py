"""Generate fastfetch/logo.txt, the default greeting logo, in half-block truecolor art.
Styles: kucing (default, a Catppuccin cat) and synthwave (a retro sunset).
Run:  python gen_logo.py [--style kucing|synthwave] [preview.png]
"""
import math, sys, os

W, H = 32, 30                      # pixels; 2 pixels per text row -> 15 rows
HORIZON = 21
CX, CY, R = 16, 11.5, 10.5

def hexc(h): return tuple(int(h[i:i+2], 16) for i in (1, 3, 5))
def lerp(a, b, t): return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))
def grad(stops, t):
    t = max(0.0, min(1.0, t)); n = len(stops) - 1
    i = min(int(t * n), n - 1)
    return lerp(stops[i], stops[i + 1], t * n - i)

SUN = [hexc(c) for c in ("#f9e2af", "#fab387", "#f38ba8", "#cba6f7")]
SKY_TOP, SKY_LOW = hexc("#11111b"), hexc("#313244")
MTN_FAR, MTN_NEAR = hexc("#45475a"), hexc("#1e1e2e")
RIDGE = hexc("#b4befe")
GRID = hexc("#cba6f7")
GROUND = hexc("#181825")
STAR = hexc("#cdd6f4")

def ridge(x, peaks):
    """Height (y) of a piecewise-linear mountain ridge."""
    for (x0, y0), (x1, y1) in zip(peaks, peaks[1:]):
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return HORIZON

FAR  = [(-1, 17), (3, 13), (7, 17), (10, 16), (13, 19), (19, 19), (22, 16), (26, 12), (29, 15), (33, 17)]
NEAR = [(-1, 16), (3, 19), (6, 21), (26, 21), (29, 18), (33, 17)]
STARS = {(2, 2), (4, 9), (28, 3), (30, 9), (1, 14), (31, 1)}

def pixel(x, y):
    px, py = x + 0.5, y + 0.5
    if y >= HORIZON:                                   # neon grid floor
        d = y - HORIZON + 1
        if y == HORIZON: return GRID
        if d in (3, 6, 9): return lerp(GRID, GROUND, 0.15 * d / 3)
        for k in range(-4, 5):                         # lines converging to (CX, HORIZON)
            lx = CX + k * (2.2 + d * 1.1)
            if abs(px - lx) < 0.55: return lerp(GRID, GROUND, 0.35)
        return GROUND
    if py >= ridge(px, NEAR):                          # near mountains
        return RIDGE if py - ridge(px, NEAR) < 1 else MTN_NEAR
    if py >= ridge(px, FAR):                           # far mountains
        return lerp(RIDGE, MTN_FAR, 0.4) if py - ridge(px, FAR) < 1 else MTN_FAR
    dist = math.hypot(px - CX, (py - CY) * 1.0)
    if dist <= R:                                      # sun with retro stripes
        t = (py - (CY - R)) / (2 * R)
        if int(py) in (13, 16, 18, 20): return None
        return grad(SUN, t)
    if (x, y) in STARS: return STAR
    return None                                        # transparent sky

PINK, MAUVE, LAVENDER = hexc("#f5c2e7"), hexc("#cba6f7"), hexc("#b4befe")
EYE, PUPIL, WHISKER, STRIPE = hexc("#a6e3a1"), hexc("#11111b"), hexc("#a6adc8"), hexc("#7f849c")

def cat_pixel(x, y):
    """Cat face: mauve head, pink inner ears, green eyes, whiskers."""
    px, py = x + 0.5, y + 0.5
    cx, cy = 16, 17
    for ex in (8.5, 23.5):                             # ears
        if 4 <= py <= 13:
            half = (py - 4) * 0.55
            if abs(px - ex) <= half:
                return PINK if abs(px - ex) <= half - 1.6 and py > 7 else MAUVE
    d = math.hypot((px - cx) / 12.5, (py - cy) / 10.5)
    if d <= 1:                                         # head
        for ex in (11, 21):                            # eyes with slit pupils
            if math.hypot(px - ex, (py - 16) * 0.8) <= 2.2:
                return PUPIL if abs(px - ex) < 0.7 and abs(py - 16) < 2 else EYE
        if math.hypot(px - 16, py - 20.2) <= 1.1: return PINK            # nose
        if y == 21 and x in (14, 15, 16, 17): return hexc("#45475a") if x in (14, 17) else MAUVE
        for ex in (8, 24):                                               # cheeks
            if math.hypot(px - ex, py - 20.5) <= 1.4: return lerp(MAUVE, PINK, 0.6)
        if py < 11.5 and x in (14, 16, 18) and y >= 8: return lerp(MAUVE, hexc("#585b70"), 0.5)
        return lerp(MAUVE, LAVENDER, max(0, 1 - d) * 0.6)
    for wy, slope in ((19, -0.18), (21.5, 0.12)):     # whiskers
        for side in (-1, 1):
            if 2 <= (px - cx) * side - 9 <= 6.5:
                if abs(py - (wy + slope * ((px - cx) * side - 9))) < 0.5: return WHISKER
    return None

STYLES = {"kucing": cat_pixel, "synthwave": pixel}

def render(fn=cat_pixel):
    grid = [[fn(x, y) for x in range(W)] for y in range(H)]
    lines = []
    for r in range(0, H, 2):
        out = []
        for x in range(W):
            top, bot = grid[r][x], grid[r + 1][x]
            if top is None and bot is None: out.append("\x1b[0m ")
            elif top is None: out.append("\x1b[0m\x1b[38;2;%d;%d;%dm▄" % bot)
            elif bot is None: out.append("\x1b[0m\x1b[38;2;%d;%d;%dm▀" % top)
            elif top == bot:  out.append("\x1b[0m\x1b[38;2;%d;%d;%dm█" % top)
            else: out.append("\x1b[38;2;%d;%d;%dm\x1b[48;2;%d;%d;%dm▀" % (top + bot))
        lines.append("".join(out) + "\x1b[0m")
    return grid, lines

if __name__ == "__main__":
    args = sys.argv[1:]
    style = "kucing"
    if "--style" in args:
        i = args.index("--style"); style = args[i + 1]; del args[i:i + 2]
    if style not in STYLES: sys.exit("unknown style %r, choose: %s" % (style, ", ".join(STYLES)))
    grid, lines = render(STYLES[style])
    here = os.path.dirname(os.path.abspath(__file__))
    with open(os.path.join(here, "logo.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    if args:                                           # enlarged PNG preview
        from PIL import Image
        S = 12
        img = Image.new("RGB", (W * S, H * S // 1), (30, 30, 46))
        for y in range(H):
            for x in range(W):
                c = grid[y][x]
                if c: img.paste(c, (x * S, y * S, x * S + S, y * S + S))
        img.save(args[0])
    print("rows:", len(lines), "cols:", W)
