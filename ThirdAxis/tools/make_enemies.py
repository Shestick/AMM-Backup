"""Generates the enemy sprites: assets/sprites/{warden,seraph}_*.svg and transparent 1024x1024 PNGs (rendered by headless Edge).
Every sprite is a right half of faceted polygons mirrored around x = 512. Run: python ThirdAxis/tools/make_enemies.py
No green here: green is reserved for projectiles the player can parry."""
import math, pathlib, subprocess, tempfile
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sprites"
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
C = 512
STATES = {  # accent, core, glow radius scale, base tint
    "idle":   ("#BB0000", "#E03030", 0.55, 0.0),
    "charge": ("#FF5A1F", "#FFE0A0", 1.0, 0.0),
    "hit":    ("#FFFFFF", "#FFFFFF", 0.7, 0.75),
}
def mix(a, b, t):
    a, b = [[int(h[i:i+2], 16) for i in (1, 3, 5)] for h in (a, b)]
    return "#%02X%02X%02X" % tuple(round(p + (q - p) * t) for p, q in zip(a, b))
def gray(v): return mix("#14141A", "#9A9AA8", v)
def poly(pts, fill, w=5):
    return '<polygon points="%s" fill="%s" stroke="#0B0B0F" stroke-width="%s" stroke-linejoin="round"/>' % (
        " ".join("%.1f,%.1f" % p for p in pts), fill, w)
def both(pts, v, tint, color=None, w=5):
    """Right half and its mirror; the mirror is slightly lighter (light from the left)."""
    r = []
    for side, dv in ((1, -0.05), (-1, 0.09)):
        f = color or mix(gray(max(0, min(1, v + dv))), "#FFFFFF", tint)
        r.append(poly([(C + side * x, y) for x, y in pts], f, w))
    return "".join(r)
def ngon(n, r, cy, rot=0, cx=C):
    return [(cx + r * math.cos(rot + 2*math.pi*i/n), cy + r * math.sin(rot + 2*math.pi*i/n)) for i in range(n)]
def maw(n, r, cy, st, rot):
    """Faceted barrel: a bevelled rim, a dark hole and a glowing core."""
    acc, core, k, t = st
    o, i = ngon(n, r, cy, rot), ngon(n, r * 0.74, cy, rot)
    s = ""
    for a in range(n):
        b = (a + 1) % n
        mid = rot + 2*math.pi*(a + .5)/n
        v = 0.45 - 0.35 * math.sin(mid + math.pi/4)
        s += poly([o[a], o[b], i[b], i[a]], mix(gray(max(0.1, v)), "#FFFFFF", t))
    s += poly(i, "#08080C")
    s += '<circle cx="512" cy="%d" r="%.1f" fill="url(#g)"/>' % (cy, r * 0.74)
    s += poly(ngon(n, r * 0.4 * (0.6 + 0.4*k), cy, rot + math.pi/n), acc, 4)
    return s + poly(ngon(n, r * 0.24 * (0.6 + 0.4*k), cy, rot), core, 0)
def warden(st):
    acc, core, k, t = st
    B = lambda p, v, c=None: both(p, v, t, c)
    cy, s = 530, ""
    s += B([(40,750),(165,715),(235,850),(150,880),(95,850)], .28)            # thigh
    s += B([(150,880),(235,850),(250,985),(105,985),(112,930)], .40)          # shin
    s += B([(112,930),(150,880),(170,985),(105,985)], .20)
    s += B([(345,450),(410,440),(440,610),(385,655),(335,570)], .22)          # arm
    s += B([(385,655),(440,610),(480,720),(465,800),(385,800)], .42)          # forearm
    s += B([(385,655),(425,720),(385,800)], .26)
    for x, d in ((385,-30),(415,0),(443,28)):                                  # claws
        s += B([(x,795),(x+27,795),(x+8+d,900)], .85)
    s += B([(75,130),(130,150),(215,25),(230,165),(110,235)], .62)            # horn
    s += B([(130,150),(215,25),(230,165)], .42)
    s += B([(0,100),(72,118),(0,190)], .62)                                    # head
    s += B([(72,118),(112,205),(0,190)], .46)
    s += B([(0,190),(112,205),(88,290),(0,330)], .32)
    s += B([(18,240),(96,202),(88,238),(40,262)], 0, acc)                     # eye
    s += B([(0,330),(88,285),(245,345),(0,400)], .50)                         # chest facets
    s += B([(0,400),(245,345),(140,470),(0,400)], .38)
    s += B([(245,345),(285,500),(140,470)], .30)
    s += B([(285,500),(200,655),(140,560),(140,470)], .24)
    s += B([(200,655),(0,745),(0,660),(140,560)], .34)
    s += B([(0,400),(140,470),(140,560),(0,660)], .2)
    s += B([(0,745),(200,655),(180,745),(0,805)], .16)                         # hips
    s += B([(225,335),(330,245),(365,360)], .72)                               # shoulder
    s += B([(330,245),(445,345),(365,360)], .50)
    s += B([(445,345),(415,465),(365,360)], .30)
    s += B([(225,335),(365,360),(415,465),(280,455)], .42)
    s += B([(330,245),(375,175),(392,298)], .85)                               # shoulder spike
    s += B([(205,600),(262,505),(272,520),(212,625)], 0, acc)                  # rib stripe
    return s + maw(8, 148, cy, st, math.pi/8), cy, 148
def seraph(st):
    acc, core, k, t = st
    B = lambda p, v, c=None: both(p, v, t, c)
    cy, s = 500, ""
    for a, ln, w in ((-62, 455, 52), (-28, 490, 62), (8, 480, 60), (42, 430, 50)):  # wing blades
        r = math.radians(a); ux, uy = math.cos(r), math.sin(r); nx, ny = -uy, ux
        P = lambda d, o: (ux*d + nx*o, cy + uy*d + ny*o)
        s += B([P(150,0), P(250,-w), P(ln,0)], .62)
        s += B([P(150,0), P(ln,0), P(290,w*.8)], .30)
        s += B([P(330,-6), P(ln-25,0), P(330,8)], 0, acc)
    s += B([(0,640),(62,650),(0,985)], .48)                                    # tail
    s += B([(62,650),(112,610),(95,820)], .3)
    s += B([(0,95),(45,270),(0,330)], .66)                                     # crest
    s += B([(45,270),(120,175),(105,320)], .42)
    o, i = ngon(12, 238, cy, math.pi/12), ngon(12, 185, cy, math.pi/12)         # ring
    for a in range(12):
        b = (a+1) % 12
        v = .5 - .3*math.sin(2*math.pi*(a+.5)/12 + math.pi/12 + math.pi/4)
        s += poly([o[a], o[b], i[b], i[a]], mix(gray(v), "#FFFFFF", t))
    s += poly(i, mix("#17171E", "#FFFFFF", t))
    h = ngon(6, 165, cy, math.pi/6)                                            # faceted iris
    for a in range(6):
        b = (a+1) % 6
        s += poly([(C,cy), h[a], h[b]], mix(gray(.15 + .12*((a*2)%5)), "#FFFFFF", t))
    return s + maw(6, 125, cy, st, math.pi/6), cy, 125
def save(svg, f):
    """Writes f (.svg) and renders the .png next to it."""
    f.write_text(svg, encoding="utf-8")
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        h = pathlib.Path(tmp) / "p.html"
        h.write_text('<body style="margin:0;overflow:hidden">' + svg.replace("<svg ", '<svg style="display:block" '), encoding="utf-8")
        subprocess.run([EDGE, "--headless", "--disable-gpu", "--user-data-dir=" + tmp + "/u", "--hide-scrollbars",
            "--force-device-scale-factor=1", "--default-background-color=00000000", "--window-size=1024,1024",
            "--screenshot=" + str(f.with_suffix(".png")), h.as_uri()], check=True, capture_output=True, timeout=60)
def wrap(body, glow, reach):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>'
            '<radialGradient id="g"><stop offset="0" stop-color="%s"/><stop offset="%.2f" stop-color="%s" stop-opacity="0"/>'
            '</radialGradient></defs>%s</svg>') % (glow, reach, glow, body)
if __name__ == "__main__":
    for name, fn in (("warden", warden), ("seraph", seraph)):
        for sn, st in STATES.items():
            save(wrap(fn(st)[0], st[0], .4 + .6*st[2]), OUT / f"{name}_{sn}.svg")
