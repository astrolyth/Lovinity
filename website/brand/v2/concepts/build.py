"""Generates the three L + infinity concept marks (black-first, 256 canvas)."""
from math import sqrt
from pathlib import Path

OUT = Path(__file__).parent
f = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")


def lemniscate(cx, cy, r):
    """Geometric infinity: two circles radius r, 45° tangents crossing at (cx, cy).
    Closed arc path starting at the leftmost point P0, heading down."""
    d = r * sqrt(2)
    h = d / 2
    P0 = (cx - d - r, cy)
    TLl, TLu = (cx - h, cy + h), (cx - h, cy - h)
    TRl, TRu = (cx + h, cy + h), (cx + h, cy - h)
    path = (
        f"M{f(P0[0])} {f(cy)}"
        f"A{f(r)} {f(r)} 0 0 0 {f(TLl[0])} {f(TLl[1])}"  # left lobe, under
        f"L{f(TRu[0])} {f(TRu[1])}"                        # cross up-right
        f"A{f(r)} {f(r)} 0 1 1 {f(TRl[0])} {f(TRl[1])}"  # right lobe, round
        f"L{f(TLu[0])} {f(TLu[1])}"                        # cross up-left
        f"A{f(r)} {f(r)} 0 0 0 {f(P0[0])} {f(cy)}"        # left lobe, over
    )
    return path, P0


def svg(body, label):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256" '
            f'role="img" aria-label="{label}">\n{body}\n</svg>\n')


def stroke(d, w, color="#000"):
    return (f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{f(w)}" '
            f'stroke-linecap="round" stroke-linejoin="round"/>')


# A — Endless L: one continuous line; the stem turns a true L corner and the foot rolls into an infinity.
r, cx, cy = 31, 152, 172
d = r * sqrt(2)
lx, h = cx - d, d / 2
a = (f"M46 40L46 {f(cy + r)}L{f(lx)} {f(cy + r)}"                       # stem + foot
     f"A{r} {r} 0 0 0 {f(cx - h)} {f(cy + h)}L{f(cx + h)} {f(cy - h)}"   # under left lobe, cross
     f"A{r} {r} 0 1 1 {f(cx + h)} {f(cy + h)}L{f(cx - h)} {f(cy - h)}"   # round right lobe, cross
     f"A{r} {r} 0 1 0 {f(lx)} {f(cy + r)}")                              # over left lobe back to foot
(OUT / "a-endless.svg").write_text(svg(stroke(a, 20), "Lovinity — Endless L"))

# B — Embrace: a bold L holding an infinity in its corner (frame + bond).
inf, _ = lemniscate(140, 152, 27)
(OUT / "b-embrace.svg").write_text(svg(stroke("M52 40L52 204L216 204", 20) + "\n" + stroke(inf, 14), "Lovinity — Embrace"))

# C — Engraved: a solid L with the infinity cut through its foot (negative space).
# shortcut: knockout drawn as a white stroke; needs a boolean subtract before final export.
inf, _ = lemniscate(134, 180, 21)
(OUT / "c-engraved.svg").write_text(svg('<path d="M36 32H98V132H224V228H36Z"/>\n' + stroke(inf, 12, "#fff"), "Lovinity — Engraved"))
print("ok")
