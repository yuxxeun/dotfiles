"""Turn a photo into a pixel-art logo for fastfetch.

    python photo2logo.py <image> [--style natural] [--zoom 1.3] [--x 0.5] [--y 0.5] [--round]

Run without --style in a terminal and it shows your photo in every style side by side and asks
which one. Styles:

  natural    the photo's own colours, livened up and cut to 16 (the default)
  retro      8 bold colours, chunky blocks
  pico8      the 16 colours of the PICO-8 fantasy console
  gameboy    the 4 greens of the original Game Boy
  theme      the colours of your `dot theme`
  synthwave  neon: purple, pink, gold
  grey       Catppuccin grey tones

The logo is 14 rows tall (as tall as the info beside it) and square (1:1) on screen. Terminals
draw a character cell at different heights, so one version is written per terminal (Windows
Terminal, Hyper, VS Code, WezTerm, Git Bash's mintty) and the greeting picks the one for where it runs.
Files: fastfetch/logo.local.* (git-ignored: personal photos stay on this machine). Delete them
(`dot logo-reset`) to go back to the default logo.

  --style S    one of the styles above (ask = show them and ask)
  --zoom       >1 zooms in (e.g. 1.3 for a tighter face crop)
  --x/--y      crop centre, 0..1 (default: middle of the photo)
  --round      round "avatar" crop instead of square
  --colors N   colours for natural / retro (default 16 / 8)
  --vivid F    saturation for natural / retro / pico8 / theme (default 1.25; 1 = as in the photo)
  --tones N    tones for grey (default 8)
  --rows N     height in characters (default 14); the width follows, to stay square
  --cols N     fixed width instead (the photo is then cropped to that shape)
  --cell R     height / width of a half-block pixel in this terminal, if the guess is off
  --sharp N    edge sharpening after shrinking, in percent (default 150; 0 = softer)
  --smooth N   clean up speckles: 0 = off (default, sharpest), 1 = some, 2 = flatter
  --fine       2 x 2 pixels per character (quadrant blocks) instead of 1 x 2: more detail
               across, but each character can still show only two colours
  --grey       same as --style grey
Your choices are saved (logo.local.json): `dot logo-redo` remakes the logo without asking again.
"""
import argparse, json, os, re, shutil, sys
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

HERE = os.path.dirname(os.path.abspath(__file__))
DOT = os.path.dirname(HERE)


def hexc(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
def lerp(a, b, t): return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


# --- Terminals --------------------------------------------------------------

def setting(path, pattern, default):
    try:
        with open(os.path.join(DOT, path), encoding="utf-8") as f:
            m = re.search(pattern, f.read(), re.M)
        return float(m.group(1)) if m else default
    except (OSError, ValueError):
        return default


def cell_aspect(term):
    """Height / width of a half-block pixel. JetBrains Mono is 0.6 em wide and 1.32 em tall;
    a row is that height times the terminal's line spacing."""
    if term == "hyper":       # xterm.js: row = font height x lineHeight
        lh = 1.32 * setting("config/hyper.json", r'"lineHeight"\s*:\s*"?([\d.]+)', 1.2)
    elif term == "vscode":
        lh = 1.32 * setting("config/vscode.json", r'"terminal\.integrated\.lineHeight"\s*:\s*([\d.]+)', 1.2)
    elif term == "wezterm":   # WezTerm's row: 1.055 em x line_height (measured: 11.0 x 23.2 px cells at 1.2)
        lh = 1.055 * setting("config/wezterm/dotfiles/init.lua", r"^config\.line_height\s*=\s*([\d.]+)", 1.2)
    elif term == "mintty":    # the font's own height + mintty's extra pixels
        pt = setting("config/minttyrc", r"^FontHeight=(\d+)", 14)
        lh = 1.32 + setting("config/minttyrc", r"^RowSpacing=(\d+)", 0) / (pt * 4 / 3)
    else:                     # Windows Terminal: cellHeight, in em
        lh = setting("config/terminal.json", r'"cellHeight"\s*:\s*"?([\d.]+)', 1.32)
    return lh / 2 / 0.6


TERMS = ("wt", "hyper", "vscode", "wezterm", "mintty")


def this_terminal():
    """Which terminal this runs in. TERM_PROGRAM is set by Hyper, VS Code, WezTerm and mintty; anything
    else (Windows Terminal, including Git Bash inside it) counts as Windows Terminal."""
    p = os.environ.get("TERM_PROGRAM", "").lower()
    return p if p in TERMS else "wt"


# --- Finding the photo ------------------------------------------------------

def unmangle(path):
    """Git Bash drops the backslashes of an unquoted Windows path: C:\\Users\\me\\cat.jpg arrives as
    C:Usersmecat.jpg. Find the file again by walking down from the drive, matching folder names
    against the start of what is left. Returns the path, or None."""
    m = re.match(r"^([a-zA-Z]):([^\\/].*)$", path)
    if not m:
        return None

    def walk(folder, rest, depth):
        if depth > 12:
            return None
        try:
            names = sorted(os.listdir(folder), key=len, reverse=True)   # longest name first
        except OSError:
            return None
        for n in names:
            full = os.path.join(folder, n)
            if rest.lower() == n.lower() and os.path.isfile(full):
                return full
            if rest.lower().startswith(n.lower()) and len(rest) > len(n) and os.path.isdir(full):
                hit = walk(full, rest[len(n):], depth + 1)
                if hit:
                    return hit
        return None
    return walk(m.group(1).upper() + ":\\", m.group(2), 0)


def find_image(path):
    """The photo's full path, from ~/..., a Windows path, a Git Bash /c/... path, or a backslash
    path Git Bash has mangled."""
    p = os.path.expanduser(path)
    m = re.match(r"^/([a-zA-Z])(/.*)?$", p)                 # /c/Users/me -> C:\Users\me
    if m and os.name == "nt":
        p = m.group(1).upper() + ":" + (m.group(2) or "/").replace("/", "\\")
    if os.path.isfile(p):
        return os.path.abspath(p)
    fixed = unmangle(p)
    if fixed:
        print("(Git Bash dropped the backslashes; found %s)" % fixed)
        return fixed
    hint = ""
    if re.match(r"^[a-zA-Z]:[^\\/]", p):
        hint = ("\nGit Bash drops backslashes from a path without quotes. Use forward slashes or quotes:\n"
                "  dot logo ~/Pictures/cat.jpg\n  dot logo 'C:\\Users\\you\\Pictures\\cat.jpg'")
    sys.exit("Photo not found: %s%s" % (path, hint))


# --- Styles -----------------------------------------------------------------

PICO8 = ["#000000", "#1d2b53", "#7e2553", "#008751", "#ab5236", "#5f574f", "#c2c3c7", "#fff1e8",
         "#ff004d", "#ffa300", "#ffec27", "#00e436", "#29adff", "#83769c", "#ff77a8", "#ffccaa"]
GAMEBOY = ["#0f380f", "#306230", "#8bac0f", "#9bbc0f"]
SYNTH = ["#120b2e", "#2d1b69", "#7b2cbf", "#c724b1", "#ff4f9a", "#ff9e64", "#ffd36e"]
GREYS = ["#11111b", "#313244", "#585b70", "#9399b2", "#bac2de", "#f5e0dc"]   # Catppuccin Mocha


def theme_colours():
    try:
        with open(os.path.join(DOT, "config", "themes.json"), encoding="utf-8") as f:
            themes = json.load(f)
        key = "mocha"
        try:
            with open(os.path.join(DOT, "config", "theme.local"), encoding="utf-8") as f:
                key = f.readline().strip().lower() or key
        except OSError:
            pass
        t = themes.get(key) or themes["mocha"]
        return sorted({v.lower() for v in t.values() if isinstance(v, str) and re.match(r"^#[0-9a-fA-F]{6}$", v)})
    except (OSError, ValueError, KeyError):
        return PICO8


def stretch(img):
    """Use the whole brightness range: the same stretch for R, G and B, so hues stay put."""
    lum = img.convert("L").histogram(); n = sum(lum); acc = 0; lo, hi = 0, 255
    for i, v in enumerate(lum):
        acc += v
        if acc <= n * 0.01: lo = i
        if acc < n * 0.99: hi = i + 1
    if hi <= lo + 16:
        return img
    k = 255 / (hi - lo)
    return img.point(lambda v: max(0, min(255, round((v - lo) * k))))


def to_palette(img, colours):
    """Nearest colours of a fixed palette, no dithering."""
    pal = Image.new("P", (1, 1))
    flat = [c for h in colours for c in hexc(h)]
    pal.putpalette(flat + flat[:3] * (256 - len(colours)))
    return img.quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")


def gradient_map(img, colours, equalize=0.2):
    """Brightness -> one of the colours, dark to light."""
    g = ImageOps.autocontrast(img.convert("L"), cutoff=2)
    g = Image.blend(g, ImageOps.equalize(g), equalize)
    pal = [c if isinstance(c, tuple) else hexc(c) for c in colours]
    lut = [pal[min(len(pal) - 1, v * len(pal) // 256)] for v in range(256)]
    return Image.merge("RGB", [g.point([c[i] for c in lut]) for i in range(3)])


def grey_ramp(n):
    """n tones spread evenly over the Catppuccin greys"""
    stops = [hexc(s) for s in GREYS]; out = []
    for k in range(max(2, n)):
        t = k / (max(2, n) - 1) * (len(stops) - 1); i = min(int(t), len(stops) - 2)
        out.append(lerp(stops[i], stops[i + 1], t - i))
    return out


def colours(img, n, vivid, contrast=1.05):
    c = ImageEnhance.Contrast(ImageEnhance.Color(stretch(img)).enhance(vivid)).enhance(contrast)
    return c.quantize(colors=max(2, n), method=Image.Quantize.MEDIANCUT, kmeans=4,
                      dither=Image.Dither.NONE).convert("RGB")


def vivid_palette(img, pal, vivid):
    return to_palette(ImageEnhance.Contrast(ImageEnhance.Color(stretch(img)).enhance(vivid)).enhance(1.1), pal)


STYLES = {
    "natural":   ("the photo's own colours, 16, livened up",
                  lambda im, a: colours(im, a.colors or 16, a.vivid)),
    "retro":     ("8 bold colours, chunky blocks",
                  lambda im, a: colours(im, a.colors or 8, a.vivid + 0.3, 1.2)),
    "pico8":     ("PICO-8 fantasy console colours",
                  lambda im, a: vivid_palette(im, PICO8, a.vivid + 0.15)),
    "gameboy":   ("4 greens of the original Game Boy",
                  lambda im, a: gradient_map(im, GAMEBOY, 0.3)),
    "theme":     ("colours of your dot theme",
                  lambda im, a: vivid_palette(im, theme_colours(), a.vivid)),
    "synthwave": ("neon purple, pink and gold",
                  lambda im, a: gradient_map(im, SYNTH, 0.25)),
    "grey":      ("Catppuccin grey tones",
                  lambda im, a: gradient_map(im, grey_ramp(a.tones), 0.2)),
}


# --- Making a logo ----------------------------------------------------------

def make(photo, a, style, cell):
    """Half-block lines + size (cols, rows) of one logo, for a terminal with this cell aspect."""
    rows = a.rows; ph = rows * 2                       # two pixels per row
    cols = a.cols or max(4, round(ph * cell))          # square on screen
    target = cols / (ph * cell)                        # shape of the crop, 1 = square
    pw = cols * 2 if a.fine else cols                  # fine: 2 x 2 pixels per character
    w, h = photo.size
    cw = min(w, h * target) / a.zoom; ch = cw / target
    left = max(0, min(w - cw, a.x * w - cw / 2)); top = max(0, min(h - ch, a.y * h - ch / 2))
    img = photo.crop((round(left), round(top), round(left + cw), round(top + ch)))
    # Shrink without smearing: LANCZOS to 4x, then BOX averages each 4x4 block into one clean
    # pixel; a light sharpen keeps edges (eyes, hair) one crisp step. Small radius: no halo.
    small = img.resize((pw * 4, ph * 4), Image.LANCZOS).resize((pw, ph), Image.BOX)
    if a.sharp:
        small = small.filter(ImageFilter.UnsharpMask(radius=0.6, percent=a.sharp, threshold=3))
    if a.smooth:   # calm the photo's grain first, so flat areas get one colour instead of speckles
        small = small.filter(ImageFilter.MedianFilter(3)) if a.smooth >= 2 else \
            Image.blend(small, small.filter(ImageFilter.MedianFilter(3)), 0.5)
    small = STYLES[style][1](small, a)
    if a.smooth:   # then drop lone pixels: each takes its neighbours' most common colour
        small = small.filter(ImageFilter.ModeFilter(3))

    mask = None
    if a.round:
        big = Image.new("L", (pw * 8, ph * 8), 0)
        ImageDraw.Draw(big).ellipse((0, 0, pw * 8 - 1, ph * 8 - 1), fill=255)
        mask = big.resize((pw, ph), Image.LANCZOS)

    def px(x, y):
        return None if mask is not None and mask.getpixel((x, y)) < 128 else small.getpixel((x, y))

    if a.fine:
        return quadrants(px, pw, ph), cols, rows
    lines = []
    for r in range(0, ph, 2):
        out = []
        for x in range(cols):
            t, b = px(x, r), px(x, r + 1)
            if t is None and b is None: out.append("\x1b[0m ")
            elif t is None: out.append("\x1b[0m\x1b[38;2;%d;%d;%dm\u2584" % b)
            elif b is None: out.append("\x1b[0m\x1b[38;2;%d;%d;%dm\u2580" % t)
            else: out.append("\x1b[38;2;%d;%d;%dm\x1b[48;2;%d;%d;%dm\u2580" % (t + b))
        lines.append("".join(out) + "\x1b[0m")
    return lines, cols, rows


# quadrant characters by which of the 4 pixels (top-left 1, top-right 2, bottom-left 4,
# bottom-right 8) take the foreground colour
QUAD = " \u2598\u259d\u2580\u2596\u258c\u259e\u259b\u2597\u259a\u2590\u259c\u2584\u2599\u259f\u2588"


def dist(p, q): return sum((p[i] - q[i]) ** 2 for i in range(3))


def quadrants(px, pw, ph):
    """2 x 2 pixels per character. A character has only two colours (text and background), so
    each one takes the pair of its pixels' colours that loses the least."""
    lines = []
    for r in range(0, ph, 2):
        out = []
        for c in range(0, pw, 2):
            cell = [px(c, r), px(c + 1, r), px(c, r + 1), px(c + 1, r + 1)]
            shown = [p for p in cell if p is not None]
            if not shown:
                out.append("\x1b[0m "); continue
            uniq = list(dict.fromkeys(shown))
            if len(uniq) == 1:
                fg, bg = uniq[0], None
            else:
                best = None
                for i in range(len(uniq)):
                    for j in range(i + 1, len(uniq)):
                        err = sum(min(dist(p, uniq[i]), dist(p, uniq[j])) for p in shown)
                        if best is None or err < best[0]:
                            best = (err, uniq[i], uniq[j])
                fg, bg = best[1], best[2]
            transparent = len(shown) < 4
            if transparent:                   # round crop edge: one colour on the terminal's own background
                fg = max(set(shown), key=shown.count) if bg is None else fg
                bits = sum(1 << k for k, p in enumerate(cell) if p is not None)
                out.append("\x1b[0m\x1b[38;2;%d;%d;%dm%s" % (fg + (QUAD[bits],)))
                continue
            if bg is None:
                out.append("\x1b[0m\x1b[38;2;%d;%d;%dm\u2588" % fg); continue
            bits = sum(1 << k for k, p in enumerate(cell) if dist(p, fg) <= dist(p, bg))
            out.append("\x1b[38;2;%d;%d;%dm\x1b[48;2;%d;%d;%dm%s" % (fg + bg + (QUAD[bits],)))
        lines.append("".join(out) + "\x1b[0m")
    return lines


def compact(lines):
    """The same picture with fewer colour codes: only what changes from one character to the next.
    The console handles every code separately; a photo written out in full took a second to appear."""
    done = []
    for line in lines:
        out, fg, bg, now = [], None, None, (None, None)     # now: the colours the terminal has at this point
        for code, ch in re.findall(r"\x1b\[([\d;]*)m|([^\x1b])", line):
            if not ch:
                n = [int(x or 0) for x in code.split(";")]
                while n:
                    if n[0] == 38: fg, n = tuple(n[2:5]), n[5:]
                    elif n[0] == 48: bg, n = tuple(n[2:5]), n[5:]
                    else: fg, bg, n = None, None, n[1:]
                continue
            if bg and fg == bg: ch = " "                    # one colour: the background alone shows it
            want = (now[0] if ch == " " else fg, bg)        # a space has no text colour
            sgr = []
            if (now[1] and not want[1]) or (now[0] and not want[0]):
                sgr.append("0"); now = (None, None)
                if ch == " ": want = (None, bg)
            if want[0] and want[0] != now[0]: sgr.append("38;2;%d;%d;%d" % want[0])
            if want[1] and want[1] != now[1]: sgr.append("48;2;%d;%d;%d" % want[1])
            if sgr: out.append("\x1b[%sm" % ";".join(sgr))
            out.append(ch); now = want
        done.append("".join(out) + ("\x1b[0m" if now != (None, None) else ""))
    return done


def ask_style(photo, a, cell):
    """Show the photo in every style, side by side, and ask which one."""
    names = list(STYLES)
    logos = [make(photo, a, n, cell) for n in names]
    width = shutil.get_terminal_size((120, 40)).columns
    each = logos[0][1] + 4
    per = max(1, (width - 2) // each)
    print()
    for i in range(0, len(names), per):
        group = list(range(i, min(i + per, len(names))))
        print("  " + "".join(("%d %s" % (k + 1, names[k])).ljust(each) for k in group))
        for r in range(logos[0][2]):
            print("  " + "".join(logos[k][0][r] + " " * (each - logos[k][1]) for k in group))
        print("  " + "".join(STYLES[names[k]][0][:each - 2].ljust(each) for k in group))
        print()
    while True:
        try:
            ans = input("  Style (1-%d or a name, Enter = 1 natural): " % len(names)).strip().lower()
        except EOFError:
            ans = ""
        if not ans:
            return names[0]
        if ans.isdigit() and 1 <= int(ans) <= len(names):
            return names[int(ans) - 1]
        if ans in STYLES:
            return ans
        print("  Pick a number from 1 to %d, or one of: %s" % (len(names), ", ".join(names)))


def main():
    os.system("")                                       # turn on colour escapes in the Windows console
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")

    # `--redo`: the photo and options used last time (logo.local.json), extra options on top
    if sys.argv[1:2] == ["--redo"]:
        try:
            with open(os.path.join(HERE, "logo.local.json"), encoding="utf-8") as f:
                saved = json.load(f)
        except OSError:
            sys.exit("No photo logo to redo. Make one first: dot logo <photo>")
        argv = [saved.pop("image")]
        for k, v in saved.items():
            argv += ["--" + k] if v is True else ["--" + k, str(v)]
        sys.argv[1:] = argv + sys.argv[2:]

    ap = argparse.ArgumentParser(description="Photo -> pixel-art fastfetch logo.")
    ap.add_argument("image")
    ap.add_argument("--style", choices=list(STYLES) + ["ask"])
    ap.add_argument("--colors", type=int, default=0)
    ap.add_argument("--vivid", type=float, default=1.25)
    ap.add_argument("--tones", type=int, default=0)
    ap.add_argument("--grey", action="store_true")
    ap.add_argument("--zoom", type=float, default=1.0)
    ap.add_argument("--x", type=float, default=0.5)
    ap.add_argument("--y", type=float, default=0.5)
    ap.add_argument("--round", action="store_true")
    ap.add_argument("--fine", action="store_true")
    ap.add_argument("--smooth", type=int, default=0)
    ap.add_argument("--coarse", action="store_true")
    ap.add_argument("--cols", type=int, default=0)
    ap.add_argument("--rows", type=int, default=14)
    ap.add_argument("--cell", type=float, default=0)
    ap.add_argument("--sharp", type=int, default=150)
    ap.add_argument("--out", default=os.path.join(HERE, "logo.local.txt"))
    a = ap.parse_args()
    a.image = find_image(a.image)
    if a.grey or (a.tones and not a.style):
        a.style = "grey"
    a.tones = a.tones or 8
    if a.coarse:
        a.fine = False

    photo = ImageOps.exif_transpose(Image.open(a.image)).convert("RGB")
    here = this_terminal()
    if a.style in (None, "ask"):
        if a.style == "ask" or (sys.stdin.isatty() and sys.stdout.isatty()):
            a.style = ask_style(photo, a, a.cell or cell_aspect(here))
        else:
            a.style = "natural"

    # one logo per terminal (logo.local.<terminal>.txt + .size), and logo.local.txt for this one
    base = os.path.splitext(a.out)[0]
    made = {}
    for term in TERMS:
        cell = a.cell if (a.cell and term == here) else cell_aspect(term)
        lines, cols, rows = make(photo, a, a.style, cell)
        lines = compact(lines)
        made[term] = (lines, cols, rows)
        for path in ([base + "." + term + ".txt"] + ([a.out] if term == here else [])):
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write("\n".join(lines) + "\n")
            with open(os.path.splitext(path)[0] + ".size", "w", newline="\n") as f:
                f.write("%d %d\n" % (cols, rows))

    # what was asked, so `dot logo-redo` can make it again
    with open(base + ".json", "w", encoding="utf-8", newline="\n") as f:
        keep = {k: v for k, v in vars(a).items() if k not in ("out", "cell", "grey", "coarse") and v not in (None, False, 0)}
        json.dump(keep, f, indent=2)
    print("wrote %s: style %s, %s" % (os.path.basename(a.out), a.style,
          ", ".join("%s %dx%d" % (t, made[t][1], made[t][2]) for t in TERMS)))


if __name__ == "__main__":
    main()
