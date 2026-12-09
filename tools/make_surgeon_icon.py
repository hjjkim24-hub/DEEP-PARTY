# 선의실 칸 문양: 약병 + 붕대 두루마리 (흰 판화풍, 투명 배경)
from PIL import Image, ImageDraw
import math, sys
S = 1024
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
W = (255, 255, 255, 255); T = (0, 0, 0, 0)
# 약병 몸통 (둥근 어깨)
cx = 430
d.rounded_rectangle((cx - 190, 420, cx + 190, 900), radius=80, fill=W)
d.ellipse((cx - 190, 330, cx + 190, 560), fill=W)
# 병목 + 코르크
d.rectangle((cx - 70, 230, cx + 70, 380), fill=W)
d.rectangle((cx - 90, 210, cx + 90, 250), fill=W)
d.rounded_rectangle((cx - 60, 120, cx + 60, 215), radius=18, fill=W)
for y in range(140, 210, 22):
    d.line((cx - 50, y, cx + 50, y + 8), fill=T, width=6)
# 꼰 끈 (병목)
for k in range(6):
    x = cx - 66 + k * 26
    d.line((x, 262, x + 22, 300), fill=T, width=7)
# 라벨 (투명 테 + 하트)
d.rounded_rectangle((cx - 140, 540, cx + 140, 800), radius=26, fill=T)
d.rounded_rectangle((cx - 122, 558, cx + 122, 782), radius=20, fill=W)
d.rounded_rectangle((cx - 108, 572, cx + 108, 768), radius=16, fill=T)
# 하트 (라벨 안)
hx, hy, r = cx, 650, 46
d.ellipse((hx - 2 * r + 8, hy - r, hx + 8, hy + r), fill=W)
d.ellipse((hx - 8, hy - r, hx + 2 * r - 8, hy + r), fill=W)
d.polygon([(hx - 2 * r + 12, hy + 14), (hx + 2 * r - 12, hy + 14), (hx, hy + 2 * r + 16)], fill=W)
# 병 유리 반짝임 (새긴 선)
d.arc((cx - 160, 380, cx + 40, 640), 190, 250, fill=T, width=14)
d.line((cx + 150, 470, cx + 150, 520), fill=T, width=12)
# 붕대 두루마리 (오른쪽 아래)
bx, by = 730, 760
d.ellipse((bx - 130, by - 130, bx + 130, by + 130), fill=W)
for rr in (100, 70, 40):
    d.arc((bx - rr, by - rr, bx + rr, by + rr), 0, 360, fill=T, width=9)
d.ellipse((bx - 16, by - 16, bx + 16, by + 16), fill=T)
# 풀린 붕대 꼬리 (위로 흘러감)
tail = []
for i in range(40):
    t = i / 39
    tail.append((bx + 120 - 10 * t + 40 * math.sin(t * 5), by - 40 - 380 * t))
for i in range(len(tail) - 1):
    x0, y0 = tail[i]; x1, y1 = tail[i + 1]
    d.polygon([(x0 - 34, y0), (x0 + 34, y0), (x1 + 34, y1), (x1 - 34, y1)], fill=W)
for i in range(3, len(tail) - 2, 5):
    x0, y0 = tail[i]
    d.line((x0 - 26, y0, x0 + 26, y0 - 10), fill=T, width=6)
im = im.resize((256, 256), Image.LANCZOS)
im.save(sys.argv[1])
