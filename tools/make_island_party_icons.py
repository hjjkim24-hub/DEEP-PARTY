# 팜 쇼어(섬 파티 방식) 칸 문양 7종 — 흰 판화풍 · 투명 배경 · 256px
#   gate_tide 썰물 바위다리 / gate_cliff 갈매기 절벽 / gate_stairs 등대 계단 / duel 모래성 대결
#   gull 갈매기 택시 / storm 태풍 / undertow 이안류(뒤로)
from PIL import Image, ImageDraw
import math, os, sys
S = 1024
W = (255, 255, 255, 255); T = (0, 0, 0, 0)
out = sys.argv[1]

def new():
    im = Image.new("RGBA", (S, S), T)
    return im, ImageDraw.Draw(im)

def save(im, name):
    im.resize((256, 256), Image.LANCZOS).save(os.path.join(out, f"icon_{name}.png"))

def waves(d, y, amp=26, w=40, x0=90, x1=934):
    pts = [(x, y + amp * math.sin((x - x0) / 52.0)) for x in range(x0, x1, 8)]
    d.line(pts, fill=W, width=w, joint="curve")

# 썰물 바위다리: 둥근 돌 아치 + 아래 물결
im, d = new()
d.pieslice((170, 330, 854, 1014), 180, 360, fill=W)
d.pieslice((300, 470, 724, 894), 180, 360, fill=T)
d.rectangle((150, 640, 874, 700), fill=W)
for x in range(190, 840, 95):
    d.line((x, 560, x + 30, 470), fill=T, width=10)
d.rectangle((150, 640, 300, 900), fill=W)
d.rectangle((724, 640, 874, 900), fill=W)
waves(d, 820, 18, 34, 310, 714)
waves(d, 910, 18, 34, 90, 934)
save(im, "gate_tide")

# 갈매기 절벽: 층진 바위 절벽 + 갈매기 두 마리
im, d = new()
d.polygon([(120, 920), (120, 640), (300, 600), (330, 440), (520, 400), (560, 260), (760, 240), (820, 520), (900, 560), (900, 920)], fill=W)
for (a, b) in [((140, 700), (880, 700)), ((320, 520), (860, 520)), ((540, 330), (790, 330))]:
    d.line((a, b), fill=T, width=12)
for k in range(8):
    x = 170 + k * 95
    d.line((x, 920, x + 40, 720), fill=T, width=8)
def gull(cx, cy, s):
    d.arc((cx - s, cy - s * 0.6, cx, cy + s * 0.6), 200, 340, fill=W, width=int(s * 0.22))
    d.arc((cx, cy - s * 0.6, cx + s, cy + s * 0.6), 200, 340, fill=W, width=int(s * 0.22))
gull(250, 230, 150)
gull(420, 140, 90)
save(im, "gate_cliff")

# 등대 계단: 줄무늬 등대 + 계단
im, d = new()
bx, by, h = 560, 930, 760
for k in range(5):
    y0 = by - h * k / 5; y1 = by - h * (k + 1) / 5
    a = 150 - 60 * k / 5; b = 150 - 60 * (k + 1) / 5
    if k % 2 == 0:
        d.polygon([(bx - a, y0), (bx + a, y0), (bx + b, y1), (bx - b, y1)], fill=W)
    else:
        d.line([(bx - a, y0), (bx - b, y1)], fill=W, width=16)
        d.line([(bx + a, y0), (bx + b, y1)], fill=W, width=16)
d.rectangle((bx - 110, by - h - 120, bx + 110, by - h), fill=W)
d.rectangle((bx - 70, by - h - 100, bx + 70, by - h - 20), fill=T)
d.polygon([(bx - 130, by - h - 120), (bx + 130, by - h - 120), (bx, by - h - 220)], fill=W)
for k in range(6):
    d.rectangle((110 + k * 50, 930 - k * 60, 420, 930 - k * 60 + 50), fill=W)
for a in (-40, -10, 20):
    r = math.radians(a)
    d.line((bx, by - h - 60, bx - 420 * math.cos(r), by - h - 60 + 420 * math.sin(r)), fill=W, width=10)
save(im, "gate_stairs")

# 모래성 대결: 탑 셋 모래성 + 깃발
im, d = new()
d.rectangle((140, 600, 884, 920), fill=W)
for (x0, x1, top) in ((140, 330, 380), (410, 614, 250), (694, 884, 380)):
    d.rectangle((x0, top, x1, 620), fill=W)
    for k in range(4):
        cx = x0 + (x1 - x0) * (k + 0.5) / 4
        if k % 2 == 0:
            d.rectangle((cx - 22, top - 50, cx + 22, top), fill=W)
d.rectangle((462, 720, 562, 920), fill=T)
d.pieslice((462, 670, 562, 770), 180, 360, fill=T)
d.line((512, 250, 512, 90), fill=W, width=14)
d.polygon([(512, 90), (660, 130), (512, 170)], fill=W)
for y in range(660, 900, 60):
    d.line((160, y, 860, y + 10), fill=T, width=7)
save(im, "duel")

# 갈매기 택시: 크게 날개 편 갈매기
im, d = new()
cx, cy = 512, 520
d.ellipse((cx - 150, cy - 70, cx + 150, cy + 80), fill=W)
d.ellipse((cx + 110, cy - 120, cx + 240, cy + 10), fill=W)
d.polygon([(cx + 230, cy - 60), (cx + 340, cy - 40), (cx + 230, cy - 20)], fill=W)
d.ellipse((cx + 170, cy - 90, cx + 196, cy - 64), fill=T)
for s in (-1, 1):
    pts = [(cx - 40, cy - 30), (cx - 40 + s * 0, cy - 30)]
    d.polygon([(cx - 60, cy - 20), (cx - 380, cy - 300 if s < 0 else cy - 260), (cx - 300, cy - 120), (cx - 40, cy + 40)], fill=W) if s < 0 else \
        d.polygon([(cx + 20, cy - 20), (cx - 120, cy - 380), (cx - 30, cy - 330), (cx + 80, cy + 20)], fill=W)
d.polygon([(cx - 150, cy), (cx - 300, cy + 60), (cx - 150, cy + 60)], fill=W)
for k in range(5):
    d.line((cx - 330 + k * 50, cy - 260 + k * 45, cx - 250 + k * 50, cy - 200 + k * 45), fill=T, width=8)
d.line((cx - 30, cy + 80, cx - 50, cy + 170), fill=W, width=16)
d.line((cx + 40, cy + 80, cx + 30, cy + 170), fill=W, width=16)
save(im, "gull")

# 태풍: 소용돌이 나선
im, d = new()
cx, cy = 512, 512
for arm in range(3):
    pts = []
    for i in range(140):
        t = i / 139
        a = arm * 2 * math.pi / 3 + t * 3.6
        r = 40 + t * 400
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    for i in range(len(pts) - 1):
        w = int(20 + 60 * (i / 139))
        d.line([pts[i], pts[i + 1]], fill=W, width=w)
d.ellipse((cx - 70, cy - 70, cx + 70, cy + 70), fill=T)
d.ellipse((cx - 30, cy - 30, cx + 30, cy + 30), fill=W)
save(im, "storm")

# 이안류: 뒤로 끌려가는 물결 화살 (해류 문양을 거꾸로)
im, d = new()
for row, yy in enumerate((330, 520, 710)):
    pts = [(914 - i * 11.5, yy + 44 * math.sin(i * 0.33 + row)) for i in range(60)]
    d.line(pts, fill=W, width=70, joint="curve")
    xe, ye = pts[-1]
    d.polygon([(xe - 120, ye), (xe + 20, ye - 110), (xe + 20, ye + 110)], fill=W)
save(im, "undertow")
