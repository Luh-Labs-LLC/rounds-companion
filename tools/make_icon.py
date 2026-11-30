"""Draw the Rounds by StatLab app icon. Needs Pillow.

The style follows the StatLab Sports Network dark-mode icon: neon, angular,
leaning purple shapes with a soft glow on true black, three small bars in
red, amber and green, and a mint trend arrow. The Rounds mark is its own and
is about golf: a faceted neon putting green with a cup, a purple pin standing
in it, a pennant flag made of the three StatLab bars, and a golf ball with the
trend arrow rising from it. Every shape is drawn here from primitives; no
logo file, image or font from StatLab or anywhere else is used.

Usage: python tools/make_icon.py ios/RoundsCompanion/Assets.xcassets/AppIcon.appiconset/AppIcon.png
"""
import math
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

# StatLab dark-icon colour values.
PURPLE = (155, 58, 250)
PURPLE_LIGHT = (214, 140, 255)
PURPLE_SHADE = (112, 30, 220)
RED = (240, 120, 122)
AMBER = (240, 190, 80)
GREEN = (110, 228, 170)
MINT = (136, 225, 185)
GLOW = (150, 60, 255)
# Turf and ball.
TURF_LIGHT = (120, 235, 160)
TURF = (34, 150, 88)
TURF_DEEP = (14, 82, 46)
TURF_FLOOR = (8, 52, 30)
TURF_GLOW = (40, 200, 110)
CUP = (6, 2, 14)
BALL = (248, 248, 252)
BALL_SHADE = (196, 196, 214)
BALL_GLOW = (230, 230, 255)
DIMPLE = (150, 150, 175)

out = sys.argv[1]
N = 1024
S = N * 3  # supersample, then downscale for smooth edges

layers = []  # (fill image, mask), painted in order
glows = []   # (colour, mask, blur radius, strength), painted first


def P(pts):
    return [(x * S, y * S) for x, y in pts]


def solid(colour):
    return Image.new("RGB", (S, S), colour)


def vertical_gradient(top, bottom, y0=0.0, y1=1.0):
    """top colour above y0, bottom colour below y1, blended between."""
    g = Image.new("RGB", (1, 512))
    for i in range(512):
        t = min(1, max(0, (i / 511 - y0) / max(1e-6, y1 - y0)))
        g.putpixel((0, i), tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))
    return g.resize((S, S))


def poly_mask(pts, width=0):
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    if width:
        d.line(pts + [pts[0]], fill=255, width=width, joint="curve")
    else:
        d.polygon(pts, fill=255)
    return m


def ellipse_mask(box):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).ellipse(P(box), fill=255)
    return m


def neon_shape(pts, top, bottom, rim, glow=GLOW, rim_w=.012, span=(0, 1)):
    """A gradient face with a bright rim inside its edge, glowing."""
    pts = P(pts)
    face = poly_mask(pts)
    layers.append((vertical_gradient(top, bottom, *span), face))
    if rim_w:
        layers.append((solid(rim), ImageChops.multiply(poly_mask(pts, int(rim_w * S)), face)))
    if glow:
        glows.append((glow, face, .03, .7))


def neon_bar(pts, colour):
    """A StatLab bar: bright rim, dark tinted core, glowing in its colour."""
    pts = P(pts)
    face = poly_mask(pts)
    layers.append((solid(tuple(int(v * .40) for v in colour)), face))
    layers.append((solid(colour), ImageChops.multiply(poly_mask(pts, int(.016 * S)), face)))
    glows.append((colour, face, .02, .6))


def faceted_oval(cx, cy, rx, ry, n=10, rot=.2):
    return [(cx + rx * math.cos(2 * math.pi * i / n + rot), cy + ry * math.sin(2 * math.pi * i / n + rot))
            for i in range(n)]


def golf_ball(cx, cy, r):
    ball = ellipse_mask([(cx - r, cy - r), (cx + r, cy + r)])
    layers.append((vertical_gradient(BALL, BALL_SHADE, cy - r, cy + r), ball))
    glows.append((BALL_GLOW, ball, .018, .55))
    # Dimples on a hex grid, fainter toward the rim.
    dimples = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(dimples)
    step, dr = r * .42, r * .085
    row, y = 0, cy - r
    while y <= cy + r:
        x = cx - r + (step / 2 if row % 2 else 0)
        while x <= cx + r:
            dist = math.hypot(x - cx, y - cy)
            if dist < r * .82:
                d.ellipse([(x - dr) * S, (y - dr) * S, (x + dr) * S, (y + dr) * S], fill=int(120 * (1 - dist / r) + 40))
            x += step
        y += step * .87
        row += 1
    layers.append((solid(DIMPLE), ImageChops.multiply(dimples, ball)))


# The putting green: a faceted oval in perspective, two-tone turf.
gx, gy = .50, .80
neon_shape(faceted_oval(gx, gy, .36, .095), TURF, TURF_DEEP, TURF_LIGHT, glow=TURF_GLOW, rim_w=.010, span=(.70, .90))
neon_shape(faceted_oval(gx + .01, gy + .012, .29, .066), TURF_DEEP, TURF_FLOOR, TURF_DEEP, glow=None, rim_w=0,
           span=(.74, .88))

# The cup, with a lit rim.
cupx, cupy = .44, .80
layers.append((solid(TURF_LIGHT), ellipse_mask([(cupx - .055, cupy - .02), (cupx + .055, cupy + .02)])))
layers.append((solid(CUP), ellipse_mask([(cupx - .046, cupy - .013), (cupx + .046, cupy + .017)])))

# The pin: a leaning purple bar standing in the cup, chamfered top, two faces.
x0b, x1b, yb = cupx - .04, cupx + .03, cupy + .002   # bottom edge
x0t, x1t, yt = .50, .57, .13                         # top edge
neon_shape([(x0b, yb), (x1b, yb), (x1t, yt), (x0t + .03, yt), (x0t - .01, yt + .06)],
           PURPLE_LIGHT, PURPLE, PURPLE_LIGHT, rim_w=.010)
mid_b, mid_t = (x0b + x1b) / 2 + .004, (x0t + x1t) / 2 + .004
neon_shape([(mid_b, yb - .01), (x1b - .01, yb - .01), (x1t - .01, yt + .01), (mid_t, yt + .01)],
           PURPLE, PURPLE_SHADE, PURPLE, glow=None, rim_w=0)


def pin_right_x(y):
    return x1b + (yb - y) / (yb - yt) * (x1t - x1b)


# The flag: the three StatLab bars, their ends cut along one diagonal into a pennant.
tip_x, top_y, depth = pin_right_x(yt) + .33, yt + .02, .28


def pennant_x(y):
    return tip_x - (y - top_y) / depth * (tip_x - pin_right_x(top_y + depth))


bar_h, gap = .075, .02
for i, colour in enumerate([GREEN, AMBER, RED]):
    y0 = top_y + i * (bar_h + gap)
    y1 = y0 + bar_h
    l0, l1 = pin_right_x(y0) + .012, pin_right_x(y1) + .012
    neon_bar([(l1, y1), (pennant_x(y1), y1), (pennant_x(y0), y0), (l0, y0)], colour)

# The trend arrow, rising off the green from the ball, then the ball over it.
bx, by, br = .63, .79, .045
trend = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(trend)
d.line(P([(bx + .02, by - .03), (.69, .69), (.735, .725), (.82, .61)]), fill=255, width=int(.017 * S), joint="curve")
d.polygon(P([(.87, .54), (.79, .58), (.845, .625)]), fill=255)
layers.append((solid(MINT), trend))
glows.append((MINT, trend, .02, .6))
golf_ball(bx, by, br)

# Paint: glows first, then the shapes over them.
img = Image.new("RGB", (S, S), (0, 0, 0))
for colour, mask, radius, strength in glows:
    img.paste(solid(colour), (0, 0),
              mask.filter(ImageFilter.GaussianBlur(S * radius)).point(lambda v, k=strength: int(v * k)))
for fill, mask in layers:
    img.paste(fill, (0, 0), mask)

# App Store icons: 1024x1024, square corners (iOS applies the mask), no alpha.
img = img.resize((N, N), Image.LANCZOS).convert("RGB")
img.save(out, "PNG")
print(out, img.size, img.mode)
