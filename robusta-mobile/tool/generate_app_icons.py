#!/usr/bin/env python3
"""Generates every launcher icon the app ships, from the logo mark.

    python3 tool/generate_app_icons.py

Source: assets/logo-icon-white.png (the white cup-and-bean mark, 4096 px,
transparent). Needs Pillow (`pip3 install pillow`).

Design: an olive gradient (the brand green, lighter top-left to deeper
bottom-right) with a soft highlight, and the white mark with a gentle shadow.
The mark is sized to each platform's guidelines:

* iOS (all AppIcon slots, 20 pt to 1024 px): a full square with no
  transparency (iOS rounds the corners itself); the mark spans 62% of it.
* Android adaptive icon (Android 8+): a 108 dp background and foreground.
  Launchers show only the central 72 dp (cropped to their own shape) and
  guarantee the 66 dp circle; the mark spans 46 dp, the same share of the
  visible icon as on iOS, clear of every mask.
  The same white mark is the monochrome layer for Android 13 themed icons.
* Android legacy icon (Android 7 and older): a 48 dp circle, mark at 60%.
* Store artwork: Google Play (512 px) and App Store (1024 px) in
  assets/store/.
"""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
MARK = ROOT / "assets" / "logo-icon-white.png"

# Brand olive (AppColors.green) and the two ends of its gradient.
LIGHT = (0x6B, 0x8B, 0x44)
MID = (0x4D, 0x69, 0x2F)
DEEP = (0x3A, 0x52, 0x22)

# Work at a large size, then shrink once per output for crisp small icons.
WORK = 2048


def _gradient(size: int) -> Image.Image:
    """Diagonal olive gradient with a soft light in the top-left corner."""
    # A 2x2 image resized with bicubic gives a smooth diagonal blend.
    small = Image.new("RGB", (2, 2))
    small.putpixel((0, 0), LIGHT)
    small.putpixel((1, 0), MID)
    small.putpixel((0, 1), MID)
    small.putpixel((1, 1), DEEP)
    base = small.resize((size, size), Image.BICUBIC)

    glow = Image.new("L", (size, size), 0)
    ImageDraw.Draw(glow).ellipse(
        (-size * 0.35, -size * 0.45, size * 0.75, size * 0.55), fill=38
    )
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.12))
    white = Image.new("RGB", (size, size), (255, 255, 255))
    return Image.composite(white, base, glow)


def _mark(span: int) -> Image.Image:
    """The mark cropped to its ink, scaled so its larger side is `span`."""
    mark = Image.open(MARK).convert("RGBA")
    mark = mark.crop(mark.getbbox())
    scale = span / max(mark.size)
    return mark.resize(
        (round(mark.width * scale), round(mark.height * scale)), Image.LANCZOS
    )


def _place(canvas: Image.Image, mark: Image.Image, shadow: bool) -> Image.Image:
    """Centres the mark on the canvas, with a soft drop shadow under it."""
    size = canvas.width
    # Optical centring: the handle sticks out on the left, so centring the
    # whole mark leaves the round cup right of centre. Nudge it back.
    x = (size - mark.width) // 2 - round(mark.width * 0.035)
    y = (size - mark.height) // 2
    out = canvas.convert("RGBA")
    if shadow:
        alpha = mark.getchannel("A").point(lambda a: a * 0.28)
        shade = Image.new("RGBA", mark.size, (20, 32, 10, 0))
        shade.putalpha(alpha)
        layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        layer.alpha_composite(shade, (x, y + round(size * 0.012)))
        out.alpha_composite(layer.filter(ImageFilter.GaussianBlur(size * 0.014)))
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


def android() -> None:
    print("Android")
    res = ROOT / "android/app/src/main/res"

    # Adaptive layers on a 108 dp canvas; the mark spans 46 dp.
    background = _gradient(WORK)
    foreground = _place(
        Image.new("RGBA", (WORK, WORK), (0, 0, 0, 0)),
        _mark(round(WORK * 46 / 108)),
        shadow=False,
    )
    for name, k in DENSITIES.items():
        px = round(108 * k)
        save(background, res / f"drawable-{name}/ic_launcher_background.png", px, opaque=True)
        save(foreground, res / f"drawable-{name}/ic_launcher_foreground.png", px)

    # Legacy round icon, 48 dp.
    legacy = round_icon(0.60)
    for name, k in DENSITIES.items():
        save(legacy, res / f"mipmap-{name}/ic_launcher.png", round(48 * k))


def store() -> None:
    print("Store artwork")
    icon = square_icon(0.62)
    save(icon, ROOT / "assets/store/play-store-icon.png", 512, opaque=True)
    save(icon, ROOT / "assets/store/app-store-icon.png", 1024, opaque=True)


if __name__ == "__main__":
    ios()
    android()
    store()
