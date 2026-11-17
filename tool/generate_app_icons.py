#!/usr/bin/env python3
"""Generates every launcher icon the admin app ships, from the logo mark.

    python3 tool/generate_app_icons.py            # write all icons
    python3 tool/generate_app_icons.py --preview  # only build/icon-preview.png

Source: assets/logo-icon-white.png (the cup-and-bean mark, 4096 px,
transparent; the same file the customer app uses). Needs Pillow.

Design: the customer app's icon inverted, so the two are told apart at a
glance on a staff phone that has both: the brand-green mark on a light cream
gradient instead of the white mark on green. Mark sizes follow the same
platform guidelines as robusta-mobile/tool/generate_app_icons.py:

* iOS (all AppIcon slots): a full opaque square, mark at 62%.
* Android adaptive icon (Android 8+): 108 dp layers, mark spanning 46 dp.
  The green mark on a transparent layer is also the Android 13 monochrome
  layer (the launcher only uses its alpha).
* Android legacy icon (Android 7 and older): a 48 dp circle, mark at 60%.
* Store artwork in assets/store/, and the green mark on a transparent
  background in assets/logo-icon-green.png (not bundled; copy it into
  assets/images/ when a screen needs it).
"""

import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
MARK = ROOT / "assets" / "logo-icon-white.png"

# Brand olive, as the mark's colour.
GREEN = (0x4D, 0x69, 0x2F)
# Cream gradient: lighter top-left to a warm, slightly green-tinted bottom-right.
LIGHT = (0xFD, 0xFC, 0xF6)
MID = (0xF3, 0xF2, 0xE4)
DEEP = (0xE2, 0xE5, 0xCC)

# Work at a large size, then shrink once per output for crisp small icons.
WORK = 2048


def _gradient(size: int) -> Image.Image:
    """Diagonal cream gradient with a soft light in the top-left corner."""
    small = Image.new("RGB", (2, 2))
    small.putpixel((0, 0), LIGHT)
    small.putpixel((1, 0), MID)
    small.putpixel((0, 1), MID)
    small.putpixel((1, 1), DEEP)
    base = small.resize((size, size), Image.BICUBIC)

    glow = Image.new("L", (size, size), 0)
    ImageDraw.Draw(glow).ellipse(
        (-size * 0.35, -size * 0.45, size * 0.75, size * 0.55), fill=70
    )
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.12))
    white = Image.new("RGB", (size, size), (255, 255, 255))
    return Image.composite(white, base, glow)


def _mark(span: int) -> Image.Image:
    """The mark in brand green, cropped to its ink, larger side = `span`."""
    alpha = Image.open(MARK).convert("RGBA").getchannel("A")
    alpha = alpha.crop(alpha.getbbox())
    scale = span / max(alpha.size)
    alpha = alpha.resize(
        (round(alpha.width * scale), round(alpha.height * scale)), Image.LANCZOS
    )
    mark = Image.new("RGBA", alpha.size, GREEN + (0,))
    mark.putalpha(alpha)
    return mark


def _place(canvas: Image.Image, mark: Image.Image, shadow: bool) -> Image.Image:
    """Centres the mark on the canvas, with a faint drop shadow under it."""
    size = canvas.width
    # Optical centring: the handle sticks out on the left. Nudge it back.
    x = (size - mark.width) // 2 - round(mark.width * 0.035)
    y = (size - mark.height) // 2
    out = canvas.convert("RGBA")
    if shadow:
        alpha = mark.getchannel("A").point(lambda a: a * 0.16)
        shade = Image.new("RGBA", mark.size, (40, 52, 20, 0))
        shade.putalpha(alpha)
        layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        layer.alpha_composite(shade, (x, y + round(size * 0.010)))
        out.alpha_composite(layer.filter(ImageFilter.GaussianBlur(size * 0.012)))
    out.alpha_composite(mark, (x, y))
    return out


def square_icon(mark_share: float) -> Image.Image:
    """Full-bleed square: gradient plus mark (iOS, store)."""
    return _place(_gradient(WORK), _mark(round(WORK * mark_share)), shadow=True)


def round_icon(mark_share: float) -> Image.Image:
    """The square design clipped to a smooth circle (Android legacy)."""
    icon = square_icon(mark_share)
    big = WORK * 4
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, big - 1, big - 1), fill=255)
    mask = mask.resize((WORK, WORK), Image.LANCZOS)
    out = Image.new("RGBA", (WORK, WORK), (0, 0, 0, 0))
    out.paste(icon, (0, 0), ImageChops.multiply(mask, icon.getchannel("A")))
    return out


def transparent_mark(mark_share: float) -> Image.Image:
    """The green mark alone on a transparent square."""
    return _place(Image.new("RGBA", (WORK, WORK), (0, 0, 0, 0)), _mark(round(WORK * mark_share)), shadow=False)


def save(img: Image.Image, path: Path, px: int, opaque: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    out = img.resize((px, px), Image.LANCZOS)
    if opaque:
        out = out.convert("RGB")
    out.save(path, optimize=True)
    print(f"  {path.relative_to(ROOT)}  {px}px")


def ios() -> None:
    print("iOS")
    folder = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    icon = square_icon(0.62)
    sizes = {
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, px in sizes.items():
        # The App Store rejects icons with an alpha channel.
        save(icon, folder / name, px, opaque=True)


# Android densities: dp → px multiplier.
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- Cream gradient and green mark; generated by tool/generate_app_icons.py. -->
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <!-- Android 13+ themed icons: the launcher tints the mark itself. -->
    <monochrome android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
"""


def android() -> None:
    print("Android")
    res = ROOT / "android/app/src/main/res"

    # Adaptive layers on a 108 dp canvas; the mark spans 46 dp.
    background = _gradient(WORK)
    foreground = transparent_mark(46 / 108)
    for name, k in DENSITIES.items():
        px = round(108 * k)
        save(background, res / f"drawable-{name}/ic_launcher_background.png", px, opaque=True)
        save(foreground, res / f"drawable-{name}/ic_launcher_foreground.png", px)

    adaptive = res / "mipmap-anydpi-v26/ic_launcher.xml"
    adaptive.parent.mkdir(parents=True, exist_ok=True)
    adaptive.write_text(ADAPTIVE_XML)
    print(f"  {adaptive.relative_to(ROOT)}")

    # Legacy round icon, 48 dp.
    legacy = round_icon(0.60)
    for name, k in DENSITIES.items():
        save(legacy, res / f"mipmap-{name}/ic_launcher.png", round(48 * k))


def assets() -> None:
    print("Store artwork and transparent mark")
    icon = square_icon(0.62)
    save(icon, ROOT / "assets/store/play-store-icon.png", 512, opaque=True)
    save(icon, ROOT / "assets/store/app-store-icon.png", 1024, opaque=True)
    save(transparent_mark(0.92), ROOT / "assets/logo-icon-green.png", 1024)


def preview() -> None:
    """The iOS square, the Android circle and the transparent mark side by side."""
    tile = 360
    sheet = Image.new("RGB", (tile * 3 + 80, tile + 40), (0x2B, 0x2B, 0x2B))
    sq = square_icon(0.62).resize((tile, tile), Image.LANCZOS)
    mask = Image.new("L", (tile * 4, tile * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, tile * 4 - 1, tile * 4 - 1), radius=tile * 4 * 0.225, fill=255)
    sheet.paste(sq, (20, 20), mask.resize((tile, tile), Image.LANCZOS))
    rnd = round_icon(0.60).resize((tile, tile), Image.LANCZOS)
    sheet.paste(rnd, (tile + 40, 20), rnd)
    checker = Image.new("RGB", (tile, tile), (255, 255, 255))
    d = ImageDraw.Draw(checker)
    for i in range(0, tile, 24):
        for j in range(0, tile, 24):
            if (i // 24 + j // 24) % 2:
                d.rectangle((i, j, i + 23, j + 23), fill=(0xDD, 0xDD, 0xDD))
    tm = transparent_mark(0.92).resize((tile, tile), Image.LANCZOS)
    checker.paste(tm, (0, 0), tm)
    sheet.paste(checker, (tile * 2 + 60, 20))
    out = ROOT / "build/icon-preview.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(f"  {out.relative_to(ROOT)}")


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview()
    else:
        ios()
        android()
        assets()
        preview()
