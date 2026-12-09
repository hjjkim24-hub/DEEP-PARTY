# 해변 레이스 칸 문양 4종 (흰 판화풍 · 투명 배경 · 256px)
#   wave: 말려 부서지는 큰 파도 / rope: 둥글게 감긴 밧줄 매듭 / current: 앞으로 흐르는 물결 화살 / goal: 체크 깃발
from PIL import Image, ImageDraw
import math, sys, os
S = 1024
W = (255, 255, 255, 255); T = (0, 0, 0, 0)
out = sys.argv[1]

def save(im, name):
    im.resize((256, 256), Image.LANCZOS).save(os.path.join(out, f"icon_{name}.png"))

# ── 큰 파도
im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
cx, cy = 470, 520
d.ellipse((cx - 330, cy - 330, cx + 330, cy + 330), fill=W)          # 큰 말림
d.ellipse((cx - 200, cy - 180, cx + 230, cy + 250), fill=T)          # 말린 안쪽 빈 곳
d.ellipse((cx - 120, cy - 60, cx + 140, cy + 200), fill=W)           # 안쪽 소용돌이
d.ellipse((cx - 50, cy + 10, cx + 80, cy + 140), fill=T)
d.rectangle((0, 760, S, S), fill=T)
d.polygon([(80, 860), (180, 700), (320, 760), (470, 690), (640, 760), (800, 700), (960, 780), (960, 900), (80, 900)], fill=W)
# 물마루의 거품 손가락
for k in range(7):
    a = math.radians(200 + k * 18)
    x0, y0 = cx + 330 * math.cos(a), cy + 330 * math.sin(a)
    d.ellipse((x0 - 40, y0 - 40, x0 + 40, y0 + 40), fill=W)
for k in range(5):
    x = 640 + k * 70; y = 260 + k * 30
    d.ellipse((x - 26, y - 26, x + 26, y + 26), fill=W)
# 결 (투명 선)
for k in range(4):
    r = 300 - k * 28
    d.arc((cx - r, cy - r, cx + r, cy + r), 140, 260, fill=T, width=10)
for x in range(140, 940, 110):
    d.line((x, 820, x + 60, 800), fill=T, width=10)
save(im, "wave")

# ── 밧줄 (둥글게 감긴 밧줄 + 매듭 끝)
im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
cx, cy = 512, 480
for r in (330, 240, 150):
    d.ellipse((cx - r - 46, cy - r - 46, cx + r + 46, cy + r + 46), fill=W)
    d.ellipse((cx - r + 46, cy - r + 46, cx + r - 46, cy + r - 46), fill=T)
    # 꼬임 (사선 홈)
    for k in range(int(r / 9)):
        a = 2 * math.pi * k / int(r / 9)
        x0, y0 = cx + (r - 40) * math.cos(a), cy + (r - 40) * math.sin(a)
        x1, y1 = cx + (r + 40) * math.cos(a + 0.12), cy + (r + 40) * math.sin(a + 0.12)
        d.line((x0, y0, x1, y1), fill=T, width=9)
d.ellipse((cx - 60, cy - 60, cx + 60, cy + 60), fill=W)
# 늘어진 끝 + 매듭
pts = [(cx + 330, cy + 60), (cx + 380, cy + 220), (cx + 330, cy + 380), (cx + 260, cy + 470)]
for i in range(len(pts) - 1):
    d.line((pts[i], pts[i + 1]), fill=W, width=84)
d.ellipse((cx + 200, cy + 420, cx + 320, cy + 530), fill=W)
for k in range(4):
    d.line((cx + 210, cy + 440 + k * 22, cx + 310, cy + 430 + k * 22), fill=T, width=8)
save(im, "rope")

# ── 해류 (물결 세 줄 + 앞으로 화살)
im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
for row, yy in enumerate((330, 520, 710)):
    pts = []
    for i in range(60):
        x = 110 + i * 11.5
        pts.append((x, yy + 44 * math.sin(i * 0.33 + row)))
    d.line(pts, fill=W, width=70, joint="curve")
    xe, ye = pts[-1]
    d.polygon([(xe + 120, ye), (xe - 20, ye - 110), (xe - 20, ye + 110)], fill=W)
    for i in range(4, 56, 7):
        x, y = pts[i]
        d.line((x - 14, y - 22, x + 14, y + 22), fill=T, width=8)
save(im, "current")

# ── 도착 깃발 (깃대 + 체크 무늬 깃발 + 받침 돌)
im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
d.rectangle((250, 140, 300, 900), fill=W)
d.ellipse((235, 100, 315, 180), fill=W)
d.polygon([(160, 900), (390, 900), (360, 840), (190, 840)], fill=W)
fx0, fy0 = 300, 180
fw, fh = 560, 380
cells_x, cells_y = 6, 4
for j in range(cells_y):
    for i in range(cells_x):
        u0, u1 = i / cells_x, (i + 1) / cells_x
        v0, v1 = j / cells_y, (j + 1) / cells_y
        def P(u, v):
            return (fx0 + u * fw, fy0 + v * fh + 40 * math.sin(u * math.pi * 1.6))
        quad = [P(u0, v0), P(u1, v0), P(u1, v1), P(u0, v1)]
        if (i + j) % 2 == 0:
            d.polygon(quad, fill=W)
        else:
            d.line(quad + [quad[0]], fill=W, width=8)
save(im, "goal")
