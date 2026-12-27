# 해변 레이스 칸 문양 추가 (2026-12-28): banana(바나나 껍질) / bluff(눈치 게임: 옆을 힐끔 보는 두 눈)
#   흰 판화풍 · 투명 배경 · 256px (make_race_icons2.py 와 같은 그림체)
from PIL import Image, ImageDraw
import math, sys, os
S = 1024
W = (255, 255, 255, 255); T = (0, 0, 0, 0)
out = sys.argv[1]

def save(im, name):
    im.resize((256, 256), Image.LANCZOS).save(os.path.join(out, f"icon_{name}.png"))

def bez(a, b, c, n=26):
    return [((1-t)**2*a[0]+2*(1-t)*t*b[0]+t*t*c[0], (1-t)**2*a[1]+2*(1-t)*t*b[1]+t*t*c[1]) for t in [k/n for k in range(n+1)]]

# ── 바나나 껍질: 꼭지에서 사방으로 늘어진 껍질 네 갈래
im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
def flap(outer, inner, rib):
    p = bez(*outer) + bez(*inner)
    d.polygon(p, fill=W)
    d.line(p + [p[0]], fill=T, width=18, joint="curve")
    d.line(bez(*rib), fill=T, width=13, joint="curve")
# 양옆으로 활짝 벌어져 땅에 늘어진 두 갈래 (넓게)
flap(((540, 330), (150, 190), (40, 760)), ((40, 760), (300, 520), (470, 640)), ((470, 440), (240, 380), (110, 660)))
flap(((484, 330), (874, 190), (984, 760)), ((984, 760), (724, 520), (554, 640)), ((554, 440), (784, 380), (914, 660)))
# 앞으로 늘어진 두 갈래
flap(((520, 380), (270, 480), (250, 930)), ((250, 930), (440, 830), (520, 560)), ((490, 500), (370, 600), (310, 830)))
flap(((504, 380), (754, 480), (774, 930)), ((774, 930), (584, 830), (504, 560)), ((534, 500), (654, 600), (714, 830)))
# 꼭지
d.polygon([(432, 430), (592, 430), (566, 190), (470, 180)], fill=W)
d.line((450, 330, 580, 330), fill=T, width=14)
d.rounded_rectangle((456, 110, 580, 200), 20, fill=W)
save(im, "banana")

# ── 눈치 게임: 옆을 힐끔 보는 두 눈 + 눈썹
im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
for cx in (300, 724):
    d.ellipse((cx - 190, 390, cx + 190, 770), fill=W)
    d.ellipse((cx + 0, 478, cx + 178, 682), fill=T)          # 눈동자는 오른쪽으로 몰림
    d.ellipse((cx + 92, 520, cx + 146, 578), fill=W)          # 반짝임
    d.pieslice((cx - 200, 370, cx + 200, 790), 196, 344, fill=T)      # 게슴츠레한 눈꺼풀
    d.chord((cx - 190, 390, cx + 190, 770), 200, 340, fill=W)
    d.line((cx - 182, 508, cx + 182, 508), fill=T, width=20)
for pts in ([(130, 330), (300, 240), (480, 320)], [(560, 260), (740, 170), (900, 290)]):
    d.line(bez(*[(x, y) for x, y in pts]), fill=W, width=58, joint="curve")
    for x, y in (pts[0], pts[2]):
        d.ellipse((x - 29, y - 29, x + 29, y + 29), fill=W)
save(im, "bluff")
