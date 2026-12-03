"""칸 그림 v3 (2026-12-03): 상점 = 달러 기호 ($), 전기뱀장어 = 번개, 크라켄 보물상자 = 열린 상자에서 나오는 촉수.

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
    # 상점: 굵은 달러 기호 ($)
    from PIL import ImageFont
    f = ImageFont.truetype(os.path.join(os.path.dirname(HERE), "fonts", "Poppins-Bold.ttf"), int(w * 0.86))
    bb = d.textbbox((0, 0), "$", font=f)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    d.text(((w - tw) / 2 - bb[0], (w - th) / 2 - bb[1]), "$", font=f, fill=255)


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


def pearl_clam(d, w):
    # 진주 조개: 뒤로 활짝 열린 가리비 윗껍데기(물결 테두리 · 골) + 앞 아랫껍데기 그릇 + 그 위 큰 진주
    u = w / 256.0
    cx, py = 128, 168            # 껍데기 경첩(아래 가운데)
    R = 104
    # 윗껍데기: 부채 + 테두리에 작은 원을 이어 물결 모양
    d.pieslice([(cx - R) * u, (py - R) * u, (cx + R) * u, (py + R) * u], 195, 345, fill=255)
    for k in range(9):
        a = math.radians(195 + (k + 0.5) * 150 / 9)
        ex, ey = cx + math.cos(a) * R, py + math.sin(a) * R
        rr = 15
        d.ellipse([(ex - rr) * u, (ey - rr) * u, (ex + rr) * u, (ey + rr) * u], fill=255)
    for k in range(1, 9):
        a = math.radians(195 + k * 150 / 9)
        d.line([(cx * u, py * u), ((cx + math.cos(a) * (R + 4)) * u, (py + math.sin(a) * (R + 4)) * u)], fill=0, width=int(6 * u))
    # 아랫껍데기 그릇 (틈 → 그릇)
    d.chord([(cx - 98) * u, (py - 40) * u, (cx + 98) * u, (py + 70) * u], 0, 180, fill=0)
    d.chord([(cx - 88) * u, (py - 30) * u, (cx + 88) * u, (py + 60) * u], 0, 180, fill=255)
    for k in (-50, 0, 50):
        d.line([((cx + k * 0.6) * u, (py + 20) * u), ((cx + k) * u, (py + 52) * u)], fill=0, width=int(5 * u))
    # 진주 (틈 → 진주 → 반짝임)
    pr, pcy = 40, py - 18
    d.ellipse([(cx - pr - 9) * u, (pcy - pr - 9) * u, (cx + pr + 9) * u, (pcy + pr + 9) * u], fill=0)
    d.ellipse([(cx - pr) * u, (pcy - pr) * u, (cx + pr) * u, (pcy + pr) * u], fill=255)
    d.ellipse([(cx - 22) * u, (pcy - 24) * u, (cx - 6) * u, (pcy - 8) * u], fill=0)


def gavel(d, w):
    # 경매 망치: 비스듬한 망치 머리 + 손잡이 + 아래 받침판
    u = w / 256.0
    import math as m
    ang = -0.62
    def rot(x, y, cx=118, cy=104):
        dx, dy = x - cx, y - cy
        return ((cx + dx * m.cos(ang) - dy * m.sin(ang)) * u, (cy + dx * m.sin(ang) + dy * m.cos(ang)) * u)
    head = [rot(60, 70), rot(176, 70), rot(176, 138), rot(60, 138)]
    d.polygon(head, fill=255)
    for x in (82, 154):
        d.line([rot(x, 66), rot(x, 142)], fill=0, width=int(8 * u))
    hx, hy = 118, 138
    handle = [rot(108, 136), rot(128, 136), rot(128, 236), rot(108, 236)]
    d.polygon(handle, fill=255)
    # 받침판
    d.rounded_rectangle([118 * u, 212 * u, 236 * u, 240 * u], 8 * u, fill=255)
    d.rounded_rectangle([132 * u, 196 * u, 222 * u, 214 * u], 6 * u, fill=255)
    d.line([(132 * u, 212 * u), (222 * u, 212 * u)], fill=0, width=int(5 * u))


make("shop", shop)
make("eel", bolt)
make("kraken_chest", kraken_chest)
make("pearl_clam", pearl_clam)
make("auction", gavel)
print("ok")
