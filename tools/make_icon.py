"""Draw the Rounds Companion app icon (original flat geometric art). Needs Pillow.

The look follows the StatLab family: true black ground, the StatLab lavender
accent (#C095FF), and the StatLab golf greens. The flag on the pin is a
three-bar chart: a round, read as stats. Every shape is drawn here from
primitives; no logo file or font is used.

Usage: python tools/make_icon.py ios/RoundsCompanion/Assets.xcassets/AppIcon.appiconset/AppIcon.png
"""
import sys
from PIL import Image, ImageDraw

BLACK = (0, 0, 0)
WHITE = (245, 245, 247)      # #F5F5F7
LAVENDER = (192, 149, 255)   # #C095FF, the StatLab accent
GREEN_DEEP = (15, 42, 27)    # #0F2A1B
GREEN_MID = (31, 86, 54)     # #1F5636
GREEN_HI = (47, 122, 74)     # #2F7A4A

out = sys.argv[1]
N = 1024
S = N * 4  # supersample, then downscale for smooth edges


def px(v):
    return int(round(v * S))


img = Image.new("RGB", (S, S), BLACK)
d = ImageDraw.Draw(img)

# Putting green: two stacked ellipses in the lower third.
d.ellipse([px(.13), px(.66), px(.87), px(.90)], fill=GREEN_MID)
d.ellipse([px(.21), px(.69), px(.79), px(.87)], fill=GREEN_HI)
# Cup.
d.ellipse([px(.395), px(.765), px(.485), px(.805)], fill=GREEN_DEEP)
# Pin.
pin_l, pin_r = .425, .455
d.rounded_rectangle([px(pin_l), px(.15), px(pin_r), px(.79)], radius=px(.015), fill=WHITE)
# Flag: three bars, longest first, like a bar chart.
bar_h, gap, top = .062, .026, .17
for i, length in enumerate([.36, .27, .18]):
    y = top + i * (bar_h + gap)
    d.rounded_rectangle(
        [px(pin_r - .01), px(y), px(pin_r + length), px(y + bar_h)],
        radius=px(bar_h / 2),
        fill=LAVENDER,
    )

# App Store icons: 1024x1024, square corners (iOS applies the mask), no alpha.
img = img.resize((N, N), Image.LANCZOS).convert("RGB")
img.save(out, "PNG")
print(out, img.size, img.mode)
