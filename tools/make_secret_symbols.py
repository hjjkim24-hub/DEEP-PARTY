# 몰래 고르기 카드 문양 (2026-12-28): 양피지 위에 먹으로 찍은 판화 느낌
#   ball(대포알=바위) · blade(엇갈린 칼=가위) · sail(돛=보) · share(저울=나누기) · grab(돈자루+갈고리=독차지)
#   + 같은 문양으로 칸 그림 icon_rps / icon_pact (흰 판화)
import cairocffi as cairo, math, sys
S = 512
INK = (0.17, 0.10, 0.055)

def new():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S); c = cairo.Context(s)
    c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
    return s, c

class Pen:
    """col: 선·채움 색, 비움(cut)은 투명하게 파냄"""
    def __init__(self, c, col): self.c = c; self.col = col
    def fill(self):  self.c.set_source_rgb(*self.col); self.c.fill()
    def line(self, w): self.c.set_source_rgb(*self.col); self.c.set_line_width(w); self.c.stroke()
    def cut(self, w=None):
        self.c.save(); self.c.set_operator(cairo.OPERATOR_CLEAR)
        if w is None: self.c.fill()
        else: self.c.set_line_width(w); self.c.stroke()
        self.c.restore()

def ball(p, cx, cy, r):
    c = p.c
    c.arc(cx, cy, r + 5, 0, 7); p.cut()
    c.arc(cx, cy, r, 0, 7); p.fill()
    # 빛 받는 쪽: 결을 따라 파낸 줄
    for k, (rr, a0, a1, w) in enumerate([(0.80, 3.35, 4.75, 9), (0.62, 3.45, 4.65, 8), (0.44, 3.6, 4.5, 7)]):
        c.new_path(); c.arc(cx, cy, r * rr, a0, a1); p.cut(w * r / 110)
    c.new_path(); c.arc(cx - r * 0.2, cy - r * 0.25, r * 0.07, 0, 7); p.cut()
    c.new_path(); c.arc(cx, cy, r * 0.84, 0.25, 1.25); p.cut(5 * r / 110)

def cannonballs(p):
    ball(p, 158, 344, 108); ball(p, 354, 344, 108); ball(p, 256, 176, 108)
    p.c.new_path(); p.c.move_to(40, 466); p.c.line_to(472, 466); p.line(9)
    for x in (90, 200, 330, 430):
        p.c.move_to(x, 482); p.c.line_to(x + 34, 482); p.line(6)

def cutlass(p, flip):
    c = p.c; c.save()
    if flip: c.translate(S, 0); c.scale(-1, 1)
    c.translate(256, 256); c.rotate(math.radians(43)); c.translate(-256, -256)
    # 날 (위로 휜 외날)
    def blade():
        c.new_path(); c.move_to(238, 356); c.line_to(276, 356)
        c.curve_to(292, 250, 290, 120, 226, 6)
        c.curve_to(238, 110, 240, 240, 238, 356); c.close_path()
    blade(); p.cut(22); blade(); p.fill()
    c.new_path(); c.move_to(264, 336); c.curve_to(276, 240, 274, 150, 246, 72); p.cut(6)
    # 손막이 · 자루
    def guard():
        c.new_path(); c.move_to(196, 356); c.line_to(314, 356); c.line_to(314, 378); c.line_to(196, 378); c.close_path()
    guard(); p.cut(16); guard(); p.fill()
    c.new_path(); c.move_to(306, 372); c.curve_to(356, 402, 346, 462, 272, 476); p.cut(28)
    c.new_path(); c.move_to(306, 372); c.curve_to(356, 402, 346, 462, 272, 476); p.line(16)
    c.new_path(); c.rectangle(240, 380, 34, 88); p.fill()
    for y in (398, 416, 434, 452):
        c.move_to(240, y); c.line_to(274, y - 8); p.cut(5)
    c.new_path(); c.arc(257, 480, 20, 0, 7); p.fill()
    c.restore()

def sail(p):
    c = p.c
    c.new_path(); c.rectangle(248, 20, 16, 380); p.fill()
    # 꼭대기 깃발
    c.new_path(); c.move_to(262, 22); c.curve_to(300, 8, 320, 44, 366, 28); c.curve_to(326, 58, 300, 40, 262, 62); c.close_path(); p.fill()
    def body():
        c.new_path(); c.move_to(118, 104); c.line_to(394, 104)
        c.curve_to(416, 190, 432, 270, 446, 338)
        c.curve_to(330, 300, 182, 300, 66, 338)
        c.curve_to(80, 270, 96, 190, 118, 104); c.close_path()
    body(); p.cut(18); body(); p.cut()
    # 줄무늬 돛폭 (하나 걸러 칠함)
    c.save(); body(); c.clip()
    top = [118 + 276 * k / 7 for k in range(8)]; bot = [66 + 380 * k / 7 for k in range(8)]
    for k in (0, 2, 4, 6):
        c.new_path(); c.move_to(top[k], 100); c.line_to(top[k + 1], 100)
        c.curve_to(top[k + 1] + (top[k + 1] - 256) * .12, 200, bot[k + 1], 280, bot[k + 1], 345)
        c.line_to(bot[k], 345); c.curve_to(bot[k], 280, top[k] + (top[k] - 256) * .12, 200, top[k], 100); c.close_path(); p.fill()
    c.restore()
    body(); p.line(11)
    # 활대
    c.new_path(); c.move_to(92, 92); c.line_to(420, 92); p.cut(30)
    c.new_path(); c.move_to(92, 92); c.line_to(420, 92); p.line(18)
    # 뱃몸
    c.new_path(); c.move_to(70, 392); c.curve_to(170, 416, 342, 416, 442, 392); c.curve_to(420, 452, 384, 474, 340, 474); c.line_to(172, 474); c.curve_to(128, 474, 92, 452, 70, 392); c.close_path(); p.fill()
    c.new_path(); c.move_to(102, 424); c.curve_to(190, 440, 322, 440, 410, 424); p.cut(6)
    for a, b in ((66, 338, 92, 396), (446, 338, 420, 396)) and (((66, 338), (92, 398)), ((446, 338), (420, 398))):
        c.new_path(); c.move_to(*a); c.line_to(*b); p.line(6)
    # 물결
    for x in (60, 190, 320):
        c.new_path(); c.move_to(x, 496); c.curve_to(x + 30, 484, x + 56, 506, x + 90, 494); p.line(7)

def coin(p, cx, cy, rx, ry=None):
    c = p.c; ry = ry or rx * 0.36
    def ell(kx, ky, dy=0):
        c.new_path(); c.save(); c.translate(cx, cy + dy); c.scale(rx * kx, ry * ky); c.arc(0, 0, 1, 0, 7); c.restore()
    ell(1.08, 1.25, 6); p.cut(); ell(1, 1, 8); p.fill(); ell(1, 1); p.cut(7); ell(1, 1); p.fill()
    ell(0.72, 0.68); p.cut(4)

def scale(p):
    c = p.c
    c.new_path(); c.rectangle(248, 70, 16, 360); p.fill()
    c.new_path(); c.move_to(150, 470); c.line_to(362, 470); c.line_to(330, 436); c.line_to(286, 420); c.line_to(226, 420); c.line_to(182, 436); c.close_path(); p.fill()
    c.move_to(176, 452); c.line_to(336, 452); p.cut(6)
    c.new_path(); c.arc(256, 62, 26, 0, 7); p.fill(); c.new_path(); c.arc(256, 62, 11, 0, 7); p.cut()
    c.new_path(); c.move_to(76, 118); c.curve_to(150, 92, 200, 120, 256, 112); c.curve_to(312, 120, 362, 92, 436, 118); p.line(17)
    for x in (92, 420):
        c.new_path(); c.arc(x, 118, 13, 0, 7); p.fill()
        for dx in (-66, 66):
            c.new_path(); c.move_to(x, 122); c.line_to(x + dx, 300); p.line(6)
        c.new_path(); c.move_to(x - 84, 302); c.line_to(x + 84, 302); c.curve_to(x + 66, 372, x - 66, 372, x - 84, 302); c.close_path(); p.fill()
        c.new_path(); c.move_to(x - 58, 324); c.curve_to(x - 30, 344, x + 30, 344, x + 58, 324); p.cut(6)
        for k in range(3): coin(p, x, 288 - k * 20, 40)

def sack(p):
    c = p.c
    c.save(); c.translate(30, 52); c.scale(0.9, 0.9)
    def bag():
        c.new_path(); c.move_to(206, 216)
        c.curve_to(96, 262, 52, 372, 92, 440); c.curve_to(120, 486, 372, 486, 400, 440)
        c.curve_to(440, 372, 396, 262, 288, 216); c.close_path()
    bag(); p.fill()
    # 자루 입
    c.new_path(); c.move_to(212, 200); c.curve_to(176, 158, 168, 140, 178, 126); c.curve_to(206, 142, 222, 122, 248, 134)
    c.curve_to(270, 120, 292, 142, 318, 126); c.curve_to(326, 142, 316, 160, 282, 200); c.close_path(); p.fill()
    c.new_path(); c.move_to(200, 208); c.line_to(294, 208); p.cut(12)
    # 주름 · 동전 문양
    for q in (((190, 246), (130, 300, 112, 350, 120, 404)), ((304, 246), (366, 300, 382, 350, 374, 404))):
        c.new_path(); c.move_to(*q[0]); c.curve_to(*q[1]); p.cut(7)
    c.new_path(); c.arc(247, 354, 66, 0, 7); p.cut(9)
    c.new_path(); c.arc(247, 354, 48, 0, 7); p.cut(4)
    c.new_path(); c.arc(247, 330, 9, 0, 7); p.cut(6)          # 닻
    c.new_path(); c.move_to(247, 340); c.line_to(247, 386); p.cut(8)
    c.new_path(); c.arc(247, 360, 27, 0.35, math.pi - 0.35); p.cut(8)
    # 갈고리: 오른쪽 위에서 자루 목을 낚아챔
    def hook():
        c.new_path(); c.move_to(418, 60); c.curve_to(400, 128, 372, 150, 344, 176); c.curve_to(306, 214, 330, 262, 372, 248); c.curve_to(392, 240, 398, 222, 396, 206)
    hook(); p.cut(44); hook(); p.line(24)
    c.save(); c.translate(430, 44); c.rotate(math.radians(16))
    c.new_path(); c.move_to(-46, -60); c.line_to(46, -60); c.line_to(34, 34); c.line_to(-34, 34); c.close_path(); p.cut(16)
    c.new_path(); c.move_to(-46, -60); c.line_to(46, -60); c.line_to(34, 34); c.line_to(-34, 34); c.close_path(); p.fill()
    for y in (-26, 8):
        c.new_path(); c.move_to(-42, y); c.line_to(42, y); p.cut(6)
    c.restore()

def blades(p): cutlass(p, False); cutlass(p, True)

ui, tiles = sys.argv[1], sys.argv[2]
for name, fn in (("ball", cannonballs), ("blade", blades), ("sail", sail), ("share", scale), ("grab", sack)):
    s, c = new(); fn(Pen(c, INK)); s.write_to_png(f"{ui}/{name}.png")

def tile(name, parts):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 256, 256); c = cairo.Context(s)
    for fn, x, y, k in parts:
        s2, c2 = new(); fn(Pen(c2, (1, 1, 1)))
        c.save(); c.translate(x, y); c.scale(k, k); c.set_source_surface(s2); c.get_source().set_filter(cairo.FILTER_BEST); c.paint(); c.restore()
    s.write_to_png(f"{tiles}/icon_{name}.png")
tile("rps", [(cannonballs, 76, 8, 0.205), (blades, 12, 128, 0.225), (sail, 132, 132, 0.215)])
tile("pact", [(sack, 26, 20, 0.415)])
# 작게 쓰는 카드라 미리 줄여 둠 (큰 그림을 그대로 줄여 그리면 자글거림)
from PIL import Image
for name in ("ball", "blade", "sail", "share", "grab"):
    f = f"{ui}/{name}.png"; Image.open(f).resize((256, 256), Image.LANCZOS).save(f)
for src, dst in (("chance_front", "front"), ("chance_back", "back")):
    Image.open(f"{ui}/../{src}.png").convert("RGBA").resize((300, 435), Image.LANCZOS).save(f"{ui}/{dst}.png")
