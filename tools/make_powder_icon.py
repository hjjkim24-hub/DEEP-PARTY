# 화약고 칸 문양: 다른 칸 문양처럼 흰 판화풍 실루엣 (투명 배경)
from PIL import Image, ImageDraw
import math, sys
S = 1024
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
W = (255, 255, 255, 255)
T = (0, 0, 0, 0)
cx, top, bot = 500, 330, 900
def half_w(y):
    # 불룩한 통 옆모습: 가운데가 가장 넓음
    t = (y - top) / (bot - top)
    return 175 + 55 * math.sin(t * math.pi)
# 통 몸통
pts = [(cx - half_w(y), y) for y in range(top, bot + 1, 4)] + [(cx + half_w(y), y) for y in range(bot, top - 1, -4)]
d.polygon(pts, fill=W)
# 위 · 아래 뚜껑 타원 테
d.ellipse((cx - 175, top - 42, cx + 175, top + 42), fill=W)
d.ellipse((cx - 150, top - 26, cx + 150, top + 26), fill=T)
d.ellipse((cx - 136, top - 18, cx + 136, top + 18), fill=W)
# 판자 결 (투명 선으로 새김)
for k in range(-3, 4):
    if k == 0:
        continue
    line = []
    for y in range(top + 40, bot - 10, 6):
        hw = half_w(y)
        line.append((cx + hw * k / 4.0 * 0.95, y))
    d.line(line, fill=T, width=9)
# 쇠테 3줄: 테 바로 위아래를 투명하게 파서 도드라지게
for yy in (top + 95, (top + bot) // 2, bot - 85):
    hw = half_w(yy) + 6
    d.rectangle((cx - hw, yy - 30, cx + hw, yy - 22), fill=T)
    d.rectangle((cx - hw, yy - 22, cx + hw, yy + 22), fill=W)
    d.rectangle((cx - hw, yy + 22, cx + hw, yy + 30), fill=T)
    for rx in range(int(cx - hw + 40), int(cx + hw - 20), 70):
        d.ellipse((rx - 7, yy - 7, rx + 7, yy + 7), fill=T)
# 가운데 해골 표식 (투명으로 파냄)
my = (top + bot) // 2 + 2
d.rectangle((cx - 110, my - 22, cx + 110, my + 22), fill=W)
d.ellipse((cx - 58, my - 120, cx + 58, my - 20), fill=T)
d.ellipse((cx - 36, my - 88, cx - 10, my - 62), fill=W)
d.ellipse((cx + 10, my - 88, cx + 36, my - 62), fill=W)
d.rectangle((cx - 30, my - 40, cx + 30, my - 20), fill=T)
# 심지 (위 뚜껑 가운데에서 구불구불 위로)
fuse = []
for i in range(0, 41):
    t = i / 40.0
    fuse.append((cx + 30 + 70 * t + 22 * math.sin(t * 9.0), top - 10 - 210 * t))
d.line(fuse, fill=W, width=22, joint="curve")
# 불꽃: 별 모양 + 튀는 불티
fx, fy = fuse[-1]
star = []
for i in range(16):
    a = i * math.pi / 8
    r = 95 if i % 2 == 0 else 38
    star.append((fx + r * math.cos(a), fy + r * math.sin(a)))
d.polygon(star, fill=W)
d.ellipse((fx - 26, fy - 26, fx + 26, fy + 26), fill=T)
d.ellipse((fx - 14, fy - 14, fx + 14, fy + 14), fill=W)
for (ox, oy, r) in [(-130, -40, 14), (120, -90, 11), (150, 40, 13), (-90, -130, 10), (60, -150, 9)]:
    d.ellipse((fx + ox - r, fy + oy - r, fx + ox + r, fy + oy + r), fill=W)
im = im.resize((256, 256), Image.LANCZOS)
im.save(sys.argv[1])
