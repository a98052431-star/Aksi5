#!/usr/bin/env python3
"""AKAI - THE LAST SHADOW : painted parallax layer generator (original art).

Generates every 2.5D environment layer, UI brush texture and app icon used by
the game from scratch using procedural sumi-e ink-wash techniques.
Requires: pillow, numpy.  No external artwork is used.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV = os.path.join(ROOT, "assets", "environments")
UI = os.path.join(ROOT, "assets", "ui")
ICONS = os.path.join(ROOT, "assets", "icons")
FONTS = os.path.join(ROOT, "assets", "fonts")

INK = (12, 12, 13)
INK2 = (30, 29, 30)
CHAR = (56, 55, 56)
RED = (181, 18, 32)
RED_DARK = (120, 14, 24)
IVORY = (232, 223, 207)
PAPER = (246, 242, 233)
BEIGE = (165, 154, 140)

SS = 2  # supersampling factor
rng = random.Random(7)
nrng = np.random.default_rng(7)


# ------------------------------------------------------------------ helpers
def noise1d(n, octaves=5, base=4, seed=1):
    r = np.random.default_rng(seed)
    x = np.linspace(0, 1, n, endpoint=False)
    out = np.zeros(n)
    amp, freq = 1.0, base
    for _ in range(octaves):
        ph = r.uniform(0, 1)
        out += amp * np.sin(2 * np.pi * (freq * x + ph))
        amp *= 0.5
        freq *= 2
    return (out - out.min()) / (out.max() - out.min() + 1e-9)


def paper_grain(w, h, strength=7, seed=3):
    r = np.random.default_rng(seed)
    g = r.normal(0, strength, (h, w))
    g = np.asarray(Image.fromarray(np.uint8(np.clip(g + 128, 0, 255))).filter(ImageFilter.GaussianBlur(0.6)), float) - 128
    return g


def tile_mask(w, h, base_y, height_fn, soft=26):
    """Vertical alpha profile: 0 above silhouette, 1 below, with soft edge."""
    yy = np.arange(h)[:, None].astype(np.float32)
    top = base_y - height_fn[:w][None, :]
    a = np.clip((yy - top) / soft + 0.5, 0, 1)
    return a


def wash_alpha(w, h, seed=5, scale=14, density=0.82):
    r = np.random.default_rng(seed)
    small = r.random((max(2, h // scale), max(2, w // scale))).astype(np.float32)
    im = Image.fromarray(np.uint8(small * 255)).resize((w, h), Image.BICUBIC)
    arr = np.asarray(im, float) / 255.0
    return density * (0.72 + 0.28 * arr)


def composite_mask_layer(w, h, rgb, alpha, soft_bottom=None):
    arr = np.zeros((h, w, 4), np.float32)
    arr[..., 0], arr[..., 1], arr[..., 2] = rgb
    a = alpha
    if soft_bottom is not None:
        y0, y1 = soft_bottom
        ramp = np.clip((np.arange(h)[:, None] - y0) / max(1, (y1 - y0)), 0, 1)
        a = a * (1 - ramp * 0.88)
    arr[..., 3] = np.clip(a, 0, 1) * 255
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def bezier(p0, p1, p2, p3, n=28):
    out = []
    for i in range(n + 1):
        t = i / n
        mt = 1 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        out.append((x, y))
    return out


def tapered_stroke(draw, pts, w0, w1, fill):
    """Polygon tapered along polyline."""
    n = len(pts)
    left, right = [], []
    for i, (x, y) in enumerate(pts):
        t = i / max(1, n - 1)
        w = w0 + (w1 - w0) * t
        if i < n - 1:
            dx, dy = pts[i + 1][0] - x, pts[i + 1][1] - y
        else:
            dx, dy = x - pts[i - 1][0], y - pts[i - 1][1]
        L = math.hypot(dx, dy) + 1e-6
        nx, ny = -dy / L, dx / L
        left.append((x + nx * w / 2, y + ny * w / 2))
        right.append((x - nx * w / 2, y - ny * w / 2))
    draw.polygon(left + right[::-1], fill=fill)


def save(im, path, size=None):
    if size is not None and im.size != size:
        im = im.resize(size, Image.LANCZOS)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, optimize=True)
    print("  wrote", os.path.relpath(path, ROOT), im.size, f"{os.path.getsize(path)/1024:.0f} KB")


# ------------------------------------------------------------------ layers
def make_sky(w=1920, h=1080):
    y = np.linspace(0, 1, h)[:, None]
    top = np.array([236, 229, 214], float)
    mid = np.array([224, 213, 195], float)
    low = np.array([120, 112, 104], float)
    col = np.where(y < 0.6, top + (mid - top) * (y / 0.6), mid + (low - mid) * ((y - 0.6) / 0.4))
    arr = np.repeat(col[:, None, :], w, axis=1)
    grain = paper_grain(w, h, 6, 11)
    arr = np.clip(arr + grain[..., None], 0, 255)
    arr[..., :] *= np.linspace(1.0, 0.72, h)[:, None, None] ** 0.35
    save(Image.fromarray(arr.astype(np.uint8), "RGB"), os.path.join(ENV, "sky.png"))


def make_mountains(name, w, h, base_y, amp, base_freq, color, density, soft, seed, fade_y=None, blur=0.0):
    W, H = w * SS, h * SS
    hf = noise1d(W, 6, base_freq, seed)
    hf2 = noise1d(W, 4, base_freq * 3.1, seed + 1)
    hf = 0.78 * hf + 0.22 * hf2
    alpha = tile_mask(W, H, base_y * SS, hf * amp * SS, soft * SS)
    alpha *= wash_alpha(W, H, seed + 2, 22 * SS, density)
    # brush streak texture
    streak = noise1d(H, 3, 22, seed + 9)[:, None]
    alpha *= 0.9 + 0.1 * streak
    if fade_y:
        alpha *= 1 - np.clip((np.arange(H)[:, None] / H - fade_y[0]) / (fade_y[1] - fade_y[0]), 0, 1) * 0.9
    im = composite_mask_layer(W, H, color, alpha)
    if blur:
        im = im.filter(ImageFilter.GaussianBlur(blur * SS))
    save(im.resize((w, h), Image.LANCZOS), os.path.join(ENV, name))


def draw_pagoda(d, cx, base, scale, fill):
    tiers = 5
    bw = 150 * scale
    for i in range(tiers):
        t = i / (tiers - 1)
        y = base - i * 96 * scale
        w_t = bw * (1 - 0.55 * t)
        body_h = 62 * scale
        # body
        d.polygon([(cx - w_t * 0.42, y), (cx + w_t * 0.42, y), (cx + w_t * 0.36, y - body_h), (cx - w_t * 0.36, y - body_h)], fill=fill)
        # curved roof
        roof_y = y - body_h
        rw = w_t * 1.12
        pts = bezier((cx - rw, roof_y - 14 * scale), (cx - rw * 0.4, roof_y + 14 * scale), (cx - w_t * 0.2, roof_y - 26 * scale), (cx, roof_y - 44 * scale), 20)
        pts += bezier((cx, roof_y - 44 * scale), (cx + w_t * 0.2, roof_y - 26 * scale), (cx + rw * 0.4, roof_y + 14 * scale), (cx + rw, roof_y - 14 * scale), 20)
        pts += [(cx + w_t * 0.98, roof_y + 10 * scale), (cx - w_t * 0.98, roof_y + 10 * scale)]
        d.polygon(pts, fill=fill)
    top = base - (tiers - 1) * 96 * scale - 62 * scale - 44 * scale
    d.polygon([(cx - 5 * scale, top), (cx + 5 * scale, top), (cx + 2 * scale, top - 150 * scale), (cx - 2 * scale, top - 150 * scale)], fill=fill)
    for k in range(4):
        yy = top - 40 * scale - k * 26 * scale
        rr = 15 * scale * (1 - k * 0.18)
        d.ellipse([cx - rr, yy - rr * 0.5, cx + rr, yy + rr * 0.5], fill=fill)


def draw_torii(d, cx, base, scale, fill):
    h = 300 * scale
    pw = 9 * scale
    gap = 105 * scale
    for s in (-1, 1):
        top_x = cx + s * gap * 0.86
        bot_x = cx + s * gap
        d.polygon([(top_x - pw, base - h), (top_x + pw, base - h), (bot_x + pw * 1.15, base), (bot_x - pw * 1.15, base)], fill=fill)
    # kasagi (curved top lintel)
    pts = bezier((cx - gap * 1.62, base - h - 6 * scale), (cx - gap * 0.9, base - h + 26 * scale), (cx - gap * 0.45, base - h - 4 * scale), (cx, base - h - 2 * scale), 18)
    pts += bezier((cx, base - h - 2 * scale), (cx + gap * 0.45, base - h - 4 * scale), (cx + gap * 0.9, base - h + 26 * scale), (cx + gap * 1.62, base - h - 6 * scale), 18)
    pts += [(cx + gap * 1.62, base - h - 34 * scale), (cx - gap * 1.62, base - h - 34 * scale)]
    d.polygon(pts, fill=fill)
    d.rectangle([cx - gap * 1.34, base - h + 38 * scale, cx + gap * 1.34, base - h + 58 * scale], fill=fill)
    d.rectangle([cx - gap * 1.05, base - h * 0.68, cx + gap * 1.05, base - h * 0.68 + 17 * scale], fill=fill)


def draw_pine(d, x, base, scale, fill, seed=0):
    r = random.Random(seed)
    h = 330 * scale
    # trunk
    pts = bezier((x, base), (x + 12 * scale, base - h * 0.35), (x - 18 * scale, base - h * 0.6), (x + 6 * scale, base - h * 0.9), 18)
    tapered_stroke(d, pts, 26 * scale, 6 * scale, fill)
    # layered cloud-like foliage pads
    for i in range(6):
        t = 0.35 + 0.65 * i / 5
        cy = base - h * t
        s = (1.25 - 0.6 * t) * scale
        side = -1 if i % 2 else 1
        cx = x + side * (r.uniform(8, 46)) * scale * (1.05 - 0.45 * t)
        for k in range(3):
            rx = (78 - k * 19) * s
            ry = rx * 0.34
            d.ellipse([cx - rx + k * 6 * s, cy - ry - k * 8 * s, cx + rx + k * 6 * s, cy + ry - k * 8 * s], fill=fill)


def draw_house(d, x, base, scale, fill, window_fill=None, seed=0):
    w = 250 * scale
    wall_h = 105 * scale
    d.rectangle([x - w * 0.42, base - wall_h, x + w * 0.42, base], fill=fill)
    # hip-and-gable roof
    pts = bezier((x - w * 0.72, base - wall_h + 8 * scale), (x - w * 0.4, base - wall_h - 16 * scale), (x - w * 0.2, base - wall_h - 30 * scale), (x - w * 0.3, base - wall_h - 92 * scale), 16)
    pts += [(x + w * 0.3, base - wall_h - 92 * scale)]
    pts += bezier((x + w * 0.3, base - wall_h - 92 * scale), (x + w * 0.2, base - wall_h - 30 * scale), (x + w * 0.4, base - wall_h - 16 * scale), (x + w * 0.72, base - wall_h + 8 * scale), 16)
    d.polygon(pts, fill=fill)
    if window_fill:
        for k in (-1, 0, 1):
            wx = x + k * w * 0.22
            d.rectangle([wx - w * 0.07, base - wall_h * 0.72, wx + w * 0.07, base - wall_h * 0.34], fill=window_fill)


def make_ridge_layer(w=1920, h=560, base_y=520, seed=31):
    W, H = w * SS, h * SS
    hf = noise1d(W, 4, 3, seed)
    hf = 0.35 + 0.65 * hf
    alpha = tile_mask(W, H, base_y * SS, hf * 150 * SS, 10 * SS)
    alpha *= wash_alpha(W, H, seed, 18 * SS, 0.86)
    alpha *= 1 - np.clip((np.arange(H)[:, None] / H - 0.80) / 0.2, 0, 1)
    im = composite_mask_layer(W, H, INK, alpha)
    d = ImageDraw.Draw(im)
    # pagoda on the left ridge, torii on the right
    draw_pagoda(d, int(W * 0.20), int(H * (base_y - 122) / h * SS), 1.05 * SS, INK + (215,))
    for i, (px, s) in enumerate([(0.10, 0.9), (0.135, 1.05), (0.29, 0.95), (0.36, 0.8), (0.86, 1.0), (0.93, 0.82), (0.63, 0.85)]):
        draw_pine(d, int(W * px), int(H * (base_y - 100 + 34 * math.sin(i)) / h * SS), s * 0.75 * SS, INK + (200,), seed + i)
    draw_torii(d, int(W * 0.75), int(H * (base_y - 90) / h * SS), 0.52 * SS, INK + (210,))
    save(im.resize((w, h), Image.LANCZOS), os.path.join(ENV, "ridge_pagoda.png"))


def make_village_layer(w=1920, h=620, base_y=590, seed=44):
    W, H = w * SS, h * SS
    hf = 0.25 + 0.75 * noise1d(W, 3, 2.2, seed)
    alpha = tile_mask(W, H, base_y * SS, hf * 46 * SS, 8 * SS)
    alpha *= wash_alpha(W, H, seed, 16 * SS, 0.88)
    im = composite_mask_layer(W, H, INK2, alpha)
    d = ImageDraw.Draw(im)
    warm = (240, 196, 122, 255)
    warm_soft = (196, 148, 84, 230)
    yy = lambda v: int(H * v / h * SS)
    xx = lambda v: int(W * v)
    layout = [
        (0.09, 1.10, True), (0.235, 0.92, False), (0.38, 1.18, True),
        (0.535, 0.86, False), (0.69, 1.05, True), (0.845, 0.95, False), (0.965, 1.0, True),
    ]
    for i, (px, sc, lit) in enumerate(layout):
        draw_house(d, xx(px), yy(base_y - 6), sc * 1.05 * SS, INK2 + (235,), warm if lit else warm_soft, seed + i)
    # bamboo clumps and pines between houses
    r = random.Random(seed + 5)
    for px, sc in [(0.17, 1.0), (0.30, 0.9), (0.46, 1.05), (0.61, 0.9), (0.77, 1.0), (0.91, 0.85), (0.015, 0.95)]:
        draw_pine(d, xx(px), yy(base_y - 4), sc * 0.82 * SS, INK2 + (225,), r.randint(0, 999))
    # stone lanterns
    for px in (0.045, 0.20, 0.33, 0.49, 0.62, 0.78, 0.915):
        x = xx(px)
        gy = yy(base_y - 2)
        s = 1.0 * SS
        d.rectangle([x - 7 * s, gy - 78 * s, x + 7 * s, gy], fill=INK2 + (240,))
        d.rectangle([x - 22 * s, gy - 98 * s, x + 22 * s, gy - 78 * s], fill=INK2 + (245,))
        d.rectangle([x - 16 * s, gy - 134 * s, x + 16 * s, gy - 100 * s], fill=(248, 198, 112, 255))
        d.polygon([(x - 34 * s, gy - 134 * s), (x + 34 * s, gy - 134 * s), (x + 8 * s, gy - 160 * s), (x - 8 * s, gy - 160 * s)], fill=INK2 + (250,))
    save(im.resize((w, h), Image.LANCZOS), os.path.join(ENV, "village.png"))


def make_bamboo_layer(w=1920, h=760, seed=55):
    W, H = w * SS, h * SS
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = random.Random(seed)
    for i in range(64):
        x = r.uniform(-40, W + 40)
        top = r.uniform(H * 0.02, H * 0.24)
        sw = r.uniform(9, 24) * SS
        col = (22, 24, 22, r.randint(170, 235)) if i % 3 else (40, 42, 38, r.randint(140, 200))
        d.polygon([(x - sw, H), (x + sw, H), (x + sw * 0.42, top), (x - sw * 0.42, top)], fill=col)
        # nodes
        y = top + r.uniform(40, 90) * SS
        while y < H:
            d.line([(x - sw * 1.1, y), (x + sw * 1.1, y)], fill=(10, 10, 10, 160), width=max(2, int(2 * SS)))
            y += r.uniform(80, 130) * SS
        # leaf sprays
        for k in range(r.randint(2, 5)):
            ly = r.uniform(max(top, 60), H * 0.72)
            side = r.choice((-1, 1))
            for j in range(r.randint(4, 8)):
                ang = r.uniform(-0.9, -0.1) if side > 0 else r.uniform(math.pi + 0.1, math.pi + 0.9)
                ln = r.uniform(46, 108) * SS
                ex, ey = x + math.cos(ang) * ln * side * 0.9 + side * 26 * SS, ly + math.sin(abs(ang)) * ln * 0.72
                tapered_stroke(d, [(x + side * 8 * SS, ly), ((x + ex) / 2, (ly + ey) / 2 - 10 * SS), (ex, ey)], 9 * SS, 1.5 * SS, (18, 22, 18, r.randint(150, 220)))
    im = im.filter(ImageFilter.GaussianBlur(0.5 * SS))
    # fade bottom into mist
    arr = np.asarray(im, float)
    fade = np.clip((np.arange(H)[:, None] / H - 0.72) / 0.28, 0, 1)
    arr[..., 3] *= (1 - fade * 0.82)
    im = Image.fromarray(arr.astype(np.uint8), "RGBA")
    save(im.resize((w, h), Image.LANCZOS), os.path.join(ENV, "bamboo.png"))


def make_ground():
    w, h = 1920, 300
    W, H = w * SS, h * SS
    hf = 0.5 + 0.5 * noise1d(W, 3, 9, 77)
    top = 44 * SS + hf * 22 * SS
    yy = np.arange(H)[:, None].astype(np.float32)
    a = np.clip((yy - top[None, :]) / (10 * SS) + 0.5, 0, 1)
    a *= wash_alpha(W, H, 5, 12 * SS, 0.97)
    arr = np.zeros((H, W, 4), np.float32)
    depth = np.clip((yy - top[None, :]) / (H - 60 * SS), 0, 1)
    arr[..., 0] = 30 - 16 * depth
    arr[..., 1] = 29 - 15 * depth
    arr[..., 2] = 30 - 15 * depth
    arr[..., 3] = a * 255
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(im)
    r = random.Random(12)
    # ink grass blades along top edge
    for i in range(520):
        x = r.uniform(0, W)
        ty = float(r.uniform(44, 66) * SS)
        ln = r.uniform(18, 62) * SS
        bend = r.uniform(-28, 28) * SS
        tapered_stroke(d, [(x, ty + 6 * SS), (x + bend * 0.4, ty - ln * 0.55), (x + bend, ty - ln)], 5 * SS, 0.8 * SS, (14, 14, 15, r.randint(150, 235)))
    # stone path: staggered flat slabs with an ink shadow line, receding with depth
    for row, (y0, sh, col) in enumerate([(96, 13, (84, 78, 70, 150)), (116, 9, (72, 66, 60, 120)), (132, 6, (64, 58, 52, 90))]):
        x = -60 * SS + (row * 37 * SS)
        while x < W + 80 * SS:
            rw = r.uniform(38, 82) * SS * (1 - row * 0.14)
            rh = sh * SS * r.uniform(0.8, 1.2)
            d.ellipse([x - rw, y0 * SS - rh, x + rw, y0 * SS + rh], fill=col)
            d.arc([x - rw, y0 * SS - rh, x + rw, y0 * SS + rh], 0, 180, fill=(18, 18, 19, 150), width=max(2, int(2 * SS)))
            x += rw * 2 + r.uniform(10, 34) * SS
    # faint path edge line
    d.line([(0, 88 * SS), (W, 90 * SS)], fill=(216, 208, 192, 40), width=max(2, int(3 * SS)))
    im = im.filter(ImageFilter.GaussianBlur(0.45 * SS))
    save(im.resize((w, h), Image.LANCZOS), os.path.join(ENV, "ground.png"))


def make_bamboo_foreground():
    w, h = 1920, 760
    W, H = w * SS, h * SS
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = random.Random(91)
    # foreground framing leaves along top corners
    for cx, direction in [(W * 0.06, 1), (W * 0.94, -1), (W * 0.5, 1)]:
        start = (cx, -20)
        main = bezier(start, (cx + direction * 260 * SS, 80 * SS), (cx + direction * 520 * SS, 60 * SS), (cx + direction * 880 * SS, 190 * SS), 26)
        tapered_stroke(d, main, 22 * SS, 4 * SS, (10, 10, 11, 245))
        for i in range(26):
            t = r.uniform(0.15, 1.0)
            px, py = main[int(t * (len(main) - 1))]
            ang = r.uniform(0.25, 1.55) * (1 if r.random() < 0.75 else -1)
            ln = r.uniform(48, 128) * SS
            ex, ey = px + direction * math.cos(ang) * ln, py + math.sin(ang) * ln
            mid = ((px + ex) / 2 + direction * r.uniform(-20, 20) * SS, (py + ey) / 2 - 16 * SS)
            tapered_stroke(d, [(px, py), mid, (ex, ey)], 12 * SS, 1.5 * SS, (11, 11, 12, 236))
        # maple leaves on branch
        for i in range(34):
            t = r.uniform(0.3, 1.0)
            px, py = main[int(t * (len(main) - 1))]
            lx = px + r.uniform(-70, 70) * SS
            ly = py + r.uniform(-10, 110) * SS
            s = r.uniform(11, 24) * SS
            col = (r.randint(150, 198), r.randint(16, 34), r.randint(24, 40), 255)
            for k in range(5):
                a = -math.pi / 2 + (k - 2) * 0.62 + r.uniform(-0.15, 0.15)
                d.polygon([(lx, ly), (lx + math.cos(a - 0.26) * s, ly + math.sin(a - 0.26) * s),
                           (lx + math.cos(a) * s * 1.35, ly + math.sin(a) * s * 1.35),
                           (lx + math.cos(a + 0.26) * s, ly + math.sin(a + 0.26) * s)], fill=col)
    im = im.filter(ImageFilter.GaussianBlur(0.35 * SS))
    arr = np.asarray(im, float)
    fade = np.clip((np.arange(H)[:, None] / H - 0.55) / 0.45, 0, 1)
    arr[..., 3] *= (1 - fade)
    save(Image.fromarray(arr.astype(np.uint8), "RGBA").resize((w, h), Image.LANCZOS), os.path.join(ENV, "fg_branches.png"))


def make_mist_bands():
    """Soft, vertically tile-safe mist bands (alpha fades to 0 at top & bottom)."""
    for name, seed, h in [("mist_wide.png", 101, 420), ("mist_low.png", 202, 300)]:
        w = 1920
        W, H = w * SS, h * SS
        n = nrng.random((H // (6 * SS) + 2, W // (10 * SS) + 2)).astype(np.float32)
        n = np.asarray(Image.fromarray(np.uint8(n * 255)).resize((W, H), Image.BICUBIC), float) / 255
        y = np.linspace(0, 1, H)[:, None]
        prof = np.sin(np.pi * y) ** 1.4          # zero at both edges -> no hard band
        a = np.clip((n * 0.85 + 0.22) * prof * 0.9, 0, 1)
        arr = np.zeros((H, W, 4), np.float32)
        arr[..., 0], arr[..., 1], arr[..., 2] = 243, 238, 228
        arr[..., 3] = a * 235
        im = Image.fromarray(arr.astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(4 * SS))
        save(im.resize((w, h), Image.LANCZOS), os.path.join(ENV, name))


def make_dark_forest():
    w, h = 1920, 760
    W, H = w * SS, h * SS
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = random.Random(303)
    for i in range(20):
        x = r.uniform(40, W - 40)
        sc = r.uniform(1.1, 2.1)
        draw_pine(d, x, H - 10, sc * SS * 0.9, (9, 9, 10, r.randint(210, 255)), r.randint(0, 900))
    # hanging mist
    arr = np.asarray(im.filter(ImageFilter.GaussianBlur(0.5 * SS)), float)
    y = np.linspace(0, 1, H)[:, None]
    arr[..., 3] *= np.clip(0.35 + y * 0.9, 0, 1)
    save(Image.fromarray(arr.astype(np.uint8), "RGBA").resize((w, h), Image.LANCZOS), os.path.join(ENV, "forest_dark.png"))


def make_snow_ridge():
    w, h = 1920, 520
    W, H = w * SS, h * SS
    hf = noise1d(W, 5, 4, 707)
    alpha = tile_mask(W, H, 500 * SS, hf * 250 * SS, 12 * SS)
    arr = np.zeros((H, W, 4), np.float32)
    yy = np.arange(H)[:, None]
    top = 500 * SS - hf[None, :] * 250 * SS
    shade = np.clip((yy - top) / (240 * SS), 0, 1)
    arr[..., 0] = 232 - 70 * shade
    arr[..., 1] = 236 - 70 * shade
    arr[..., 2] = 238 - 66 * shade
    arr[..., 3] = alpha * 245
    arr[..., 3] *= 1 - np.clip((np.arange(H)[:, None] / H - 0.75) / 0.25, 0, 1)
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    save(im.resize((w, h), Image.LANCZOS), os.path.join(ENV, "snow_ridge.png"))


# ------------------------------------------------------------------ UI
def make_ui():
    # soft vignette
    w, h = 512, 512
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.sqrt(((x - w / 2) / (w / 2)) ** 2 + ((y - h / 2) / (h / 2)) ** 2)
    a = np.clip((r - 0.55) / 0.85, 0, 1) ** 1.7 * 0.86
    arr = np.zeros((h, w, 4), np.uint8)
    arr[..., 3] = (a * 255).astype(np.uint8)
    save(Image.fromarray(arr, "RGBA"), os.path.join(UI, "vignette.png"))

    # brush stroke line (white, tintable)
    for name, seed in [("brush_line.png", 5), ("brush_line_2.png", 9)]:
        W, H = 640, 40
        r_ = random.Random(seed)
        im = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(im)
        pts = [(6 + i * (W - 12) / 60, H / 2 + r_.uniform(-3, 3) + 3 * math.sin(i / 9)) for i in range(61)]
        tapered_stroke(d, pts, 15, 5, 255)
        for k in range(36):
            px = r_.uniform(20, W - 20)
            py = H / 2 + r_.uniform(-11, 11)
            rr = r_.uniform(0.6, 2.2)
            d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=r_.randint(90, 200))
        im = im.filter(ImageFilter.GaussianBlur(0.6))
        arr = np.zeros((H, W, 4), np.uint8)
        arr[..., :3] = 255
        arr[..., 3] = np.asarray(im)
        save(Image.fromarray(arr, "RGBA"), os.path.join(UI, name))

    # red seal stamp
    W = 256
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([10, 10, W - 10, W - 10], fill=(181, 18, 32, 235), outline=(120, 14, 24, 255), width=6)
    d.ellipse([26, 26, W - 26, W - 26], outline=(246, 226, 210, 110), width=3)
    arr = np.asarray(im, float)
    n = nrng.random((W, W))
    n = np.asarray(Image.fromarray(np.uint8(n * 255)).filter(ImageFilter.GaussianBlur(1.2)), float) / 255
    arr[..., 3] *= 0.82 + 0.18 * n
    save(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA"), os.path.join(UI, "seal.png"))

    # ink splash blob (for transitions / effects)
    W = 512
    im = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(im)
    rr = random.Random(4)
    d.ellipse([70, 82, 440, 430], fill=255)
    for k in range(46):
        a = rr.uniform(0, 2 * math.pi)
        rad = rr.uniform(150, 232)
        cx, cy = W / 2 + math.cos(a) * rad, W / 2 + math.sin(a) * rad * 0.92
        s = rr.uniform(4, 26) * (1 - rad / 330)
        d.ellipse([cx - s, cy - s, cx + s, cy + s], fill=rr.randint(150, 255))
    im = im.filter(ImageFilter.GaussianBlur(3))
    arr = np.zeros((W, W, 4), np.uint8)
    arr[..., :3] = 12
    arr[..., 3] = np.asarray(im)
    save(Image.fromarray(arr, "RGBA"), os.path.join(UI, "ink_splash.png"))

    # red maple leaf particle
    W = 96
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = W / 2, W / 2 + 6
    for k in range(5):
        a = -math.pi / 2 + (k - 2) * 0.66
        s = 34 if k == 2 else 28
        d.polygon([(cx, cy), (cx + math.cos(a - 0.3) * s, cy + math.sin(a - 0.3) * s),
                   (cx + math.cos(a) * s * 1.45, cy + math.sin(a) * s * 1.45),
                   (cx + math.cos(a + 0.3) * s, cy + math.sin(a + 0.3) * s)], fill=(186, 22, 34, 255))
    d.line([(cx, cy), (cx + 4, cy + 34)], fill=(120, 14, 24, 255), width=3)
    save(im.resize((48, 48), Image.LANCZOS), os.path.join(UI, "leaf_red.png"))

    # cherry petal
    W = 64
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([10, 16, 54, 48], fill=(244, 222, 220, 240))
    d.polygon([(30, 22), (34, 22), (36, 12), (28, 12)], fill=(244, 222, 220, 0))
    save(im.resize((32, 32), Image.LANCZOS), os.path.join(UI, "petal.png"))

    # soft glow disc (for lantern/sun light)
    W = 256
    y, x = np.mgrid[0:W, 0:W].astype(np.float32)
    r = np.sqrt((x - W / 2) ** 2 + (y - W / 2) ** 2) / (W / 2)
    a = np.clip(1 - r, 0, 1) ** 2.2
    arr = np.zeros((W, W, 4), np.uint8)
    arr[..., :3] = 255
    arr[..., 3] = (a * 255).astype(np.uint8)
    save(Image.fromarray(arr, "RGBA"), os.path.join(UI, "glow.png"))

    # paper panel (ivory card with soft ink edge, used as 9-slice background)
    W, H = 512, 512
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([8, 8, W - 8, H - 8], 18, fill=(240, 233, 220, 242), outline=(28, 27, 26, 235), width=4)
    d.rounded_rectangle([22, 22, W - 22, H - 22], 10, outline=(181, 18, 32, 190), width=2)
    arr = np.asarray(im, float)
    g = paper_grain(W, H, 5, 21)
    arr[..., :3] = np.clip(arr[..., :3] + g[..., None], 0, 255)
    save(Image.fromarray(arr.astype(np.uint8), "RGBA"), os.path.join(UI, "paper_panel.png"))


# ------------------------------------------------------------------ icons
def make_icons():
    S = 512
    im = Image.new("RGB", (S, S), (9, 9, 9))
    d = ImageDraw.Draw(im)
    # paper sun
    d.ellipse([S * 0.20, S * 0.13, S * 0.80, S * 0.73], fill=(245, 240, 230))
    d.ellipse([S * 0.265, S * 0.20, S * 0.735, S * 0.665], fill=(181, 18, 32))
    # ink mountains
    d.polygon([(0, S), (0, S * 0.80), (S * 0.22, S * 0.58), (S * 0.42, S * 0.79), (S * 0.62, S * 0.62), (S * 0.82, S * 0.76), (S, S * 0.66), (S, S)], fill=(12, 12, 13))
    d.polygon([(0, S), (0, S * 0.90), (S * 0.30, S * 0.74), (S * 0.55, S * 0.90), (S * 0.78, S * 0.78), (S, S * 0.88), (S, S)], fill=(30, 29, 30))
    # torii silhouette
    d.rectangle([S * 0.44, S * 0.50, S * 0.47, S * 0.92], fill=(9, 9, 9))
    d.rectangle([S * 0.53, S * 0.50, S * 0.56, S * 0.92], fill=(9, 9, 9))
    d.polygon([(S * 0.37, S * 0.46), (S * 0.63, S * 0.46), (S * 0.66, S * 0.42), (S * 0.34, S * 0.42)], fill=(9, 9, 9))
    d.rectangle([S * 0.39, S * 0.52, S * 0.61, S * 0.545], fill=(9, 9, 9))
    # kanji + roman
    try:
        f1 = ImageFont.truetype(os.path.join(FONTS, "ShipporiMincho-Bold.ttf"), 64)
        d.text((S * 0.5, S * 0.84), "赤い影", font=f1, fill=(232, 223, 207), anchor="mm")
    except Exception as e:
        print("font draw skipped:", e)
    arr = np.asarray(im, float) + paper_grain(S, S, 4, 5)[..., None]
    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")
    os.makedirs(ICONS, exist_ok=True)
    save(out, os.path.join(ICONS, "icon_512.png"))
    save(out, os.path.join(ICONS, "icon_192.png"), (192, 192))
    save(out.filter(ImageFilter.GaussianBlur(1)), os.path.join(ROOT, "assets", "splash.png"), (512, 512))

    # ink vector icon.svg (crisp at any density)
    svg = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
<rect width="512" height="512" fill="#090909"/>
<circle cx="256" cy="222" r="160" fill="#F5F0E6"/>
<circle cx="256" cy="222" r="120" fill="#B51220"/>
<path d="M0 512V410l112-112 102 108 104-92 104 84 90-58v72z" fill="#0c0c0d"/>
<path d="M0 512V460l154-84 128 84 118-66 112 58v60z" fill="#1e1d1e"/>
<path d="M225 256h16v216h-16zM271 256h16v216h-16zM188 236h136l16-22H172zM198 268h116v13H198z" fill="#090909"/>
<circle cx="256" cy="222" r="120" fill="none" stroke="#78101a" stroke-width="5"/>
</svg>
'''
    with open(os.path.join(ROOT, "icon.svg"), "w") as f:
        f.write(svg)
    print("  wrote icon.svg")


if __name__ == "__main__":
    print("Generating painted environment layers...")
    os.makedirs(ENV, exist_ok=True)
    make_sky()
    make_mountains("mountains_far.png", 1920, 520, 500, 200, 3.0, (78, 78, 80), 0.60, 30, 101, fade_y=(0.62, 1.0))
    make_mountains("mountains_mid.png", 1920, 520, 505, 260, 2.2, (34, 34, 36), 0.88, 14, 202, fade_y=(0.72, 1.0))
    make_mountains("mountains_near.png", 1920, 460, 450, 210, 1.6, (16, 16, 17), 0.95, 10, 303, fade_y=(0.80, 1.0))
    make_ridge_layer()
    make_bamboo_layer()
    make_village_layer()
    make_ground()
    make_mist_bands()
    make_bamboo_foreground()
    make_dark_forest()
    make_snow_ridge()
    print("Generating UI textures...")
    make_ui()
    print("Generating icons...")
    make_icons()
    print("Done.")
