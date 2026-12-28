"""App Store previews (iPhone): one scene that runs across six screenshots.

Run:  python3 generate_appstore_panorama.py
Raw shots: ./ios/*.jpg, 1320x2868, from an iPhone 17 Pro Max simulator.
Output:    ./store/<target>/panorama/01..06.png  upload in this order
           ./store/appstore/panorama-overview.png  how they look side by side
           ./store/<target>/01..06.png  the same screens as separate images

Laid out like Hotpot's panorama templates: a tilted phone centred on a seam, then
upright phones, with captions clear of the seams. The App Store leaves a gap
between screenshots, so a strip of the scene (SEAM) is hidden behind each one and
the phones line up across it.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import generate_store_previews as base
from generate_store_previews import CARD, FOREST, GREEN, GREEN_LIGHT, GREEN_SOFT, WHITE, bean, font, leaf

HERE = os.path.dirname(os.path.abspath(__file__))
TARGETS = {
    "appstore": (1290, 2796),  # 6.9"
    "appstore-6.3": (1206, 2622),  # 6.3"
}
# The scene is drawn on this grid and resized for each target.
W, H = 1290, 2796
SEAM = 56
PANELS = 6
STEP = W + SEAM
SCENE_W = W * PANELS + SEAM * (PANELS - 1)

SUB_LIGHT = (226, 236, 210)
SUB_DARK = (0x4E, 0x58, 0x42)

# (panel, top, title, subtitle, dark text?)
CAPTIONS = [
    (0, 190, "Sevimli qahvangiz\nbir necha bosishda", "Oldindan buyurtma bering", False),
    (1, 190, "Navbatda\nkutmang", "Tayyor bo'lganda olib keting", False),
    (2, 190, "Har bir ichimlik\nhaqida batafsil", "Tarkibi, kofein va kaloriya", False),
    (3, 2330, "Olib ketish vaqtini\no'zingiz tanlang", "To'lov filialda, olib ketishda", True),
    (4, 190, "Eng yaqin\nqahvaxonani toping", "Barcha filiallar xaritada", False),
    (5, 190, "Yo'nalish va\nish vaqti", "Hammasi bir joyda", False),
]

# (shot, centre x in the scene, top, phone width, tilt)
SEAM_1 = STEP - SEAM / 2  # middle of the gap between panels 1 and 2
SEAM_5 = STEP * 5 - SEAM / 2
PHONES = [
    ("1-home", SEAM_1, 790, 1130, -16),
    ("2-item", STEP * 2 + W / 2, 730, 930, 0),
    ("3-cart", STEP * 3 + W / 2, 150, 930, 0),
    ("4-map", SEAM_5, 790, 1130, 16),
]

# Separate images: (shot, title, subtitle, style)
SINGLES = [
    ("1-home", "Sevimli qahvangiz\nbir necha bosishda", "Oldindan buyurtma bering, navbatsiz oling", "dark"),
    ("2-item", "Har bir ichimlik\nhaqida batafsil", "Tarkibi, kofein va kaloriya miqdori", "light"),
    ("3-cart", "Olib ketish vaqtini\no'zingiz tanlang", "To'lov filialda, olib ketishda", "dark"),
    ("4-map", "Eng yaqin\nqahvaxonani toping", "Barcha filiallar xaritada", "light"),
    ("6-fav", "Sevimlilaringiz\ndoim qo'l ostida", "Bir bosishda saqlang", "dark"),
    ("7-profile", "Har bir buyurtmadan\nball to'plang", "Ro'yxatdan o'ting va ball yig'ing", "light"),
]


def load(name):
    """The shot with its Dynamic Island, which simulator screenshots leave out."""
    shot = Image.open(os.path.join(HERE, "ios", f"{name}.jpg")).convert("RGB")
    ImageDraw.Draw(shot).rounded_rectangle((472, 42, 848, 153), radius=56, fill=(0, 0, 0))
    return shot


def phone(shot, width):
    """iPhone frame round the shot: metal edge, black bezel, side buttons."""
    sw, sh = shot.size
    edge, bezel, btn = 16, 38, 9
    m = edge + bezel
    fw, fh = sw + 2 * (m + btn), sh + 2 * m
    r = 190  # screen corner
    f = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    d = ImageDraw.Draw(f)
    metal = (98, 104, 92, 255)
    for x0, x1, y0, y1 in (
        (0, 24, 560, 660), (0, 24, 780, 980), (0, 24, 1030, 1230), (fw - 25, fw - 1, 860, 1180),
    ):
        d.rounded_rectangle((x0, y0, x1, y1), radius=8, fill=metal)
    d.rounded_rectangle((btn, 0, fw - btn - 1, fh - 1), radius=r + m, fill=metal)
    d.rounded_rectangle((btn + 5, 5, fw - btn - 6, fh - 6), radius=r + m - 5, fill=(52, 56, 48, 255))
    d.rounded_rectangle((btn + edge, edge, fw - btn - edge - 1, fh - edge - 1), radius=r + bezel, fill=(8, 9, 7, 255))
    f.alpha_composite(base.round_corners(shot.convert("RGBA"), r), (btn + m, m))
    return f.resize((width, round(fh * width / fw)), Image.LANCZOS)


def place(scene, img, cx, top, tilt):
    """Puts the phone with (cx, top) as its upright centre-x and top, with a shadow."""
    cy = top + img.height / 2
    if tilt:
        img = img.rotate(tilt, resample=Image.BICUBIC, expand=True)
    x, y = round(cx - img.width / 2), round(cy - img.height / 2)
    pad = 160
    alpha = Image.new("L", (img.width + pad * 2, img.height + pad * 2), 0)
    alpha.paste(img.split()[3].point(lambda v: int(v * 0.5)), (pad, pad))
    alpha = alpha.filter(ImageFilter.GaussianBlur(46))
    paste(scene, Image.new("RGB", alpha.size, (10, 20, 5)), x - pad + 10, y - pad + 44, alpha)
    paste(scene, img.convert("RGB"), x, y, img.split()[3])


def paste(scene, img, x, y, mask):
    """Image.paste that also takes a negative position."""
    scene.paste(img, (x, y), mask)


def wave(x, level, height, length, phase):
    return level + height * math.sin(2 * math.pi * x / length + phase)


def backdrop():
    """Green from edge to edge, with two waves that rise under the cart panel."""
    row = Image.new("RGB", (SCENE_W, 1))
    stops = [(0, FOREST), (0.22, GREEN), (0.5, GREEN_LIGHT), (0.78, GREEN), (1, FOREST)]
    for x in range(SCENE_W):
        t = x / (SCENE_W - 1)
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if t <= b:
                row.putpixel((x, 0), base.lerp(ca, cb, (t - a) / (b - a)))
                break
    scene = row.resize((SCENE_W, H)).convert("RGBA")

    glow = Image.new("RGBA", (SCENE_W // 8, H // 8), GREEN_SOFT + (0,))
    g = ImageDraw.Draw(glow)
    for cx in (SEAM_1, STEP * 3 + W / 2, SEAM_5):
        g.ellipse(((cx - 900) / 8, 700 / 8, (cx + 900) / 8, 2300 / 8), fill=GREEN_SOFT + (84,))
    scene.alpha_composite(glow.filter(ImageFilter.GaussianBlur(45)).resize(scene.size, Image.BICUBIC))

    centre = STEP * 3 + W / 2
    for lift, color in ((150, GREEN_SOFT + (105,)), (0, CARD + (255,))):
        # drawn at double size, then reduced, for a smooth edge
        layer = Image.new("RGBA", (SCENE_W, H), color[:3] + (0,))
        mask = Image.new("L", (SCENE_W * 2, 1400 * 2), 0)
        pts = []
        for x in range(0, SCENE_W + 20, 20):
            hill = 470 * math.exp(-(((x - centre) / 1250) ** 2))
            y = wave(x, 2560, 70, STEP * 2.6, 0.6 if lift else 0) - hill - lift
            pts.append((x * 2, (y - 1396) * 2))
        ImageDraw.Draw(mask).polygon(pts + [(SCENE_W * 2, 2800), (0, 2800)], fill=color[3])
        full = Image.new("L", (SCENE_W, H), 0)
        full.paste(mask.resize((SCENE_W, 1400), Image.LANCZOS), (0, 1396))
        layer.putalpha(full)
        scene.alpha_composite(layer)

    art = Image.new("RGBA", scene.size, (255, 255, 255, 0))
    d = ImageDraw.Draw(art)
    ink = (255, 255, 255, 46)
    leaf(d, 60, 1900, 380, -62, ink, 4)
    leaf(d, STEP * 2 - 40, 1500, 330, -110, ink, 4)
    leaf(d, STEP * 4 + 20, 1250, 360, -70, ink, 4)
    leaf(d, SCENE_W - 60, 1950, 380, 242, ink, 4)
    for x, y, a in (
        (170, 1080, 25), (STEP + 1130, 820, 60), (STEP * 2 + 70, 1050, 110), (STEP * 3 - 40, 1700, 20),
        (STEP * 3 + 70, 900, 70), (STEP * 4 - 60, 520, 140), (STEP * 4 + 150, 860, 35), (SCENE_W - 170, 1050, 100),
    ):
        bean(d, x, y, 50, a, ink, 4)
    scene.alpha_composite(art)
    return scene.convert("RGB")


def caption(scene, panel, top, title, sub, dark):
    d = ImageDraw.Draw(scene)
    cx = panel * STEP + W / 2
    tf, sf = font(800, 116), font(500, 54)
    for line in title.split("\n"):
        width = d.textlength(line, font=tf)
        assert width <= W - 160, f"caption too close to a seam: {line}"
        d.text((cx - width / 2, top), line, font=tf, fill=FOREST if dark else WHITE)
        top += 134
    d.text((cx - d.textlength(sub, font=sf) / 2, top + 26), sub, font=sf, fill=SUB_DARK if dark else SUB_LIGHT)


def panorama():
    scene = backdrop()
    for name, cx, top, width, tilt in PHONES:
        place(scene, phone(load(name), width), cx, top, tilt)
    for c in CAPTIONS:
        caption(scene, *c)
    return [scene.crop((i * STEP, 0, i * STEP + W, H)) for i in range(PANELS)]


def main():
    panels = panorama()
    base.phone = phone  # the separate images use the same frame
    for target, size in TARGETS.items():
        out = os.path.join(HERE, "store", target)
        os.makedirs(os.path.join(out, "panorama"), exist_ok=True)
        resized = [p if p.size == size else p.resize(size, Image.LANCZOS) for p in panels]
        for i, p in enumerate(resized, 1):
            p.save(os.path.join(out, "panorama", f"{i:02d}.png"), optimize=True)
        for i, (name, title, sub, style) in enumerate(SINGLES, 1):
            base.compose(load(name), title, sub, style, size, seed=i).save(os.path.join(out, f"{i:02d}.png"), optimize=True)
        print(target, size, "->", out)

    k = 3
    view = Image.new("RGB", (SCENE_W // k, H // k), WHITE)
    for i, p in enumerate(panels):
        view.paste(p.resize((W // k, H // k), Image.LANCZOS), (i * STEP // k, 0))
    view.save(os.path.join(HERE, "store", "appstore", "panorama-overview.png"), optimize=True)


if __name__ == "__main__":
    main()
