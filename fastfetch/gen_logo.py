"""Generate fastfetch/logo.txt: a dense synthwave sunset in half-block truecolor art.
Run:  python gen_logo.py [preview.png]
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

def render():
    grid = [[pixel(x, y) for x in range(W)] for y in range(H)]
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
    grid, lines = render()
    here = os.path.dirname(os.path.abspath(__file__))
    with open(os.path.join(here, "logo.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    if len(sys.argv) > 1:                              # enlarged PNG preview
        from PIL import Image
        S = 12
        img = Image.new("RGB", (W * S, H * S // 1), (30, 30, 46))
        for y in range(H):
            for x in range(W):
                c = grid[y][x]
                if c: img.paste(c, (x * S, y * S, x * S + S, y * S + S))
        img.save(sys.argv[1])
    print("rows:", len(lines), "cols:", W)
