"""Lovinity logo, v3: the assets/branding design redrawn as flat geometry.
Needs shapely, numpy, fonttools. Usage: build.py  (writes SVGs to website/brand/)
couple.json holds the couple's outlines, traced from assets/branding/logo_full.jpg."""
import json, math, os
import numpy as np
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely import affinity as af

HERE = os.path.dirname(os.path.abspath(__file__))
OUT, FONTS = os.path.dirname(HERE), os.path.abspath(HERE+"/../../../assets/fonts")
COUPLE = json.load(open(HERE+"/couple.json"))
f = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")
NIGHT, INK = "#0A0A0A", "#FCEACD"

def ring_path(pts, smooth):
    pts = [tuple(p) for p in pts[:-1]]
    if not smooth:
        return "M" + "L".join(f"{f(x)} {f(y)}" for x, y in pts) + "Z"
    n = len(pts); d = f"M{f(pts[0][0])} {f(pts[0][1])}"          # Catmull-Rom as cubics
    for i in range(n):
        a, b, c, e = pts[i-1], pts[i], pts[(i+1) % n], pts[(i+2) % n]
        d += (f"C{f(b[0]+(c[0]-a[0])/6)} {f(b[1]+(c[1]-a[1])/6)} {f(c[0]-(e[0]-b[0])/6)} {f(c[1]-(e[1]-b[1])/6)} {f(c[0])} {f(c[1])}")
    return d + "Z"

def path(g, tol=.04, smooth=False):
    g = g.simplify(tol)
    polys = g.geoms if hasattr(g, "geoms") else [g]
    return "".join(ring_path(r.coords, smooth) for p in polys for r in [p.exterior, *p.interiors])

def loop(cx, cy, d, r, w):
    t = math.asin(r/d); s = math.sqrt(d*d-r*r); x, y = s*math.cos(t), s*math.sin(t); a0 = math.atan2(-y, x-d)
    arc = [(cx+d+r*math.cos(a), cy+r*math.sin(a)) for a in np.linspace(a0, -a0, 160)]
    pts = arc + [(2*cx-px, py) for px, py in arc]
    return LineString(pts + pts[:1]).buffer(w/2, quad_segs=32)

def fillet(g, r): return g.buffer(r, quad_segs=32).buffer(-r, quad_segs=32)

def spark(x, y, r):
    q = []
    for k in range(4):                                             # concave arcs between four points
        a = k*math.pi/2
        p0, p2 = (math.cos(a), math.sin(a)), (math.cos(a+math.pi/2), math.sin(a+math.pi/2))
        c = (.1*(p0[0]+p2[0]), .1*(p0[1]+p2[1]))
        for t in np.linspace(0, 1, 24, endpoint=False):
            q.append(tuple(x*0+(1-t)**2*p0[i]+2*t*(1-t)*c[i]+t*t*p2[i] for i in (0, 1)))
    return af.translate(af.scale(Polygon(q), r, r, origin=(0, 0)), x, y)

def rising(cx, cy, u, w=14.0, ws=16.5, weave=True, gap=4.6):
    """The L: a slim stem that sweeps into the loop's falling strand and runs on, unbroken, through the crossing."""
    d, r, w, ws = 66*u, 38*u, w*u, ws*u
    lp = loop(cx, cy, d, r, w); x1, top = cx-35*u, cy-178*u; x0 = x1-ws
    k = math.tan(math.asin(r/d)); line = lambda X: cy+(X-cx)*k
    strand = lambda a, b, h: LineString([(a, line(a)), (b, line(b))]).buffer(h, cap_style=2)
    if weave:                                                     # the rising strand passes behind
        e = 17*u; lp = lp.difference(strand(cx-e, cx+e, w/2+gap*u)).union(strand(cx-e-2*u, cx+e+2*u, w/2))
    stem = Polygon([(x0, top+ws*.42), (x1, top), (x1, line(x1)), (x0, line(x0))])   # angled cut
    base = unary_union([stem, strand(x0-22*u, cx, w/2)]); mid = (x0+x1)/2
    right = fillet(base, 34*u).intersection(box(mid, cy-130*u, cx-8*u, cy))
    left = fillet(unary_union([lp, stem]), 15*u).intersection(box(x0-34*u, cy-110*u, mid, line(x0)))
    return unary_union([lp, stem, left, right]).buffer(.5*u).buffer(-.5*u)

GOLD = ("#FCE3AE", "#F2C14E", "#EBAE72", "#E9A6A0"); BRONZE = ("#C9952F", "#B07D22", "#B46F4C", "#B8625A")
def grad(size, c):
    """Gold (him) flowing into rose (her), lit from the top left."""
    return (f'<defs><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="{f(size*.18)}" y1="{f(size*.1)}" x2="{f(size*.9)}" y2="{f(size*.86)}">'
            + "".join(f'<stop offset="{o}" stop-color="{x}"/>' for o, x in zip((0, .38, .72, 1), c)) + "</linearGradient></defs>")

def svg(name, size, parts, defs="", bg=None, pre=""):
    b = f'<rect width="{size}" height="{size}" fill="{bg}"/>' if bg else ""
    open(f"{OUT}/{name}.svg", "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" role="img" aria-label="Lovinity">{defs}{b}{pre}'
        + "".join(f'<path d="{d}" fill="{c}" fill-rule="evenodd"/>' for d, c in parts) + "</svg>\n")

THEMES = (("", GOLD, "#FFF4DC"), ("-light", BRONZE, "#B07D22"))
sym = path(rising(128, 204, 1.04)); sp = path(spark(170, 116, 29))
small = path(rising(128, 204, 1.04, w=18, ws=22, weave=False)); sps = path(spark(172, 112, 38))   # 16-28 px
for sfx, c, ink in THEMES:
    svg("lovinity-mark"+sfx, 256, [(sym, "url(#g)"), (sp, ink)], grad(256, c))
    svg("lovinity-mark-small"+sfx, 256, [(small, "url(#g)"), (sps, ink)], grad(256, c))
svg("lovinity-mark-mono", 256, [(sym+sp, "currentColor")])

# ---- emblem -------------------------------------------------------------------------
def person(file, seat_x, seat_y, h):
    g = Polygon(COUPLE[file]).simplify(.9).buffer(1.6).buffer(-3.2).buffer(1.6); x0, y0, x1, y1 = g.bounds
    k = h/(y1-y0)
    return af.translate(af.scale(af.translate(g, -(x0+x1)/2, -y1), k, k, origin=(0, 0)), seat_x, seat_y)

cx, cy, u = 256, 392, 1.8
g = rising(cx, cy, u, w=13, ws=15.5, weave=False); d = 66*u; seat = cy-38*u-6.5*u
gap = g.buffer(4.5, quad_segs=16); big = lambda q: max(q.geoms, key=lambda z: z.area) if hasattr(q, "geoms") else q
him = big(person("him", cx-d-14, seat+8, 124).difference(gap)); her = big(person("her", cx+d+4, seat+8, 124).difference(gap))
sky = Point(368, 116).buffer(38, quad_segs=48).difference(Point(380, 106).buffer(33.5, quad_segs=48))
t = np.linspace(0, 2*math.pi, 160); hx = 16*np.sin(t)**3; hy = -(13*np.cos(t)-5*np.cos(2*t)-2*np.cos(3*t)-np.cos(4*t))
heart = LineString(list(zip(cx+38+hx, cy-92+hy))).buffer(2, quad_segs=12)
s = spark(cx, cy, 36); body = g.difference(s.buffer(4.5, join_style=2, mitre_limit=1.6))
E = [path(body), path(him, .1, True)+path(her, .1, True), path(sky)+path(heart)]; es = path(unary_union([s, spark(386, 104, 15)]))
for sfx, c, ink in THEMES:
    glow = ('<defs><radialGradient id="h"><stop offset="0" stop-color="#FFE9B8" stop-opacity=".55"/><stop offset=".35" stop-color="#F2C14E" stop-opacity=".16"/>'
            f'<stop offset="1" stop-color="#F2C14E" stop-opacity="0"/></radialGradient></defs>')
    svg("lovinity-emblem"+sfx, 512, [*((q, "url(#g)") for q in E), (es, ink)], grad(512, c)+("" if sfx else glow),
        pre="" if sfx else f'<circle cx="{cx}" cy="{cy}" r="120" fill="url(#h)"/>')

# ---- wordmark: Space Grotesk, outlined ----------------------------------------------
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
def text(t, font, size, x, y, track=0):
    ft = TTFont(f"{FONTS}/{font}.ttf"); gs, cm, k = ft.getGlyphSet(), ft.getBestCmap(), size/ft["head"].unitsPerEm; d = ""
    for ch in t:
        pen = SVGPathPen(gs, ntos=lambda v: f(v)); gs[cm[ord(ch)]].draw(TransformPen(pen, (k, 0, 0, -k, x, y)))
        d += pen.getCommands(); x += gs[cm[ord(ch)]].width*k + track*size
    return d, x - track*size
word, ww = text("LOVINITY", "SpaceGrotesk-Medium", 100, 0, 72, .2)
TEXT = {"": "#F5F1E8", "-light": "#1E1A14"}
for sfx, c, ink in THEMES:
    open(f"{OUT}/lovinity-wordmark{sfx}.svg", "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {f(ww)} 74" role="img" aria-label="Lovinity"><path d="{word}" fill="{TEXT[sfx]}"/></svg>\n')
    k = .62                                                         # horizontal lockup
    open(f"{OUT}/lovinity-logo{sfx}.svg", "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {f(250+ww*k+10)} 256" role="img" aria-label="Lovinity">{grad(256, c)}'
        f'<path d="{sym}" fill="url(#g)"/><path d="{sp}" fill="{ink}"/><path transform="translate(272 128) scale({k*1.0})" d="{word}" fill="{TEXT[sfx]}"/></svg>\n')

# ---- app icon pieces: 1024 square, mark centred on its own bounds ---------------------
ib = unary_union([rising(128, 204, 1.04, w=15.5, ws=18.5), spark(172, 114, 33)]).bounds
isym, isp = path(rising(128, 204, 1.04, w=15.5, ws=18.5)), path(spark(172, 114, 33))
def icon(name, share, bg=False, mono=None):
    k = 1024*share/max(ib[2]-ib[0], ib[3]-ib[1]); tx, ty = 512-k*(ib[0]+ib[2])/2, 512-k*(ib[1]+ib[3])/2
    night = ('<defs><radialGradient id="n" cx=".5" cy=".64" r=".62"><stop offset="0" stop-color="#2B2015"/><stop offset="1" stop-color="#0A0A0A"/></radialGradient></defs>'
             '<rect width="1024" height="1024" fill="url(#n)"/>') if bg else ""
    open(f"{OUT}/{name}.svg", "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">{grad(256, GOLD)}{night}<g transform="translate({f(tx)} {f(ty)}) scale({k:.4f})">'
        f'<path d="{isym}" fill="{mono or "url(#g)"}"/><path d="{isp}" fill="{mono or "#FFF4DC"}"/></g></svg>\n')
icon("lovinity-app-icon", .62, bg=True); icon("lovinity-icon-foreground", .42); icon("lovinity-icon-mono", .42, mono="#fff"); icon("lovinity-splash", .36)

# ---- native shapes ---------------------------------------------------------------------
nb = unary_union([rising(128, 204, 1.04, w=20, ws=24, weave=False), spark(174, 110, 42)])
x0, y0, x1, y1 = nb.bounds; k = 22/max(x1-x0, y1-y0)
nb = af.translate(af.scale(af.translate(nb, -(x0+x1)/2, -(y0+y1)/2), k, k, origin=(0, 0)), 12, 12)
ROOT = os.path.abspath(HERE+"/../../..")
open(ROOT+"/android/app/src/main/res/drawable/ic_lovinity.xml", "w").write(
    '<?xml version="1.0" encoding="utf-8"?>\n<!-- Generated by website/brand/v3/build.py: one-colour mark for notifications and widgets. -->\n'
    '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n    android:width="24dp" android:height="24dp"\n    android:viewportWidth="24" android:viewportHeight="24">\n'
    f'    <path android:fillColor="#FFFFFFFF" android:fillType="evenOdd" android:pathData="{path(nb, .02)}" />\n</vector>\n')
g2 = nb.simplify(.03); rings = [q for p in (g2.geoms if hasattr(g2, "geoms") else [g2]) for q in (p.exterior, *p.interiors)]
print("Swift LovMark.rings:\n" + ",\n".join("        [" + ", ".join(f"({x:.2f}, {y:.2f})" for x, y in list(q.coords)[:-1]) + "]" for q in rings))
