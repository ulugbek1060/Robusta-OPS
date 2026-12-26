"""Generate App Store and Google Play preview images from the raw screenshots.

Run:  python3 generate_store_previews.py [target ...]
Output goes to ./store/appstore and ./store/playstore.
Theme colours mirror robusta-mobile/lib/theme/app_theme.dart; font is Onest.
"""
import glob
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT_DIR = os.environ.get("ONEST_DIR", os.path.join(HERE, "fonts"))
LOGO = os.path.join(HERE, "..", "robusta-mobile", "assets", "logo-icon-white.png")

# AppPalette.light
FOREST = (0x2C, 0x3E, 0x1B)
GREEN = (0x4D, 0x69, 0x2F)
GREEN_LIGHT = (0x6B, 0x8B, 0x44)
GREEN_SOFT = (0xC5, 0xD9, 0xA0)
SAGE = (0xEC, 0xF1, 0xE2)
CARD = (0xF5, 0xF7, 0xF0)
BEAN = (0xA8, 0x82, 0x5D)
WHITE = (255, 255, 255)

# Screenshot order + captions (Uzbek, matching the app's UI language).
SLIDES = [
    ("14_37_15", "Sevimli qahvangiz\nbir necha bosishda", "Yaqin filialni tanlang va navbatsiz olib keting", "dark"),
    ("14_37_27", "Har bir ichimlik\nhaqida batafsil", "Tarkibi, kofein va kaloriya miqdori", "light"),
    ("14_37_19", "Olib ketish vaqtini\no'zingiz tanlang", "Buyurtma bering — tayyor bo'lganda oling", "dark"),
    ("14_37_47", "Qahvaxonalarimizni\nkashf eting", "Ish vaqti, manzil va filial menyusi", "light"),
    ("14_37_21", "Sevimlilaringiz\ndoim qo'l ostida", "Bir bosishda saqlang va qayta buyurtma qiling", "dark"),
    ("14_37_23", "Har bir buyurtmadan\nball to'plang", "Buyurtmalar tarixi va bonuslar bir joyda", "light"),
]

TARGETS = {
    # App Store 6.9" (also accepted for 6.5")
    "appstore": (1290, 2796),
    # App Store 6.1"/6.3" (iPhone with Dynamic Island, medium display)
    "appstore-6.3": (1206, 2622),
    # Google Play phone (9:16)
    "playstore": (1080, 1920),
    # App Store 13" iPad (iPad Pro M4/M5, iPad Air 13"), portrait
    "appstore-ipad-13": (2064, 2752),
}


def font(weight, size):
    return ImageFont.truetype(os.path.join(FONT_DIR, f"Onest-{weight}.ttf"), size)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(size, top, bottom):
    w, h = size
    col = Image.new("RGB", (1, h))
    for y in range(h):
        col.putpixel((0, y), lerp(top, bottom, y / (h - 1)))
    return col.resize((w, h))


def clean_status_bar(shot):
    """Cover the screen-recording pill with a plain Dynamic Island."""
    shot = shot.copy()
    d = ImageDraw.Draw(shot)
    d.rounded_rectangle((346, 28, 872, 136), radius=54, fill=(0, 0, 0))
    return shot


def round_corners(img, r):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *img.size), radius=r, fill=255)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out


def phone(shot, width):
    """Screenshot inside a dark bezel, returned as RGBA at the given width."""
    sw, sh = shot.size
    bezel = int(sw * 0.035)
    fw, fh = sw + bezel * 2, sh + bezel * 2
    frame = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle((0, 0, fw - 1, fh - 1), radius=int(fw * 0.15), fill=(22, 26, 18, 255))
    d.rounded_rectangle((6, 6, fw - 7, fh - 7), radius=int(fw * 0.15) - 6, outline=(70, 78, 60, 255), width=4)
    frame.alpha_composite(round_corners(shot.convert("RGBA"), int(sw * 0.13)), (bezel, bezel))
    h = int(fh * width / fw)
    return frame.resize((width, h), Image.LANCZOS)


def shadow(size, rect, radius, blur, alpha):
    sh = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(rect, radius=radius, fill=(10, 20, 5, alpha))
    return sh.filter(ImageFilter.GaussianBlur(blur))


def leaf(d, cx, cy, length, angle, color, width):
    """A simple stem with leaves, echoing the app's background doodles."""
    a = math.radians(angle)
    dx, dy = math.cos(a), math.sin(a)
    x2, y2 = cx + dx * length, cy + dy * length
    d.line((cx, cy, x2, y2), fill=color, width=width)
    for i in range(1, 6):
        t = i / 6
        px, py = cx + dx * length * t, cy + dy * length * t
        for side in (-1, 1):
            la = a + side * math.radians(40)
            ll = length * 0.22 * (1 - t * 0.4)
            ex, ey = px + math.cos(la) * ll, py + math.sin(la) * ll
            nx, ny = -math.sin(la) * ll * 0.28, math.cos(la) * ll * 0.28
            pts = []
            for k in range(13):
                s = k / 12
                bx, by = px + (ex - px) * s, py + (ey - py) * s
                bulge = math.sin(math.pi * s)
                pts.append((bx + nx * bulge, by + ny * bulge))
            for k in range(12, -1, -1):
                s = k / 12
                bx, by = px + (ex - px) * s, py + (ey - py) * s
                bulge = math.sin(math.pi * s)
                pts.append((bx - nx * bulge, by - ny * bulge))
            d.polygon(pts, outline=color, width=width)


def bean(d, cx, cy, r, angle, color, width):
    a = math.radians(angle)
    pts = []
    for k in range(48):
        t = 2 * math.pi * k / 48
        x, y = math.cos(t) * r, math.sin(t) * r * 0.68
        pts.append((cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)))
    d.polygon(pts, outline=color, width=width)
    crease = []
    for k in range(13):
        s = k / 12 * 2 - 1
        x, y = s * r * 0.8, math.sin(s * math.pi) * r * 0.12
        crease.append((cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)))
    d.line(crease, fill=color, width=width)


def background(size, style, seed):
    w, h = size
    if style == "dark":
        bg = gradient(size, GREEN_LIGHT, FOREST).convert("RGBA")
        doodle = (255, 255, 255, 34)
        glow_col = (197, 217, 160, 70)
    else:
        bg = gradient(size, CARD, SAGE).convert("RGBA")
        doodle = GREEN + (40,)
        glow_col = (197, 217, 160, 120)
    glow = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((int(w * 0.45), int(-h * 0.08), int(w * 1.35), int(h * 0.32)), fill=glow_col)
    bg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(w * 0.12)))

    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    rnd = random.Random(seed)
    lw = max(2, w // 360)
    leaf(d, w * 0.04, h * 0.62, w * 0.26, -50 + rnd.uniform(-10, 10), doodle, lw)
    leaf(d, w * 0.98, h * 0.80, w * 0.24, 215 + rnd.uniform(-10, 10), doodle, lw)
    for _ in range(4):
        bean(d, rnd.uniform(0.05, 0.95) * w, rnd.uniform(0.3, 0.97) * h, w * 0.035, rnd.uniform(0, 180), doodle, lw)
    bg.alpha_composite(layer)
    return bg


def text_block(d, w, top, title, subtitle, style, scale):
    title_c = WHITE if style == "dark" else FOREST
    sub_c = (226, 236, 210) if style == "dark" else (0x5E, 0x66, 0x55)
    tf = font(800, int(118 * scale))
    sf = font(500, int(52 * scale))
    y = top
    for line in title.split("\n"):
        tw = d.textlength(line, font=tf)
        d.text(((w - tw) / 2, y), line, font=tf, fill=title_c)
        y += int(136 * scale)
    y += int(28 * scale)
    sw = d.textlength(subtitle, font=sf)
    d.text(((w - sw) / 2, y), subtitle, font=sf, fill=sub_c)
    return y + int(52 * scale)


def ui_scale(w, h):
    """Text/shadow scale: by width on phones, capped by height on wide canvases (iPad)."""
    return min(w / 1290, h / 2796 * 1.25)


def compose(shot, title, subtitle, style, size, seed):
    w, h = size
    scale = ui_scale(w, h)
    canvas = background(size, style, seed)
    d = ImageDraw.Draw(canvas)
    text_bottom = text_block(d, w, int(h * 0.075), title, subtitle, style, scale)

    gap = int(h * 0.035)
    avail_h = h - text_bottom - gap - int(h * 0.04)
    pw = int(w * 0.74)
    ph_img = phone(shot, pw)
    if ph_img.height > avail_h:
        ph_img = phone(shot, int(pw * avail_h / ph_img.height))
    px = (w - ph_img.width) // 2
    py = text_bottom + gap
    r = int(ph_img.width * 0.15)
    canvas.alpha_composite(
        shadow(size, (px + 10, py + 30, px + ph_img.width - 10, py + ph_img.height + 20), r, int(40 * scale), 110)
    )
    canvas.alpha_composite(ph_img, (px, py))
    return canvas.convert("RGB")


def place_phone(canvas, shot, height, cx, top, angle, scale):
    """Tilted phone with a soft drop shadow; (cx, top) is the unrotated centre-x / top."""
    p = phone(shot, 10)
    p = phone(shot, int(10 * height / p.height))
    p = p.rotate(angle, resample=Image.BICUBIC, expand=True)
    x, y = int(cx - p.width / 2), int(top - (p.height - height) / 2)
    blk = Image.new("RGBA", p.size, (10, 20, 5, 255))
    blk.putalpha(p.split()[3].point(lambda v: v * 0.5))
    sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sh.alpha_composite(blk, (max(0, x + int(14 * scale)), y + int(36 * scale)))
    canvas.alpha_composite(sh.filter(ImageFilter.GaussianBlur(int(38 * scale))))
    canvas.alpha_composite(p, (x, y))


def compose_pair(shots, slides, size):
    """Slides 1-2 as one panorama: the home phone straddles the seam between them."""
    w, h = size
    scale = ui_scale(w, h)
    pano = Image.new("RGBA", (w * 2, h))
    # one continuous dark backdrop across both frames
    bg = gradient((h, w * 2), GREEN_LIGHT, FOREST).rotate(90, expand=True).transpose(Image.FLIP_LEFT_RIGHT)
    pano.paste(bg.resize((w * 2, h)).convert("RGBA"))
    vert = gradient((w * 2, h), (0, 0, 0), (0, 0, 0)).convert("RGBA")
    vert.putalpha(gradient((w * 2, h), (0, 0, 0), (90, 90, 90)).convert("L"))
    pano.alpha_composite(vert)
    glow = Image.new("RGBA", pano.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((int(w * 0.55), int(h * 0.18), int(w * 1.45), int(h * 0.78)), fill=(197, 217, 160, 95))
    pano.alpha_composite(glow.filter(ImageFilter.GaussianBlur(w * 0.16)))
    layer = Image.new("RGBA", pano.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    doodle, lw = (255, 255, 255, 34), max(2, w // 360)
    leaf(d, w * 0.03, h * 0.72, w * 0.30, -55, doodle, lw)
    leaf(d, w * 1.98, h * 0.86, w * 0.26, 220, doodle, lw)
    leaf(d, w * 1.02, h * 0.10, w * 0.18, 140, doodle, lw)
    rnd = random.Random(7)
    for bx, by in [(0.12, 0.38), (0.30, 0.93), (0.95, 0.95), (1.88, 0.40), (1.12, 0.30)]:
        bean(d, bx * w, by * h, w * 0.035, rnd.uniform(0, 180), doodle, lw)
    pano.alpha_composite(layer)

    left, right = pano.crop((0, 0, w, h)), pano.crop((w, 0, w * 2, h))
    bottoms = []
    for frame, (_, title, sub, style) in ((left, slides[0]), (right, slides[1])):
        bottoms.append(text_block(ImageDraw.Draw(frame), w, int(h * 0.075), title, sub, "dark", scale))
    pano.paste(left, (0, 0))
    pano.paste(right, (w, 0))

    top = max(bottoms) + int(h * 0.045)
    ph = int((h - top) * 0.93)
    # detail phone (back, right frame), then home phone across the seam (front)
    place_phone(pano, shots[1], int(ph * 0.84), w * 1.63, top + int(ph * 0.09), -7, scale)
    place_phone(pano, shots[0], ph, w * 0.93, top, -8, scale)
    pano = pano.convert("RGB")
    return pano.crop((0, 0, w, h)), pano.crop((w, 0, w * 2, h))


def feature_graphic(shots, out):
    """Google Play feature graphic, 1024x500."""
    w, h = 1024, 500
    canvas = gradient((w, h), GREEN_LIGHT, FOREST).convert("RGBA")
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((520, -200, 1200, 420), fill=(197, 217, 160, 80))
    canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(110)))
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    leaf(ld, 20, 470, 220, -40, (255, 255, 255, 30), 3)
    bean(ld, 470, 440, 26, 30, (255, 255, 255, 30), 3)
    canvas.alpha_composite(layer)

    d = ImageDraw.Draw(canvas)
    x = 64
    if os.path.exists(LOGO):
        logo = Image.open(LOGO).convert("RGBA")
        logo.thumbnail((84, 84), Image.LANCZOS)
        canvas.alpha_composite(logo, (x, 92))
        d.text((x + logo.width + 18, 106), "ROBUSTA", font=font(800, 44), fill=WHITE)
    d.text((x, 210), "Sevimli qahvangiz", font=font(800, 54), fill=WHITE)
    d.text((x, 272), "bir necha bosishda", font=font(800, 54), fill=WHITE)
    d.text((x, 352), "Buyurtma bering va navbatsiz olib keting", font=font(500, 24), fill=(226, 236, 210))

    for i, (shot, xo, yo, ang) in enumerate([(shots[1], 640, 120, 8), (shots[0], 790, 60, -6)]):
        p = phone(shot, 210).rotate(ang, resample=Image.BICUBIC, expand=True)
        sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        sh.alpha_composite(Image.new("RGBA", p.size, (10, 20, 5, 0)), (0, 0))
        a = p.split()[3].point(lambda v: v * 0.45)
        blk = Image.new("RGBA", p.size, (10, 20, 5, 255))
        blk.putalpha(a)
        sh.alpha_composite(blk, (xo + 8, yo + 18))
        canvas.alpha_composite(sh.filter(ImageFilter.GaussianBlur(14)))
        canvas.alpha_composite(p, (xo, yo))
    canvas.convert("RGB").save(out, quality=95)


def main():
    files = {os.path.basename(f): f for f in glob.glob(os.path.join(HERE, "Screenshot_*.jpg"))}
    shots = []
    for key, *_ in SLIDES:
        match = next(v for k, v in files.items() if key in k)
        shots.append(clean_status_bar(Image.open(match).convert("RGB")))

    only = sys.argv[1:]  # optional: names of targets to build, e.g. appstore-ipad-13
    for store, size in TARGETS.items():
        if only and store not in only:
            continue
        out_dir = os.path.join(HERE, "store", store)
        os.makedirs(out_dir, exist_ok=True)
        for i, (shot, (_, title, sub, style)) in enumerate(zip(shots, SLIDES), 1):
            img = compose(shot, title, sub, style, size, seed=i)
            img.save(os.path.join(out_dir, f"{i:02d}.png"))
        print(store, size, "->", out_dir)

        # Alternative opening pair: one phone spans the seam of 01 and 02.
        pano_dir = os.path.join(out_dir, "panorama")
        os.makedirs(pano_dir, exist_ok=True)
        first, second = compose_pair(shots, SLIDES, size)
        first.save(os.path.join(pano_dir, "01.png"))
        second.save(os.path.join(pano_dir, "02.png"))
        print(store, "panorama ->", pano_dir)

    if only and "playstore" not in only:
        return
    feature_graphic(shots, os.path.join(HERE, "store", "playstore", "feature-graphic.png"))
    print("feature graphic -> store/playstore/feature-graphic.png")


if __name__ == "__main__":
    main()
