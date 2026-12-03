"""칸 그림 v3 (2026-12-03): 상점 = 물약병 + 작은 방패, 전기뱀장어 = 번개, 크라켄 보물상자 = 열린 상자에서 나오는 촉수.

    python make_tile_icons_v3.py  →  ../textures/tiles/icon_shop.png · icon_eel.png · icon_kraken_chest.png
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


def shop(d, w):
    u = w / 256.0
    # 둥근 물약병 (왼쪽 가운데)
    cx, cy, R = 108 * u, 150 * u, 66 * u
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=255)
    d.rounded_rectangle([cx - 22 * u, 52 * u, cx + 22 * u, 100 * u], 6 * u, fill=255)       # 목
    d.rounded_rectangle([cx - 30 * u, 34 * u, cx + 30 * u, 56 * u], 8 * u, fill=255)       # 코르크
    d.rectangle([cx - 30 * u, 55 * u, cx + 30 * u, 61 * u], fill=0)                        # 코르크 틈
    # 물약 물결선 + 반짝임 · 거품 (파낸 홈)
    pts = [(cx - R * 0.86 + k * 4 * u, cy - 6 * u + math.sin(k * 0.32) * 7 * u) for k in range(int(R * 1.72 / (4 * u)) + 1)]
    d.line(pts, fill=0, width=int(9 * u))
    d.arc([cx - R * 0.72, cy - R * 0.72, cx + R * 0.72, cy + R * 0.72], 200, 250, fill=0, width=int(10 * u))
    for bx, by, br in [(cx + 14 * u, cy + 26 * u, 9 * u), (cx - 18 * u, cy + 40 * u, 6 * u), (cx + 30 * u, cy + 6 * u, 5 * u)]:
        d.ellipse([bx - br, by - br, bx + br, by + br], fill=0)
    # 작은 방패 (오른쪽 아래, 물약병과 틈을 두고 겹침)
    sx, sy, sw, sh = 186 * u, 168 * u, 50 * u, 62 * u

    def shield(grow, col):
        g = grow
        top = sy - sh * 0.55 - g
        d.polygon([(sx - sw - g, top), (sx + sw + g, top), (sx + sw + g, sy + sh * 0.05),
                   (sx, sy + sh + g * 1.4), (sx - sw - g, sy + sh * 0.05)], fill=col)
    shield(13 * u, 0)
    shield(0, 255)
    d.line([(sx, sy - sh * 0.4), (sx, sy + sh * 0.7)], fill=0, width=int(9 * u))
    d.line([(sx - sw * 0.72, sy - sh * 0.05), (sx + sw * 0.72, sy - sh * 0.05)], fill=0, width=int(9 * u))


def bolt(d, w):
    u = w / 256.0
    pts = [(150, 18), (58, 140), (118, 140), (92, 238), (198, 102), (136, 102), (178, 18)]
    d.polygon([(x * u, y * u) for x, y in pts], fill=255)


def kraken_chest(d, w):
    u = w / 256.0

    def bez(ps, t):
        n = len(ps) - 1
        x = y = 0.0
        for k, (px, py) in enumerate(ps):
            c = math.comb(n, k) * (1 - t) ** (n - k) * t ** k
            x += c * px
            y += c * py
        return x, y

    def tentacle(ps, r0, r1, side, col, grow):
        pts = []
        for k in range(81):
            t = k / 80.0
            x, y = bez(ps, t)
            pts.append((x * u, y * u, (r0 + (r1 - r0) * t ** 0.8) * u))
        for x, y, r in pts:
            rr = r + grow * u
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=col)
        return pts

    def suckers(pts, side):
        for k in range(10, 66, 8):
            x, y, r = pts[k]
            x2, y2, _ = pts[k + 1]
            nx, ny = -(y2 - y), (x2 - x)
            ln = math.hypot(nx, ny) or 1
            sx, sy = x + nx / ln * r * 0.42 * side, y + ny / ln * r * 0.42 * side
            sr = r * 0.3
            d.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=0)

    # 뒤로 젖혀진 뚜껑
    lid = [(50, 132), (206, 132), (194, 86), (62, 86)]
    d.polygon([(x * u, y * u) for x, y in lid], fill=255)
    d.line([(58 * u, 112 * u), (198 * u, 112 * u)], fill=0, width=int(7 * u))
    # 촉수 셋: 상자 안(아래)에서 올라와 끝이 말림
    T = [
        ([(84, 176), (74, 120), (34, 100), (28, 56), (52, 34), (62, 56)], 1),
        ([(128, 176), (134, 116), (112, 76), (124, 34), (152, 26), (148, 48)], -1),
        ([(172, 176), (184, 118), (226, 104), (230, 60), (206, 40), (198, 62)], -1),
    ]
    for ps, side in T:
        tentacle(ps, 19, 6, side, 0, 8)      # 틈 (뚜껑 · 다른 촉수와 떨어져 보이게)
    for ps, side in T:
        suckers(tentacle(ps, 19, 6, side, 255, 0), side)
    # 상자 몸통 (틈 → 몸통) — 촉수 밑동을 덮음
    d.rounded_rectangle([30 * u, 138 * u, 226 * u, 240 * u], 14 * u, fill=0)
    d.rounded_rectangle([40 * u, 146 * u, 216 * u, 232 * u], 10 * u, fill=255)
    d.line([(40 * u, 168 * u), (216 * u, 168 * u)], fill=0, width=int(8 * u))
    for x in (76, 180):
        d.line([(x * u, 146 * u), (x * u, 232 * u)], fill=0, width=int(8 * u))
    d.rounded_rectangle([110 * u, 158 * u, 146 * u, 202 * u], 6 * u, fill=0)
    d.rounded_rectangle([117 * u, 165 * u, 139 * u, 195 * u], 4 * u, fill=255)
    d.ellipse([124 * u, 172 * u, 132 * u, 180 * u], fill=0)
    d.rectangle([126 * u, 178 * u, 130 * u, 189 * u], fill=0)


make("shop", shop)
make("eel", bolt)
make("kraken_chest", kraken_chest)
print("ok")
