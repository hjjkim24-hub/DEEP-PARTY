# 석상 칸 문양 2종 (흰 판화풍 · 투명 배경 · 256px): 돌 석상 얼굴 + 화살 (앞으로 ▲▲ / 뒤로 ▼▼)
from PIL import Image, ImageDraw
import sys, os
S = 1024
W = (255, 255, 255, 255); T = (0, 0, 0, 0)
out = sys.argv[1]

def statue(d, cx, top):
    # 긴 얼굴 석상: 넓은 이마 · 툭 튀어나온 눈썹 · 긴 코 · 다문 입 · 어깨 받침
    d.polygon([(cx - 150, top + 40), (cx + 150, top + 40), (cx + 175, top + 560), (cx - 175, top + 560)], fill=W)   # 얼굴
    d.rectangle((cx - 175, top, cx + 175, top + 70), fill=W)                                                        # 정수리 띠
    d.rectangle((cx - 250, top + 560, cx + 250, top + 680), fill=W)                                                 # 받침
    d.rectangle((cx - 165, top + 190, cx + 165, top + 225), fill=T)                                                 # 눈썹 아래 그늘
    d.ellipse((cx - 120, top + 235, cx - 40, top + 290), fill=T)                                                     # 눈
    d.ellipse((cx + 40, top + 235, cx + 120, top + 290), fill=T)
    d.polygon([(cx - 22, top + 230), (cx + 22, top + 230), (cx + 55, top + 410), (cx - 55, top + 410)], fill=T)      # 코 그늘
    d.polygon([(cx - 8, top + 240), (cx + 8, top + 240), (cx + 35, top + 395), (cx - 35, top + 395)], fill=W)        # 콧날
    d.rectangle((cx - 85, top + 455, cx + 85, top + 478), fill=T)                                                    # 입
    for k in range(3):
        d.line((cx - 140, top + 610 + k * 22, cx + 140, top + 610 + k * 22), fill=T, width=8)                          # 받침 결

def arrows(d, x, up):
    for k in range(2):
        y = 300 + k * 170
        if up:
            d.polygon([(x, y - 90), (x + 95, y + 40), (x + 50, y + 40), (x, y - 25), (x - 50, y + 40), (x - 95, y + 40)], fill=W)
        else:
            y += 40
            d.polygon([(x, y + 90), (x + 95, y - 40), (x + 50, y - 40), (x, y + 25), (x - 50, y - 40), (x - 95, y - 40)], fill=W)

for name, up in (("statue_blue", True), ("statue_red", False)):
    im = Image.new("RGBA", (S, S), T); d = ImageDraw.Draw(im)
    statue(d, 420, 150)
    arrows(d, 815, up)
    im.resize((256, 256), Image.LANCZOS).save(os.path.join(out, f"icon_{name}.png"))
print("ok")
