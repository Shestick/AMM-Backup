"""Generates the first-person mechanical fist: assets/sprites/fist_idle and fist_parry (.svg + transparent .png).
1024x1024, the forearm runs off the bottom edge: align the sprite's bottom with the screen's bottom.
Run: python ThirdAxis/tools/make_fist.py"""
import math, pathlib
from make_enemies import poly, ngon, mix, save, wrap
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sprites"
def steel(v): return mix("#23262E", "#D3D8E2", v)
def fist(wrist, angle, scale, ext, accent, core, power):
    """ext: how far the pistons push the hand out of the cuff; power: 0 idle, 1 parry."""
    s = ['<g transform="translate(%g %g) rotate(%g) scale(%g)">' % (*wrist, angle, scale)]
    P = lambda pts, v: s.append(poly(pts, steel(v)))
    A = lambda pts, c=accent: s.append(poly(pts, c, 4))
    # forearm
    P([(-100,40),(-45,40),(-75,800),(-190,800)], .62)
    P([(-45,40),(55,40),(85,800),(-75,800)], .44)
    P([(55,40),(105,40),(190,800),(85,800)], .24)
    for y in (170, 270):
        A([(-38-y*.04,y),(42+y*.04,y),(42+y*.04,y+22),(-38-y*.04,y+22)], accent if power else mix(accent, "#23262E", .45))
    # pistons
    for x in (-82, 0, 82):
        P([(x-17,30),(x+17,30),(x+17,-ext-40),(x-17,-ext-40)], .80)
        P([(x+3,30),(x+17,30),(x+17,-ext-40),(x+3,-ext-40)], .48)
    # cuff
    P([(-135,-8),(-50,-18),(-55,78),(-150,88)], .72)
    P([(-50,-18),(50,-18),(55,78),(-55,78)], .56)
    P([(50,-18),(135,-8),(150,88),(55,78)], .32)
    o = 26 * power
    P([(-135,-8),(-150,88),(-178-o,60-o),(-165-o,-10-o)], .45)
    P([(135,-8),(150,88),(178+o,60-o),(165+o,-10-o)], .20)
    s.append('<g transform="translate(0 %g)">' % -ext)
    # fingers behind the knuckles, then thumb, back of the hand, knuckles
    for i in range(4):
        x = -168 + 84*i; d = (18, 0, 6, 26)[i]
        P([(x+8,-265+d),(x+76,-265+d),(x+70,-318+d),(x+14,-318+d)], .30 - .04*i)
    P([(-122,-40),(-165,-60),(-222,-135),(-185,-160),(-140,-120)], .55)
    P([(-222,-135),(-232,-215),(-192,-250),(-165,-195),(-185,-160)], .70)
    P([(-118,-20),(-55,-30),(-70,-120),(-160,-190),(-146,-100)], .74)
    P([(-160,-190),(-70,-120),(70,-120),(160,-190)], .64)
    P([(-55,-30),(55,-30),(70,-120),(-70,-120)], .54)
    P([(118,-20),(55,-30),(70,-120),(160,-190),(146,-100)], .34)
    for i in range(4):
        x = -168 + 84*i; d = (18, 0, 6, 26)[i]
        P([(x,-185),(x+84,-185),(x+78,-235+d),(x+6,-235+d)], .60 - .08*i)
        P([(x+6,-235+d),(x+78,-235+d),(x+72,-278+d),(x+12,-278+d)], .86 - .09*i)
        A([(x+22,-246+d),(x+62,-246+d),(x+58,-266+d),(x+26,-266+d)], core if power else accent)
    # core on the back of the hand
    s.append(poly(ngon(8, 52, -100, math.pi/8, 0), steel(.30)))
    s.append(poly(ngon(8, 39, -100, math.pi/8, 0), "#08080C"))
    s.append(poly(ngon(8, 25 + 8*power, -100, math.pi/8, 0), accent, 4))
    if power: s.append(poly(ngon(8, 17, -100, math.pi/8, 0), core, 0))
    if power:  # shards of the deflection wave in front of the knuckles
        for k in range(-3, 4):
            a = math.radians(-90 + k*19); w = math.radians(6.5); ro = 345 - 8*abs(k)
            q = lambda r, t: (r*math.cos(t), -100 + r*math.sin(t))
            A([q(245,a-w), q(ro,a), q(245,a+w), q(268,a)], accent if k % 2 else core)
    return "".join(s) + "</g></g>"
A = "#00B050"
save(wrap(fist((600,760), -20, 1.12, 8, A, "#B8FFD0", 0), A, .8), OUT / "fist_idle.svg")
save(wrap(fist((560,650), -30, 1.06, 95, A, "#D8FFE6", 1), A, .8), OUT / "fist_parry.svg")
