"""팜 쇼어(해변 레이스) 보드게임 상자 그림 — render_boardbox.py 와 같은 상자 모양 · 같은 자리로 잘라서 저장.

    python render_palm_box.py   → ../textures/boards/palm_shore_box.png
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_boardbox as rb  # noqa: E402

L = rb.L
SAND = (240, 212, 154)
SUN = (255, 214, 140)
INK = (40, 26, 12)


def beach_scene(S):
    y, x = np.mgrid[0:S, 0:S].astype(np.float32) / S
    sky_top = np.array([64, 140, 214], np.float32)
    sky_low = np.array([250, 214, 168], np.float32)
    col = rb.lerp(sky_top, sky_low, np.clip(y / 0.36, 0, 1)[..., None])
    # 해 (오른쪽 위) + 번짐
    d = np.sqrt((x - 0.74) ** 2 + (y - 0.2) ** 2)
    col += (np.exp(-(d / 0.05) ** 2) * 255 + np.exp(-(d / 0.18) ** 2) * 60)[..., None] * np.array([1.0, 0.86, 0.6], np.float32)
    # 바다 (수평선 0.36 ~ 해변 0.6)
    sea_t = np.clip((y - 0.36) / 0.24, 0, 1)[..., None]
    sea = rb.lerp(np.array([22, 104, 150], np.float32), np.array([40, 190, 180], np.float32), sea_t)
    glit = np.clip(np.sin(x * 260 + np.sin(y * 90) * 3) * np.sin(y * 210), 0, 1) ** 6
    sea += (glit * np.exp(-((x - 0.74) / 0.12) ** 2))[..., None] * 160
    col = np.where((y >= 0.36)[..., None], sea, col)
    # 모래사장 (물결 모양 경계 + 젖은 모래 띠)
    shore = 0.6 + 0.02 * np.sin(x * 14) + 0.01 * np.sin(x * 37)
    wet = np.clip(1 - np.abs(y - shore) / 0.02, 0, 1)
    sand = np.array(SAND, np.float32) * (0.92 + 0.08 * np.sin(y * 300 + np.sin(x * 20) * 2))[..., None]
    col = np.where((y >= shore)[..., None], sand, col)
    col = rb.lerp(col, np.array([255, 255, 250], np.float32), (wet * 0.7)[..., None])
    vign = np.clip(1.25 - np.sqrt((x - 0.5) ** 2 + (y - 0.55) ** 2) * 0.9, 0.55, 1)
    col *= vign[..., None]
    return rb.rgba(np.concatenate([col, np.full((S, S, 1), 255, np.float32)], axis=2))


def palm(img, base, h, lean, scale=1.0):
    d = ImageDraw.Draw(img)
    bx, by = base
    pts = []
    for i in range(26):
        t = i / 25
        pts.append((bx + lean * h * (t ** 1.6), by - h * t))
    for i in range(len(pts) - 1):
        w = int((34 - 16 * i / 25) * scale)
        d.line([pts[i], pts[i + 1]], fill=(70, 46, 26, 255), width=w)
        if i % 2 == 0:
            d.line([(pts[i][0] - w * 0.5, pts[i][1]), (pts[i][0] + w * 0.5, pts[i][1] + 4)], fill=(48, 30, 16, 255), width=4)
    tx, ty = pts[-1]
    for k in range(9):
        a = math.radians(-180 + k * 22 + 8)
        ln = (300 + 60 * math.sin(k * 1.7)) * scale
        leaf = []
        for j in range(16):
            t = j / 15
            lx = tx + math.cos(a) * ln * t
            ly = ty + math.sin(a) * ln * t * 0.55 + (t ** 2) * 160 * scale
            leaf.append((lx, ly))
        for j in range(len(leaf) - 1):
            w = int(46 * scale * (1 - j / 16))
            d.line([leaf[j], leaf[j + 1]], fill=(24, 96, 52, 255), width=max(w, 3))
            nx, ny = leaf[j]
            d.line([(nx, ny), (nx + 18 * scale, ny + 30 * scale)], fill=(30, 120, 64, 255), width=6)
    d.ellipse([tx - 26 * scale, ty - 10 * scale, tx + 26 * scale, ty + 40 * scale], fill=(90, 62, 30, 255))


def lighthouse(img, base, h):
    d = ImageDraw.Draw(img)
    bx, by = base
    w0, w1 = h * 0.16, h * 0.1
    for k in range(6):
        y0 = by - h * k / 6
        y1 = by - h * (k + 1) / 6
        a = w0 + (w1 - w0) * k / 6
        b = w0 + (w1 - w0) * (k + 1) / 6
        d.polygon([(bx - a, y0), (bx + a, y0), (bx + b, y1), (bx - b, y1)], fill=(236, 232, 222, 255) if k % 2 == 0 else (196, 56, 46, 255))
    d.rectangle([bx - w1 * 1.2, by - h - h * 0.14, bx + w1 * 1.2, by - h], fill=(40, 40, 44, 255))
    d.rectangle([bx - w1 * 0.8, by - h - h * 0.12, bx + w1 * 0.8, by - h - h * 0.02], fill=(255, 230, 150, 255))
    d.polygon([(bx - w1 * 1.4, by - h - h * 0.14), (bx + w1 * 1.4, by - h - h * 0.14), (bx, by - h - h * 0.26)], fill=(40, 40, 44, 255))


def flag(img, at, s):
    d = ImageDraw.Draw(img)
    x, y = at
    d.line([(x, y), (x, y - s * 2.2)], fill=(60, 60, 64, 255), width=10)
    n = 5
    for j in range(3):
        for i in range(n):
            c = (250, 250, 246, 255) if (i + j) % 2 == 0 else (20, 20, 24, 255)
            x0 = x + i * s * 0.24
            y0 = y - s * 2.2 + j * s * 0.24 + 10 * math.sin(i * 0.9)
            d.rectangle([x0, y0, x0 + s * 0.24, y0 + s * 0.24], fill=c)


def lid_art():
    img = beach_scene(L)
    lighthouse(img, (1760, 1180), 520)
    palm(img, (230, 1500), 760, 0.32)
    palm(img, (420, 1540), 560, 0.45, 0.8)
    palm(img, (1880, 1560), 640, -0.35, 0.9)
    # 모래 위 길 (점선 칸) — 레이스 느낌
    d = ImageDraw.Draw(img)
    path = []
    for i in range(14):
        t = i / 13
        path.append((260 + t * 1400, 1760 - 380 * t + 90 * math.sin(t * 6)))
    for (x, y) in path:
        d.rounded_rectangle([x - 46, y - 32, x + 46, y + 32], radius=10, fill=(250, 240, 214, 255), outline=(150, 110, 60, 255), width=5)
    flag(img, (path[-1][0] + 60, path[-1][1] - 10), 120)
    rb.place_pawn(img, rb.PALETTE["coral"], (path[9][0], path[9][1] + 20), 430)
    rb.place_pawn(img, rb.PALETTE["mint"], (path[6][0], path[6][1] + 20), 380)
    rb.place_pawn(img, rb.PALETTE["lavender"], (path[3][0], path[3][1] + 20), 350)
    rb.place_pawn(img, rb.PALETTE["sand"], (path[1][0] + 40, path[1][1] + 30), 330)
    rb.die(img, 1180, 1880, 70)
    rb.pill(img, "DEEP PARTY", (1024, 205), 62, bg=(40, 26, 12, 200), border=(255, 214, 140, 170), spacing=10)
    rb.text_block(img, "PALM", (1024, 430), 250, fill=(255, 248, 232), outline=INK, rim=SUN, spacing=10)
    rb.text_block(img, "SHORE", (1024, 665), 250, fill=(255, 248, 232), outline=INK, rim=SUN, spacing=10)
    rb.pill(img, "BOARD 02", (300, 1905), 46, bg=(40, 26, 12, 210), border=(255, 214, 140, 170), spacing=6)
    rb.pill(img, "RACE · 1-4 PLAYERS", (1640, 1905), 46, bg=(40, 26, 12, 210), border=(255, 214, 140, 170), spacing=6)
    frame = Image.new("RGBA", img.size, (0, 0, 0, 0))
    fd = ImageDraw.Draw(frame)
    fd.rounded_rectangle([46, 46, L - 47, L - 47], radius=60, outline=(255, 248, 232, 140), width=6)
    fd.rounded_rectangle([64, 64, L - 65, L - 65], radius=48, outline=(255, 214, 140, 90), width=3)
    img.alpha_composite(frame)
    return img


def side_band(w, h, title, sub, dark=False):
    base = np.array([196, 150, 84] if not dark else [120, 84, 44], np.float32)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    col = base * (1.0 + 0.16 * (1 - y / h))[..., None]
    col += (np.sin(x / 38 + np.sin(y / 30) * 1.5) * 0.5 + 0.5)[..., None] * 6
    img = rb.rgba(np.concatenate([col, np.full((h, w, 1), 255, np.float32)], axis=2))
    d = ImageDraw.Draw(img)
    d.rectangle([0, int(h * 0.1), w, int(h * 0.1) + 5], fill=(255, 240, 210, 140))
    d.rectangle([0, int(h * 0.86), w, int(h * 0.86) + 5], fill=(255, 240, 210, 140))
    if title:
        f = rb.font(int(h * 0.34))
        d.text((w * 0.05, h * 0.27), title, font=f, fill=(255, 248, 232), stroke_width=4, stroke_fill=INK)
    if sub:
        f2 = rb.font(int(h * 0.19))
        tw = d.textlength(sub, font=f2)
        d.text((w * 0.95 - tw, h * 0.39), sub, font=f2, fill=(60, 36, 14))
    return img


def main():
    lid = lid_art()
    side_w, side_h = 2048, int(2048 * rb.BOX_H)
    box = rb.render_box(lid, side_band(side_w, side_h, "PALM SHORE", "BOARD 02"),
                        side_band(side_w, side_h, "DEEP PARTY", "RACE", dark=True), "palm_shore_box.png")
    shadow = rb.render_shadow()
    union = Image.new("RGBA", box.size)
    for im in (box, shadow):
        union.alpha_composite(im)
    bb = union.getbbox()
    box.crop(bb).save(os.path.join(rb.OUT, "palm_shore_box.png"))
    print("saved", bb)


if __name__ == "__main__":
    main()
