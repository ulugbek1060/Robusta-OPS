"""Renders the onboarding background loop for robusta-mobile.

A soft, brand-coloured scene: drifting light (bokeh), coffee beans rising and
turning, and wisps of steam. Every motion is periodic in the loop length, so
the last frame flows into the first with no visible seam.

Regenerate (from robusta-mobile/):

    python3 -m venv .venv-video && .venv-video/bin/pip install imageio-ffmpeg pillow numpy
    .venv-video/bin/python tool/onboarding_video.py assets/video/onboarding.mp4 [--preview DIR]

`--preview DIR` also saves every 60th frame as a PNG. The app plays the file
from lib/features/onboarding/onboarding_video.dart. To use real footage
instead, replace assets/video/onboarding.mp4 with any short H.264 mp4 that
loops cleanly (no sound needed: the app mutes it).
"""
import math
import random
import sys

import imageio_ffmpeg
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 720, 1280
FPS = 24
SECONDS = 16
N = FPS * SECONDS
TAU = math.tau

# Brand palette (lib/theme/app_theme.dart, light).
SAGE = (236, 241, 226)
CREMA = (244, 239, 230)
GREEN = (77, 105, 47)
GREEN_SOFT = (197, 217, 160)
BEAN = (168, 130, 93)
BEAN_DARK = (92, 62, 38)

rng = random.Random(7)


def lerp(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


# ---- background: vertical gradient, sage at the top to warm crema -----------

def gradient():
    col = np.linspace(0, 1, H)[:, None]
    top = np.array(SAGE, dtype=np.float32)
    bottom = np.array(CREMA, dtype=np.float32)
    img = top * (1 - col)[..., None] + bottom * col[..., None]
    return Image.fromarray(np.repeat(img.astype(np.uint8), W, axis=1)).convert('RGBA')


BACKGROUND = gradient()


# ---- sprites ------------------------------------------------------------------

def soft_disc(radius, color, alpha, blur):
    pad = int(blur * 3)
    size = radius * 2 + pad * 2
    img = Image.new('RGBA', (size, size), color + (0,))
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).ellipse((pad, pad, pad + radius * 2, pad + radius * 2), fill=int(255 * alpha))
    mask = mask.filter(ImageFilter.GaussianBlur(blur))
    img.putalpha(mask)
    return img


def bean_sprite(length=200):
    """A roasted bean seen from above: an oval with its S-shaped crease, drawn 4x and shrunk for smooth edges."""
    s = 4
    w, h = length * s, int(length * 0.7) * s
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 0, w - 1, h - 1), fill=BEAN_DARK + (255,))
    # A lighter top-left half for a little volume.
    hi = Image.new('L', (w, h), 0)
    ImageDraw.Draw(hi).ellipse((int(w * 0.06), int(h * 0.05), int(w * 0.8), int(h * 0.72)), fill=120)
    hi = hi.filter(ImageFilter.GaussianBlur(14 * s))
    shade = Image.new('RGBA', (w, h), BEAN + (0,))
    shade.putalpha(hi)
    img = Image.alpha_composite(img, shade)
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, w - 1, h - 1), fill=255)
    # The crease: an S-curve along the long axis.
    d = ImageDraw.Draw(img)
    pts = []
    for i in range(41):
        t = i / 40
        x = w * (0.12 + 0.76 * t)
        y = h * 0.5 + math.sin(t * TAU) * h * 0.09
        pts.append((x, y))
    d.line(pts, fill=(58, 38, 22, 255), width=int(7 * s), joint='curve')
    alpha = Image.composite(img.getchannel('A'), Image.new('L', (w, h), 0), mask)
    img.putalpha(alpha)
    return img.resize((length, int(length * 0.7)), Image.LANCZOS)


BEAN_IMG = bean_sprite()

# ---- the cast -------------------------------------------------------------------

# Drifting light: each on a closed Lissajous path (whole cycles per loop).
bokeh = []
for _ in range(10):
    r = rng.randint(70, 190)
    color = rng.choice([GREEN_SOFT, GREEN_SOFT, (255, 255, 255), BEAN])
    alpha = rng.uniform(0.18, 0.4) if color != BEAN else rng.uniform(0.08, 0.14)
    bokeh.append(dict(
        sprite=soft_disc(r, color, alpha, blur=r * 0.35),
        cx=rng.uniform(0, W), cy=rng.uniform(0, H),
        ax=rng.uniform(30, 90), ay=rng.uniform(40, 120),
        fx=rng.choice([1, 1, 2]), fy=rng.choice([1, 2]),
        px=rng.uniform(0, TAU), py=rng.uniform(0, TAU),
    ))

# Beans: three depths. Far ones are small, faint and soft; near ones crisp.
MARGIN = 160
beans = []
# Each depth wraps over its own track length: one lap per loop, so a longer
# track means a faster bean. Far beans drift, near ones pass by quicker.
TRACKS = {0: H + 2 * MARGIN, 1: H + 2 * MARGIN + 400, 2: H + 2 * MARGIN + 900}
for depth, count, scale, opacity, blur in [(0, 7, (0.22, 0.32), 0.32, 2.2), (1, 6, (0.36, 0.5), 0.55, 0.8), (2, 4, (0.6, 0.78), 0.8, 0.0)]:
    span = TRACKS[depth]
    for k in range(count):
        beans.append(dict(
            depth=depth,
            scale=rng.uniform(*scale),
            opacity=opacity,
            blur=blur,
            x0=rng.uniform(40, W - 40),
            y0=(k + rng.uniform(0, 0.8)) / count * span,
            span=span,
            sway=rng.uniform(12, 40),
            sway_f=rng.choice([1, 2]),
            sway_p=rng.uniform(0, TAU),
            a0=rng.uniform(0, 360),
            spin=rng.choice([-1, 1]),
        ))
beans.sort(key=lambda b: b['depth'])

# Steam: wisps rising from below the frame, each puff a soft disc on a wavy path.
steam = []
for k in range(3):
    steam.append(dict(x=W * (0.32 + 0.18 * k), phase=k / 3, wave=rng.uniform(28, 46), f=rng.choice([1, 2])))
PUFF = soft_disc(46, (255, 255, 255), 0.5, blur=22)


def paste(canvas, sprite, cx, cy, opacity=1.0):
    if opacity < 1:
        a = sprite.getchannel('A').point(lambda v: int(v * opacity))
        sprite = sprite.copy()
        sprite.putalpha(a)
    x, y = int(cx - sprite.width / 2), int(cy - sprite.height / 2)
    if x > W or y > H or x + sprite.width < 0 or y + sprite.height < 0:
        return
    canvas.alpha_composite(sprite, (max(x, 0), max(y, 0)), (max(-x, 0), max(-y, 0)))


def frame(i):
    t = i / N  # 0..1 over the loop
    img = BACKGROUND.copy()

    for b in bokeh:
        cx = b['cx'] + b['ax'] * math.sin(TAU * b['fx'] * t + b['px'])
        cy = b['cy'] + b['ay'] * math.sin(TAU * b['fy'] * t + b['py'])
        paste(img, b['sprite'], cx, cy)

    span = H + 2 * MARGIN
    for s in steam:
        for p in range(14):
            u = (t * s['f'] + s['phase'] + p / 14) % 1.0  # 0 at the bottom, 1 at the top
            y = H + MARGIN - u * span * 0.75
            x = s['x'] + math.sin(TAU * (u * 1.5 + t * s['f'])) * s['wave'] * (0.4 + u)
            fade = math.sin(math.pi * u) ** 1.5 * 0.55
            paste(img, PUFF, x, y, fade)

    for b in beans:
        y = (b['y0'] - t * b['span']) % b['span'] - MARGIN
        x = b['x0'] + b['sway'] * math.sin(TAU * b['sway_f'] * t + b['sway_p'])
        angle = b['a0'] + 360 * b['spin'] * t
        size = (int(BEAN_IMG.width * b['scale']), int(BEAN_IMG.height * b['scale']))
        sprite = BEAN_IMG.resize(size, Image.LANCZOS).rotate(angle, resample=Image.BICUBIC, expand=True)
        if b['blur']:
            sprite = sprite.filter(ImageFilter.GaussianBlur(b['blur']))
        paste(img, sprite, x, y, b['opacity'])

    return img.convert('RGB')


def main():
    out = sys.argv[1]
    preview = sys.argv[3] if len(sys.argv) > 3 and sys.argv[2] == '--preview' else None
    writer = imageio_ffmpeg.write_frames(
        out,
        (W, H),
        fps=FPS,
        codec='libx264',
        quality=None,
        bitrate=None,
        pix_fmt_out='yuv420p',
        macro_block_size=16,
        output_params=['-crf', '27', '-preset', 'slow', '-movflags', '+faststart', '-profile:v', 'main', '-an'],
    )
    writer.send(None)
    for i in range(N):
        f = frame(i)
        if preview and i % 60 == 0:
            f.save(f'{preview}/frame_{i:03d}.png')
        writer.send(f.tobytes())
    writer.close()


if __name__ == '__main__':
    main()
