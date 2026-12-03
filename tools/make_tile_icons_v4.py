"""칸 그림 v4 (2026-12-03): 크라켄의 배 — 화물칸 나무상자 (cargo), 조타륜 (helm).

    python make_tile_icons_v4.py  →  ../textures/tiles/icon_cargo.png · icon_helm.png
"""
import math
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "textures", "tiles")
N = 256


def make(name, draw_fn):
    s = 4
    im = Image.new("L", (N * s, N * s), 0)
    draw_fn(ImageDraw.Draw(im), N * s)
    im = im.resize((N, N), Image.LANCZOS)
    out = Image.new("RGBA", (N, N), (255, 255, 255, 0))
    out.putalpha(im)
    out.save(os.path.join(OUT, f"icon_{name}.png"))


def crate(d, w):
    # 나무상자: 굵은 테두리 + 가로 널판 3장 + 대각선 버팀목 + 모서리 쇠붙이
    u = w / 256.0
    x0, y0, x1, y1 = 34, 40, 222, 228
    d.rounded_rectangle([x0 * u, y0 * u, x1 * u, y1 * u], 14 * u, fill=255)
    ins = 22
    ix0, iy0, ix1, iy1 = x0 + ins, y0 + ins, x1 - ins, y1 - ins
    d.rectangle([ix0 * u, iy0 * u, ix1 * u, iy1 * u], fill=0)
    # 안쪽 널판 (틈을 두고)
    gap = 9
    h = (iy1 - iy0 - gap * 2) / 3.0
    for k in range(3):
        a = iy0 + k * (h + gap)
        d.rectangle([(ix0 + 7) * u, (a + 2) * u, (ix1 - 7) * u, (a + h - 2) * u], fill=255)
    # 대각선 버팀목 (검은 테두리 + 흰 가운데)
    d.line([(ix0 * u, iy1 * u), (ix1 * u, iy0 * u)], fill=0, width=int(34 * u))
    d.line([((ix0 + 4) * u, (iy1 - 4) * u), ((ix1 - 4) * u, (iy0 + 4) * u)], fill=255, width=int(20 * u))
    # 모서리 못
    for cx, cy in ((x0 + 11, y0 + 11), (x1 - 11, y0 + 11), (x0 + 11, y1 - 11), (x1 - 11, y1 - 11)):
        d.ellipse([(cx - 5) * u, (cy - 5) * u, (cx + 5) * u, (cy + 5) * u], fill=0)


def helm(d, w):
    # 조타륜: 바깥 고리 + 바퀴살 8개(바깥으로 손잡이) + 가운데 축
    u = w / 256.0
    c = 128
    ro, ri = 82, 64
    for k in range(8):
        a = math.tau * k / 8.0 + math.pi / 8.0
        ca, sa = math.cos(a), math.sin(a)
        d.line([((c + ca * 20) * u, (c + sa * 20) * u), ((c + ca * 108) * u, (c + sa * 108) * u)], fill=255, width=int(15 * u))
        hx, hy = c + ca * 112, c + sa * 112
        d.ellipse([(hx - 12) * u, (hy - 12) * u, (hx + 12) * u, (hy + 12) * u], fill=255)
    d.ellipse([(c - ro) * u, (c - ro) * u, (c + ro) * u, (c + ro) * u], fill=255)
    d.ellipse([(c - ri) * u, (c - ri) * u, (c + ri) * u, (c + ri) * u], fill=0)
    for k in range(8):
        a = math.tau * k / 8.0 + math.pi / 8.0
        ca, sa = math.cos(a), math.sin(a)
        d.line([((c + ca * 20) * u, (c + sa * 20) * u), ((c + ca * ri) * u, (c + sa * ri) * u)], fill=255, width=int(13 * u))
    d.ellipse([(c - 28) * u, (c - 28) * u, (c + 28) * u, (c + 28) * u], fill=255)
    d.ellipse([(c - 11) * u, (c - 11) * u, (c + 11) * u, (c + 11) * u], fill=0)


make("cargo", crate)
make("helm", helm)
print("ok")
