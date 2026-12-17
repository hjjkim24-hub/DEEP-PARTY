# 해변 레이스 칸 문양 추가 (2026-12-17): coconut(코코넛 나무) / tailwind(순풍 깃발)
#   흰 판화풍 · 투명 배경 · 256px (make_race_icons.py 와 같은 그림체)
from PIL import Image, ImageDraw
import math, sys, os
S = 1024
W = (255, 255, 255, 255); T = (0, 0, 0, 0)
out = sys.argv[1]

def save(im, name):
    im.resize((256, 256), Image.LANCZOS).save(os.path.join(out, f"icon_{name}.png"))

# ── 코코넛 나무: 휜 줄기 + 잎 다섯 장 + 열매 셋
im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
# 줄기 (아래 굵게 → 위 가늘게, 살짝 휨)
segs = 14
for i in range(segs):
    t0, t1 = i / segs, (i + 1) / segs
    def P(t):
        return (430 + 160 * t * t, 920 - 560 * t)
    x0, y0 = P(t0); x1, y1 = P(t1)
    w0 = 70 - 36 * t0
    w1 = 70 - 36 * t1
    d.polygon([(x0 - w0, y0), (x0 + w0, y0), (x1 + w1, y1), (x1 - w1, y1)], fill=W)
    d.line((x1 - w1 + 6, y1 + 8, x1 + w1 - 6, y1 - 4), fill=T, width=9)      # 마디
tx, ty = 590, 360
# 잎: 꼭대기에서 휘어져 내려오는 큰 잎들 (가운데 잎맥 + 가장자리 톱니)
for ang, ln, droop in [(-160, 380, 0.55), (-120, 330, 0.35), (-60, 330, 0.35), (-20, 380, 0.55), (-90, 250, 0.1)]:
    a = math.radians(ang)
    pts_up, pts_dn = [], []
    for k in range(21):
        t = k / 20
        x = tx + math.cos(a) * ln * t
        y = ty + math.sin(a) * ln * t + droop * ln * t * t
        w = 62 * math.sin(math.pi * min(t * 1.1, 1.0))
        nx, ny = -math.sin(a), math.cos(a)
        pts_up.append((x + nx * w, y + ny * w))
        pts_dn.append((x - nx * w, y - ny * w))
    d.polygon(pts_up + pts_dn[::-1], fill=W)
    mid = [(tx + math.cos(a) * ln * k / 20, ty + math.sin(a) * ln * k / 20 + droop * ln * (k / 20) ** 2) for k in range(18)]
    d.line(mid, fill=T, width=9)
    for k in range(3, 19, 3):
        x, y = pts_up[k]
        d.line((x, y, (x + mid[min(k, 17)][0]) / 2, (y + mid[min(k, 17)][1]) / 2), fill=T, width=7)
# 열매 셋
for (cx, cy) in [(560, 430), (630, 445), (595, 495)]:
    d.ellipse((cx - 46, cy - 46, cx + 46, cy + 46), fill=W)
    d.ellipse((cx - 30, cy - 30, cx + 30, cy + 30), outline=T, width=7)
# 모래 둔덕
d.chord((220, 860, 820, 1040), 180, 360, fill=W)
save(im, "coconut")

# ── 순풍 깃발: 깃대 + 바람에 펄럭이는 삼각 깃발 + 바람 줄기
im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
d.rectangle((210, 150, 258, 900), fill=W)
d.ellipse((196, 108, 272, 184), fill=W)
d.polygon([(130, 900), (340, 900), (310, 846), (160, 846)], fill=W)
# 깃발 (오른쪽으로 펄럭)
top, bot = [], []
for k in range(21):
    t = k / 20
    x = 258 + 470 * t
    wave = 34 * math.sin(t * math.pi * 1.8)
    h = 210 * (1 - t) + 10
    top.append((x, 200 + wave + (210 - h) * 0.5))
    bot.append((x, 200 + wave + (210 - h) * 0.5 + h))
d.polygon(top + bot[::-1], fill=W)
for k in range(2, 18, 4):      # 펄럭이는 주름
    d.line((top[k][0], top[k][1] + 14, bot[k][0] - 18, bot[k][1] - 14), fill=T, width=9)
# 바람 줄기 (앞으로 →)
for i, (y, x0, x1) in enumerate([(560, 360, 860), (680, 300, 800), (800, 420, 900)]):
    pts = [(x0 + (x1 - x0) * k / 30, y + 22 * math.sin(k * 0.35 + i)) for k in range(31)]
    d.line(pts, fill=W, width=34, joint="curve")
    xe, ye = pts[-1]
    d.arc((xe - 90, ye - 110, xe + 30, ye + 10), 300, 100, fill=W, width=30)
save(im, "tailwind")
