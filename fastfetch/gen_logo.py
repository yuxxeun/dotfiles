"""Generate fastfetch/logo.txt, the default greeting logo, in half-block truecolor art.
Styles: iblis (default, a little horned devil with a trident), kucing (a Catppuccin cat) and
synthwave (a retro sunset).
Run:  python gen_logo.py [--style iblis|kucing|synthwave] [preview.png]
"""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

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


# --- iblis: a small horned devil with a trident (the default) ---------------------------------
# Drawn from shapes, then outlined, so every part reads at 2 pixels per text row.
D_RED, D_SHADE, D_LIGHT = hexc("#e0404b"), hexc("#9e1f33"), hexc("#ff8080")
D_OUTLINE = hexc("#2b0a12")
D_HORN, D_HORN_SHADE = hexc("#f5deb3"), hexc("#b8875a")
D_EYE, D_PUPIL = hexc("#ffd84d"), hexc("#120609")
D_FANG = hexc("#fff4e6")
D_STEEL, D_STEEL_SHADE = hexc("#cdd3e6"), hexc("#7c86a6")
D_HOOF = hexc("#3a2026")

def _seg(px, py, ax, ay, bx, by):
    """distance from (px, py) to the segment a-b, and where along it (0..1)"""
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy)), t

def _horn(px, py, side):
    """a horn curving up and out from the top of the head"""
    pts = [(14 + side * 4.5, 7.5), (14 + side * 7.2, 4.6), (14 + side * 8.4, 1.9), (14 + side * 8.0, 0.2)]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        d, t = _seg(px, py, a[0], a[1], b[0], b[1])
        width = 1.9 - (i + t) * 0.55                    # thick at the root, sharp at the tip
        if d <= width:
            # bone-coloured, darker along the outer edge and at the root
            cx = a[0] + t * (b[0] - a[0])
            outer = (px - cx) * side > 0.15 and d > width * 0.35
            return D_HORN_SHADE if outer or (i == 0 and t < 0.25) else D_HORN
    return None

def _trident(px, py):
    x = 27.5
    if abs(px - x) <= 0.5 and 3.5 <= py <= 29.5: return D_STEEL_SHADE if py > 20 else D_STEEL
    if 3.5 <= py <= 4.5 and 25 <= px <= 30: return D_STEEL                   # crossbar
    for prong in (25.5, 27.5, 29.5):                                          # three prongs, pointed
        if abs(px - prong) <= 0.5 and 1.5 <= py <= 4.5: return D_STEEL
        if abs(px - prong) <= 0.5 and 0.5 <= py < 1.5 and prong == 27.5: return D_STEEL
    if 0.5 <= py < 1.5 and (abs(px - 25) <= 0.5 or abs(px - 30) <= 0.5): return D_STEEL       # barbs
    return None

def _tail(px, py):
    """tail from the back, curling up on the left, arrow tip"""
    if 13.5 <= py <= 16.5 and abs(px - 2.5) <= (py - 13.5) * 0.8 + 0.5: return D_RED   # arrow head
    for a, b in (((9, 26), (4, 25)), ((4, 25), (2.5, 22)), ((2.5, 22), (2.5, 17))):
        d, _ = _seg(px, py, a[0], a[1], b[0], b[1])
        if d <= 0.75: return D_SHADE
    return None

def _body(px, py):
    """head, body, arms, legs: a shape mask (True), shading is done after"""
    if ((px - 14) / 8.8) ** 2 + ((py - 12.5) / 7.6) ** 2 <= 1: return "head"
    if ((px - 14) / 6.2) ** 2 + ((py - 22.5) / 5.2) ** 2 <= 1: return "body"
    for a, b in (((19, 20.5), (25.5, 18.5)), ((9, 20.5), (5.5, 24))):         # arms
        d, _ = _seg(px, py, a[0], a[1], b[0], b[1])
        if d <= 1.25: return "arm"
    for lx in (11.5, 16.5):                                                   # legs + hooves
        if abs(px - lx) <= 1.3 and 26 <= py <= 29.5: return "hoof" if py >= 28.5 else "leg"
    for side in (-1, 1):                                                      # pointed ears
        ex = 14 + side * 8.6
        if 10 <= py <= 14 and 0 <= (px - ex) * side <= (14 - py) * 0.7: return "ear"
    return None

def _face(px, py):
    for ex, side in ((10.5, -1), (17.5, 1)):
        # angry brows: a dark bar sloping down towards the nose
        if abs(py - (9.6 + (px - ex) * side * -0.45)) < 0.55 and abs(px - ex) <= 2.3: return D_OUTLINE
        # glowing eyes with slit pupils
        if ((px - ex) / 2.0) ** 2 + ((py - 11.8) / 1.3) ** 2 <= 1:
            return D_PUPIL if abs(px - ex - side * 0.3) < 0.55 else D_EYE
    # wide grin, two fangs
    if 15 <= py <= 16.5 and 9 <= px <= 19:
        curve = 15 + ((px - 14) / 5) ** 2 * 0.9
        if abs(py - curve - 0.6) < 0.8:
            if int(px) in (10, 17) and py < curve + 1.2: return D_FANG
            if int(px) in (14, 15) and py > curve + 0.6: return hexc("#ff6f91")     # tongue
            return D_PUPIL
    return None

def demon_pixel(x, y):
    px, py = x + 0.5, y + 0.5
    part = _body(px, py)
    if part:
        if part == "hoof": return D_HOOF
        if part == "head":
            f = _face(px, py)
            if f: return f
        # light from the top left
        lx, ly = (px - 14) / 9, (py - (12.5 if part in ("head", "ear") else 22.5)) / 8
        shade = lx * 0.6 + ly * 0.8
        if shade < -0.55: return D_LIGHT
        if shade > 0.45: return D_SHADE
        return D_RED
    for fn in (lambda: _horn(px, py, -1), lambda: _horn(px, py, 1), lambda: _trident(px, py), lambda: _tail(px, py)):
        c = fn()
        if c: return c
    return None

def outlined(fn):
    """fn with a dark outline around everything it draws (makes it pop on any background).
    step: how wide one screen pixel is in design pixels (narrow cells: less than 1)."""
    def g(x, y, step=1.0):
        c = fn(x, y)
        if c: return c
        for dx, dy in ((step, 0), (-step, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if -0.5 <= nx < W - 0.5 and 0 <= ny < H:
                n = fn(nx, ny)
                if n and n not in (D_STEEL, D_STEEL_SHADE): return D_OUTLINE
        return None
    g.outlined = True
    return g

STYLES = {"iblis": outlined(demon_pixel), "kucing": cat_pixel, "synthwave": pixel}

def render(fn=None, stretch=1.0):
    """Half-block lines. The designs are drawn in square pixels; stretch is how much taller than
    wide a half-block pixel is in the terminal, so the logo gets that many times more columns
    and keeps its shape (photo2logo.py works out the same number for photos)."""
    fn = fn or STYLES["iblis"]
    cols = max(1, round(W * stretch))
    def sample(x, y):
        bx = (x + 0.5) / stretch - 0.5                 # this column's centre, in design pixels
        return fn(bx, y, 1 / stretch) if getattr(fn, "outlined", False) else fn(bx, y)
    grid = [[sample(x, y) for x in range(cols)] for y in range(H)]
    lines = []
    for r in range(0, H, 2):
        out = []
        for x in range(cols):
            top, bot = grid[r][x], grid[r + 1][x]
            if top is None and bot is None: out.append("\x1b[0m ")
            elif top is None: out.append("\x1b[0m\x1b[38;2;%d;%d;%dm\u2584" % bot)
            elif bot is None: out.append("\x1b[0m\x1b[38;2;%d;%d;%dm\u2580" % top)
            elif top == bot:  out.append("\x1b[0m\x1b[38;2;%d;%d;%dm\u2588" % top)
            else: out.append("\x1b[38;2;%d;%d;%dm\x1b[48;2;%d;%d;%dm\u2580" % (top + bot))
        lines.append("".join(out) + "\x1b[0m")
    return grid, lines

if __name__ == "__main__":
    from photo2logo import TERMS, cell_aspect, compact        # the same cell shapes as photo logos
    args = sys.argv[1:]
    style = "iblis"
    if "--style" in args:
        i = args.index("--style"); style = args[i + 1]; del args[i:i + 2]
    if style not in STYLES: sys.exit("unknown style %r, choose: %s" % (style, ", ".join(STYLES)))
    here = os.path.dirname(os.path.abspath(__file__))
    # one version per terminal (logo.<terminal>.txt, picked by the shells and Neovim's start
    # screen), and logo.txt (Windows Terminal's) for anything else
    sizes = []
    for term in TERMS:
        grid, lines = render(STYLES[style], cell_aspect(term))
        for name in ["logo.%s.txt" % term] + (["logo.txt"] if term == "wt" else []):
            with open(os.path.join(here, name), "w", encoding="utf-8", newline="\n") as f:
                f.write("\n".join(compact(lines)) + "\n")
        sizes.append("%s %dx%d" % (term, len(grid[0]), len(lines)))
        if term == "wt": wt_grid = grid
    if args:                                           # enlarged PNG preview (square pixels)
        from PIL import Image
        S = 12
        img = Image.new("RGB", (W * S, H * S), (30, 30, 46))
        grid, _ = render(STYLES[style], 1.0)
        for y in range(H):
            for x in range(W):
                c = grid[y][x]
                if c: img.paste(c, (x * S, y * S, x * S + S, y * S + S))
        img.save(args[0])
    print("logo %s: %s" % (style, ", ".join(sizes)))
