"""Small SVG drawing helper for OPrep explanation diagrams.

All diagrams are original, drawn programmatically. Text uses the Mukta font
(installed to ~/.local/share/fonts so librsvg/pango can find it).
"""
import math, re, html
from PIL import ImageFont

FONT_DIR = "/home/claude/oprep/app/assets/fonts"
W = 1080

# palette (dark app)
BG = "#151A23"
CARD = "#1E2532"
CARD2 = "#252E3E"
LIME = "#C9F24D"
WHITE = "#F4F6FA"
GREY = "#9AA4B2"
DIM = "#5D6778"
LINE = "#C7CED9"
RED = "#FF6B6B"
BLUE = "#5B9BFF"
CYAN = "#4FD1C5"
ORANGE = "#FFB454"
PINK = "#F178B6"
VIOLET = "#A78BFA"
YELLOW = "#FFE066"
GREEN = "#6EE7A0"

_fonts = {}
from fontTools.ttLib import TTFont as _TT
_CMAP = set(_TT(f"{FONT_DIR}/Mukta-Regular.ttf").getBestCmap().keys())
_FB = {}


def _fb(size):
    k = round(size)
    if k not in _FB:
        _FB[k] = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", max(4, k))
    return _FB[k]


def _runlen(txt, size, w):
    tot, run, inm = 0.0, "", None
    for ch in txt + "\0":
        m = ord(ch) in _CMAP or ch in " \0"
        if ch == "\0" or (inm is not None and m != inm and ch != " "):
            if run:
                tot += _font(size, w).getlength(run) if inm else _fb(size).getlength(run)
            run, inm = "", None
            if ch == "\0":
                break
        run += ch
        if ch != " ":
            inm = m if inm is None else inm
    return tot


def _font(size, weight):
    key = (round(size), weight)
    if key not in _fonts:
        name = {400: "Mukta-Regular.ttf", 600: "Mukta-SemiBold.ttf", 800: "Mukta-ExtraBold.ttf"}[weight]
        _fonts[key] = ImageFont.truetype(f"{FONT_DIR}/{name}", max(4, round(size)),
                                         layout_engine=ImageFont.Layout.RAQM)
    return _fonts[key]


def _norm_weight(w):
    return 400 if w < 500 else (600 if w < 700 else 800)


_RICH = re.compile(r"(_\{[^}]*\}|\^\{[^}]*\})")


def plain(s):
    """Text with sub/sup markers removed (for measuring)."""
    return _RICH.sub(lambda m: m.group(0)[2:-1], s)


def measure(s, size, weight=400):
    w = _norm_weight(weight)
    total = 0.0
    for part in _RICH.split(s):
        if not part:
            continue
        if part.startswith("_{") or part.startswith("^{"):
            total += _runlen(part[2:-1], size * 0.68, w)
        else:
            total += _runlen(part, size, w)
    return total


def wrap(s, size, maxw, weight=400):
    lines = []
    for para in s.split("\n"):
        words = para.split(" ")
        cur = ""
        for wd in words:
            t = (cur + " " + wd).strip()
            if measure(t, size, weight) <= maxw or not cur:
                cur = t
            else:
                lines.append(cur)
                cur = wd
        lines.append(cur)
    return lines


def esc(s):
    return html.escape(s, quote=False)


def rich(s, size):
    """Convert X_{2} / X^{2} markers into tspans."""
    out = []
    shift = 0
    for part in _RICH.split(s):
        if not part:
            continue
        if part.startswith("_{") or part.startswith("^{"):
            d = round(size * 0.22) if part[0] == "_" else -round(size * 0.38)
            out.append(f'<tspan font-size="{size*0.68:.1f}" dy="{d - shift}">{esc(part[2:-1])}</tspan>')
            shift = d
        else:
            if shift:
                dx = f' dx="{size*0.27:.1f}"' if part.startswith(" ") else ""
                out.append(f'<tspan font-size="{size}" dy="{-shift}"{dx}>{esc(part.lstrip(" "))}</tspan>')
                shift = 0
            else:
                out.append(esc(part))
    return "".join(out)


class D:
    """A diagram canvas."""

    def __init__(self, h=1080, w=W, bg=BG):
        self.w, self.h = w, h
        self.el = []
        self.defs = []
        self.bg = bg
        self._markers = {}

    # ---------- primitives ----------
    def add(self, s):
        self.el.append(s)

    def rect(self, x, y, w, h, fill=CARD, stroke="none", sw=2, r=14, opacity=1, dash=None):
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.add(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{r}" fill="{fill}" '
                 f'stroke="{stroke}" stroke-width="{sw}" opacity="{opacity}"{d}/>')

    def line(self, x1, y1, x2, y2, color=LINE, sw=3, dash=None, cap="round", opacity=1):
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.add(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{color}" '
                 f'stroke-width="{sw}" stroke-linecap="{cap}" opacity="{opacity}"{d}/>')

    def circle(self, cx, cy, r, fill="none", stroke=LINE, sw=3, opacity=1, dash=None):
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.add(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r:.1f}" fill="{fill}" stroke="{stroke}" '
                 f'stroke-width="{sw}" opacity="{opacity}"{d}/>')

    def ellipse(self, cx, cy, rx, ry, fill="none", stroke=LINE, sw=3, opacity=1, rot=0, dash=None):
        t = f' transform="rotate({rot} {cx:.1f} {cy:.1f})"' if rot else ""
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.add(f'<ellipse cx="{cx:.1f}" cy="{cy:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{fill}" '
                 f'stroke="{stroke}" stroke-width="{sw}" opacity="{opacity}"{t}{d}/>')

    def path(self, d, fill="none", stroke=LINE, sw=3, opacity=1, dash=None, join="round", extra=""):
        da = f' stroke-dasharray="{dash}"' if dash else ""
        self.add(f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" '
                 f'stroke-linejoin="{join}" stroke-linecap="round" opacity="{opacity}"{da} {extra}/>')

    def poly(self, pts, fill="none", stroke=LINE, sw=3, opacity=1, closed=True):
        p = " ".join(f"{x:.1f},{y:.1f}" for x, y in pts)
        tag = "polygon" if closed else "polyline"
        self.add(f'<{tag} points="{p}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" '
                 f'stroke-linejoin="round" opacity="{opacity}"/>')

    def _marker(self, color, size=1.0):
        key = (color, size)
        if key not in self._markers:
            mid = f"ah{len(self._markers)}"
            s = 10 * size
            self.defs.append(
                f'<marker id="{mid}" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="{s/2.5:.1f}" '
                f'markerHeight="{s/2.5:.1f}" orient="auto-start-reverse" markerUnits="strokeWidth">'
                f'<path d="M0,0 L10,5 L0,10 L2.5,5 z" fill="{color}"/></marker>')
            self._markers[key] = mid
        return self._markers[key]

    def arrow(self, x1, y1, x2, y2, color=LINE, sw=3, both=False, dash=None, head=1.0):
        m = self._marker(color, head)
        d = f' stroke-dasharray="{dash}"' if dash else ""
        st = f' marker-start="url(#{m})"' if both else ""
        self.add(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{color}" '
                 f'stroke-width="{sw}" stroke-linecap="round" marker-end="url(#{m})"{st}{d}/>')

    def arrow_path(self, d, color=LINE, sw=3, both=False, dash=None, head=1.0):
        m = self._marker(color, head)
        da = f' stroke-dasharray="{dash}"' if dash else ""
        st = f' marker-start="url(#{m})"' if both else ""
        self.add(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{sw}" stroke-linecap="round" '
                 f'stroke-linejoin="round" marker-end="url(#{m})"{st}{da}/>')

    def mid_arrow(self, x1, y1, x2, y2, color=LINE, sw=3, frac=0.55, size=14):
        """Small filled arrowhead in the middle of a ray, pointing x1,y1 -> x2,y2."""
        mx, my = x1 + (x2 - x1) * frac, y1 + (y2 - y1) * frac
        a = math.atan2(y2 - y1, x2 - x1)
        p1 = (mx + size * math.cos(a), my + size * math.sin(a))
        p2 = (mx + size * 0.8 * math.cos(a + 2.5), my + size * 0.8 * math.sin(a + 2.5))
        p3 = (mx + size * 0.8 * math.cos(a - 2.5), my + size * 0.8 * math.sin(a - 2.5))
        self.poly([p1, p2, p3], fill=color, stroke=color, sw=1)

    def text(self, x, y, s, size=28, color=WHITE, weight=400, anchor="start", opacity=1, rot=0):
        t = f' transform="rotate({rot} {x:.1f} {y:.1f})"' if rot else ""
        self.add(f'<text x="{x:.1f}" y="{y:.1f}" font-family="Mukta" font-size="{size}" '
                 f'font-weight="{_norm_weight(weight)}" fill="{color}" text-anchor="{anchor}" '
                 f'opacity="{opacity}"{t}>{rich(s, size)}</text>')

    def mtext(self, x, y, s, size=28, color=WHITE, weight=400, anchor="start", maxw=None, lh=1.3):
        """Multi-line text; y is baseline of first line. Returns y after last line (baseline+descent)."""
        lines = wrap(s, size, maxw, weight) if maxw else s.split("\n")
        for i, ln in enumerate(lines):
            self.text(x, y + i * size * lh, ln, size, color, weight, anchor)
        return y + (len(lines) - 1) * size * lh + size * 0.35

    def text_h(self, s, size, maxw, lh=1.3, weight=400):
        n = len(wrap(s, size, maxw, weight)) if maxw else len(s.split("\n"))
        return n * size * lh

    def label_box(self, x, y, w, s, size=26, fill=CARD2, color=WHITE, weight=600, stroke="none",
                  pad=14, r=12, h=None, sub=None, subsize=None, subcolor=GREY, anchor="middle"):
        """Box with centered (wrapped) text. Returns (x,y,w,h)."""
        lines = wrap(s, size, w - 2 * pad, weight)
        sublines = wrap(sub, subsize or size * 0.8, w - 2 * pad) if sub else []
        ss = subsize or size * 0.8
        th = len(lines) * size * 1.25 + (len(sublines) * ss * 1.25 if sub else 0)
        bh = h or th + 2 * pad
        self.rect(x, y, w, bh, fill=fill, stroke=stroke, r=r)
        cy = y + (bh - th) / 2 + size * 0.95
        tx = x + w / 2 if anchor == "middle" else x + pad
        for ln in lines:
            self.text(tx, cy, ln, size, color, weight, anchor)
            cy += size * 1.25
        cy = cy - size * 1.25 + size * 0.3 + ss * 1.1 if sub else cy
        for ln in sublines:
            self.text(tx, cy, ln, ss, subcolor, 400, anchor)
            cy += ss * 1.25
        return x, y, w, bh

    def pill(self, x, y, s, size=24, fill=LIME, color=BG, weight=800, pad=14, anchor="start"):
        tw = measure(s, size, weight)
        w = tw + 2 * pad
        h = size * 1.5
        if anchor == "middle":
            x -= w / 2
        self.rect(x, y, w, h, fill=fill, r=h / 2)
        self.text(x + w / 2, y + h / 2 + size * 0.36, s, size, color, weight, "middle")
        return w, h

    def callout(self, px, py, tx, ty, t1, t2=None, col=WHITE, anchor="start", s1=24, s2=19, dot=True):
        """Label (t1 bold, t2 grey) with baseline at (tx,ty) and a leader line to point (px,py).
        Leader ends just outside the text block (below it if the label is above the point)."""
        w1 = measure(t1, s1, 700)
        subl = t2.split("\n") if t2 else []
        w2 = max([measure(x, s2) for x in subl] or [0])
        bw = max(w1, w2)
        bottom = ty + s2 * 1.3 * len(subl) + 8
        top = ty - s1 * 0.95
        if anchor == "start":
            x0, x1 = tx, tx + bw
        elif anchor == "end":
            x0, x1 = tx - bw, tx
        else:
            x0, x1 = tx - bw / 2, tx + bw / 2
        if x0 - 4 <= px <= x1 + 4:
            ex = px
        else:
            ex = min(max(px, x0 + 10), x1 - 10)
        if py > bottom:
            ey = bottom
        elif py < top:
            ey = top
        else:
            ey = (top + bottom) / 2
            ex = x0 - 8 if px < x0 else x1 + 8
        self.line(px, py, ex, ey, GREY, 2)
        if dot:
            self.circle(px, py, 4.5, fill=col, stroke="none")
        self.text(tx, ty, t1, s1, col, 700, anchor)
        for i, x in enumerate(subl):
            self.text(tx, ty + s2 * 1.3 * (i + 1) + 2, x, s2, GREY, 400, anchor)

    def num(self, x, y, n, col=LIME, r=17, size=20, lx=None, ly=None):
        """Numbered marker at (x,y); optional leader to (lx,ly)."""
        if lx is not None:
            self.line(x, y, lx, ly, WHITE, 2)
            self.circle(lx, ly, 3.5, fill=WHITE, stroke="none")
        self.circle(x, y, r, fill=col, stroke=BG, sw=3)
        self.text(x, y + size * 0.36, str(n), size, BG, 800, "middle")

    # ---------- composite ----------
    def header(self, title, sub=None, y=0):
        self.rect(0, y, self.w, 6, fill=LIME, r=0)
        self.text(48, y + 74, title, 46, WHITE, 800)
        yy = y + 74
        if sub:
            yy = self.mtext(48, y + 120, sub, 27, GREY, 400, maxw=self.w - 96)
        return yy + 30

    def footer(self, note=None):
        y = self.h - 26
        if note:
            self.mtext(48, self.h - 70, note, 22, GREY, 400, maxw=self.w - 250)
        self.text(self.w - 40, y, "OPrep · ALFA Academy", 20, DIM, 600, "end")

    def table(self, x, y, colw, rows, size=25, head=True, hfill=LIME, hcolor=BG, zebra=(CARD, CARD2),
              pad=12, colors=None, weights=None, lh=1.25, aligns=None):
        """rows: list of lists of strings. colors: per-column colours for body. returns bottom y."""
        cy = y
        tw = sum(colw)
        for ri, row in enumerate(rows):
            is_head = head and ri == 0
            wt = 800 if is_head else 400
            linesets = []
            for ci, cell in enumerate(row):
                cw = colw[ci] - 2 * pad
                w_ = wt if is_head else ((weights or [400] * len(row))[ci])
                linesets.append(wrap(cell, size, cw, w_))
            nl = max(len(l) for l in linesets)
            rh = nl * size * lh + 2 * pad
            fill = hfill if is_head else zebra[(ri - (1 if head else 0)) % 2]
            r = 10 if (ri == 0 or ri == len(rows) - 1) else 0
            self.rect(x, cy, tw, rh, fill=fill, r=r if is_head else 0)
            cx = x
            for ci, lines in enumerate(linesets):
                col = hcolor if is_head else ((colors or [WHITE] * len(row))[ci])
                w_ = wt if is_head else ((weights or [400] * len(row))[ci])
                al = (aligns or ["start"] * len(row))[ci]
                ty = cy + pad + size * 0.98 + (nl - len(lines)) * size * lh / 2
                for ln in lines:
                    tx = cx + pad if al == "start" else cx + colw[ci] / 2
                    self.text(tx, ty, ln, size, col, w_, al)
                    ty += size * lh
                cx += colw[ci]
            cy += rh
        return cy

    def g(self, dx=0, dy=0):
        self.add(f'<g transform="translate({dx},{dy})">')

    def endg(self):
        self.add('</g>')

    def svg(self):
        defs = f"<defs>{''.join(self.defs)}</defs>" if self.defs else ""
        bg = f'<rect width="{self.w}" height="{self.h}" fill="{self.bg}"/>' if self.bg else ""
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" '
                f'viewBox="0 0 {self.w} {self.h}">{defs}{bg}{"".join(self.el)}</svg>')


REG = []


def diagram(**meta):
    """Decorator: register a diagram builder with its manifest metadata."""
    def deco(fn):
        meta["fn"] = fn
        REG.append(meta)
        return fn
    return deco
