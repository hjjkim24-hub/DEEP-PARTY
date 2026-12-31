# 감정 표현 그림 (2026-12-31): 양피지 메달 + 놋쇠 테 위에 먹으로 그린 해적 표정 14가지
#   쓰는 법: python3 tools/make_emote_icons.py            → textures/ui/emotes/<id>.png
import cairocffi as cairo, math, os, random
import numpy as np
from PIL import Image, ImageFilter
S = 512; OUT = 256
INK = (0.17, 0.10, 0.055)
RED = (0.72, 0.20, 0.17); BLUE = (0.27, 0.55, 0.68); GOLD = (0.86, 0.64, 0.24); GREEN = (0.25, 0.47, 0.36)
CREAM = (0.98, 0.94, 0.84)
C = S / 2
DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "textures", "ui", "emotes")

def surf():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S); c = cairo.Context(s)
    c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
    return s, c

def img(s):
    a = np.frombuffer(s.get_data(), np.uint8).reshape(S, S, 4)[:, :, [2, 1, 0, 3]].astype(np.float32)
    al = np.maximum(a[:, :, 3:4], 1)
    a[:, :, :3] = np.minimum(255, a[:, :, :3] * 255 / al)
    return Image.fromarray(a.astype(np.uint8), "RGBA")

# ── 메달 바탕 ──
def base():
    s, c = surf()
    # 테 그림자
    for k in range(10):
        c.arc(C, C + 6, 232 + k * 1.6, 0, 7); c.set_source_rgba(0, 0, 0, 0.05); c.fill()
    g = cairo.LinearGradient(80, 40, 420, 480)
    for o, col in ((0, (0.98, 0.86, 0.56)), (0.35, (0.80, 0.62, 0.30)), (0.6, (0.55, 0.39, 0.16)), (1, (0.86, 0.68, 0.36))):
        g.add_color_stop_rgb(o, *col)
    c.arc(C, C, 234, 0, 7); c.set_source(g); c.fill()
    c.arc(C, C, 233, 0, 7); c.set_source_rgb(0.2, 0.13, 0.05); c.set_line_width(3); c.stroke()
    g2 = cairo.LinearGradient(420, 480, 80, 40)
    g2.add_color_stop_rgb(0, 0.98, 0.86, 0.56); g2.add_color_stop_rgb(0.5, 0.6, 0.43, 0.18); g2.add_color_stop_rgb(1, 0.42, 0.29, 0.11)
    c.arc(C, C, 210, 0, 7); c.set_source(g2); c.set_line_width(7); c.stroke()
    p = cairo.RadialGradient(C - 40, C - 50, 20, C, C, 210)
    p.add_color_stop_rgb(0, 0.965, 0.905, 0.765); p.add_color_stop_rgb(0.7, 0.90, 0.80, 0.62); p.add_color_stop_rgb(1, 0.70, 0.55, 0.36)
    c.arc(C, C, 207, 0, 7); c.set_source(p); c.fill()
    im = img(s)
    # 종이결
    rng = np.random.default_rng(5)
    n = np.zeros((S, S), np.float32)
    for sc, amp in ((4, 0.4), (16, 0.7), (64, 1.0)):
        m = Image.fromarray((rng.random((S // sc + 2, S // sc + 2)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)
        n += (np.asarray(m, np.float32) / 255 - 0.5) * amp
    a = np.asarray(im).astype(np.float32)
    yy, xx = np.mgrid[0:S, 0:S]; mask = ((xx - C) ** 2 + (yy - C) ** 2 < 206 ** 2)[..., None]
    a[:, :, :3] = np.clip(a[:, :, :3] * (1 + 0.09 * n[..., None] * mask), 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")

# ── 먹 붓 ──
class P:
    def __init__(s, c): s.c = c
    def ink(s, w=None, col=INK):
        s.c.set_source_rgb(*col)
        if w is None: s.c.fill()
        else: s.c.set_line_width(w); s.c.stroke()
    def circ(s, x, y, r): s.c.new_path(); s.c.arc(x, y, r, 0, 7)
    def ell(s, x, y, rx, ry, rot=0):
        c = s.c; c.new_path(); c.save(); c.translate(x, y); c.rotate(rot); c.scale(rx, ry); c.arc(0, 0, 1, 0, 7); c.restore()
    def arc(s, x, y, r, a, b, w, col=INK, sy=1.0):
        c = s.c; c.new_path(); c.save(); c.translate(x, y); c.scale(1, sy); c.arc(0, 0, r, math.radians(a), math.radians(b)); c.restore(); s.ink(w, col)
    def line(s, pts, w, col=INK):
        s.c.new_path(); s.c.move_to(*pts[0])
        for q in pts[1:]: s.c.line_to(*q)
        s.ink(w, col)
    def stroke(s, a, b, m, w0, w1, col=INK):
        """붓 자국: 가운데가 굵고 끝이 가는 획"""
        n = 26; L = []; R = []
        for i in range(n + 1):
            t = i / n; x = (1 - t) ** 2 * a[0] + 2 * t * (1 - t) * m[0] + t * t * b[0]; y = (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * m[1] + t * t * b[1]
            dx = 2 * (1 - t) * (m[0] - a[0]) + 2 * t * (b[0] - m[0]); dy = 2 * (1 - t) * (m[1] - a[1]) + 2 * t * (b[1] - m[1]); d = math.hypot(dx, dy) or 1
            w = (w1 + (w0 - w1) * math.sin(math.pi * t)) / 2
            L.append((x - dy / d * w, y + dx / d * w)); R.append((x + dy / d * w, y - dx / d * w))
        s.c.new_path(); s.c.move_to(*L[0])
        for q in L[1:] + R[::-1]: s.c.line_to(*q)
        s.c.close_path(); s.ink(None, col)

def drop(p, x, y, r, col=BLUE):
    c = p.c
    def path():
        c.new_path(); c.move_to(x, y - r * 1.9); c.curve_to(x + r * 0.4, y - r, x + r, y - r * 0.4, x + r, y + r * 0.15)
        c.arc(x, y + r * 0.15, r, 0, math.pi); c.curve_to(x - r, y - r * 0.4, x - r * 0.4, y - r, x, y - r * 1.9); c.close_path()
    path(); p.ink(None, col); path(); p.ink(5)
    p.arc(x - r * 0.1, y + r * 0.1, r * 0.55, 100, 170, 5, CREAM)

def eye(p, x, y, r=19): p.circ(x, y, r); p.ink(); p.circ(x - r * 0.3, y - r * 0.35, r * 0.32); p.ink(None, CREAM)

def mouth_open(p, x, y, w, h, tongue=True):
    c = p.c
    def path():
        c.new_path(); c.move_to(x - w, y); c.curve_to(x - w * 0.5, y + h * 0.16, x + w * 0.5, y + h * 0.16, x + w, y)
        c.curve_to(x + w * 0.96, y + h * 1.0, x + w * 0.5, y + h * 1.25, x, y + h * 1.25)
        c.curve_to(x - w * 0.5, y + h * 1.25, x - w * 0.96, y + h * 1.0, x - w, y); c.close_path()
    path(); p.ink()
    c.save(); path(); c.clip()
    if tongue: p.ell(x, y + h * 1.12, w * 0.62, h * 0.42); p.ink(None, RED)
    c.new_path(); c.move_to(x - w, y - 6); c.curve_to(x - w * 0.5, y + h * 0.16, x + w * 0.5, y + h * 0.16, x + w, y - 6)
    c.line_to(x + w * 0.8, y + h * 0.34); c.curve_to(x + w * 0.4, y + h * 0.44, x - w * 0.4, y + h * 0.44, x - w * 0.8, y + h * 0.34); c.close_path(); p.ink(None, CREAM)
    c.restore(); path(); p.ink(9)

def spiral(p, x, y, r, turns, w, flip=1, col=INK):
    c = p.c; c.new_path()
    for i in range(121):
        t = i / 120; a = flip * t * turns * 2 * math.pi - 0.6; q = r * (0.08 + 0.92 * t)
        (c.move_to if i == 0 else c.line_to)(x + math.cos(a) * q, y + math.sin(a) * q)
    p.ink(w, col)

def note(p, x, y, k=1.0, rot=-0.15, col=INK):
    c = p.c; c.save(); c.translate(x, y); c.rotate(rot); c.scale(k, k)
    p.ell(0, 0, 21, 15, -0.35); p.ink(None, col); p.line([(18, -4), (18, -78)], 8, col)
    p.stroke((18, -80), (46, -30), (52, -62), 15, 5, col); c.restore()

def coin(p, x, y, r, sq=1.0):
    p.ell(x, y, r * sq, r); p.ink(None, GOLD); p.ell(x, y, r * sq, r); p.ink(7)
    p.ell(x, y, r * sq * 0.68, r * 0.68); p.ink(4)

# ── 표정 ──
def wave(p):
    p.stroke((150, 196), (214, 196), (182, 160), 17, 8); eye(p, 300, 192)
    mouth_open(p, 226, 246, 74, 66)
    c = p.c; c.save(); c.translate(362, 300); c.rotate(0.28)       # 흔드는 손
    def hand():
        c.new_path(); c.move_to(-34, 62); c.line_to(-38, 8); c.curve_to(-74, -14, -78, -32, -58, -36); c.curve_to(-46, -36, -40, -20, -30, -16)
        c.line_to(-32, -74); c.curve_to(-30, -90, -12, -90, -10, -74); c.line_to(-8, -92); c.curve_to(-4, -106, 12, -104, 14, -90)
        c.line_to(16, -78); c.curve_to(22, -90, 36, -86, 36, -72); c.line_to(36, -54); c.curve_to(44, -62, 56, -56, 54, -42); c.line_to(44, 30); c.line_to(38, 62); c.close_path()
    hand(); p.ink(None, CREAM); hand(); p.ink(9)
    p.line([(-10, -72), (-8, -34)], 6); p.line([(15, -76), (14, -34)], 6); p.line([(36, -56), (33, -28)], 6)
    p.line([(-36, 72), (40, 72)], 13, RED); c.restore()
    p.stroke((420, 178), (440, 226), (440, 196), 10, 4); p.stroke((300, 392), (330, 420), (308, 412), 10, 4)

def laugh(p):
    for sx in (-1, 1):
        x = 256 + sx * 78
        p.stroke((x - 40, 206), (x, 170), (x - 22, 178), 18, 9); p.stroke((x, 170), (x + 40, 206), (x + 22, 178), 18, 9)
        drop(p, 256 + sx * 146, 232, 21)
    mouth_open(p, 256, 240, 104, 100)

def cry(p):
    c = p.c
    for sx in (-1, 1):
        x = 256 + sx * 80
        def stream():
            c.new_path(); c.move_to(x - 26, 208); c.curve_to(x - 32, 280, x - 30 + sx * 8, 330, x - 30 + sx * 10, 392); c.line_to(x + 30 + sx * 10, 392)
            c.curve_to(x + 30 + sx * 8, 330, x + 30, 280, x + 26, 208); c.close_path()
        stream(); p.ink(None, BLUE); stream(); p.ink(7)
        p.stroke((x - 4 + sx * 2, 236), (x + sx * 8, 372), (x + 2, 300), 8, 4, CREAM)
        p.stroke((x - 44, 196 + sx * 0), (x + 44, 196), (x, 226), 18, 9)
        p.stroke((x - sx * 46, 136), (x + sx * 40, 166), (x - sx * 4, 136), 15, 7)
    c.new_path(); c.move_to(192, 336)
    for i in range(1, 9): c.curve_to(192 + i * 16 - 11, 336 + (16 if i % 2 else -16), 192 + i * 16 - 5, 336 + (16 if i % 2 else -16), 192 + i * 16, 336)
    p.ink(15)

def angry(p):
    for sx in (-1, 1):
        x = 256 + sx * 80
        p.stroke((x + sx * 58, 146), (x - sx * 40, 200), (x + sx * 8, 158), 27, 13); eye(p, x + sx * 2, 226, 18)
    c = p.c
    def m(): 
        c.new_path(); c.move_to(176, 300); c.curve_to(200, 276, 312, 276, 336, 300); c.curve_to(346, 330, 340, 352, 324, 360); c.curve_to(290, 348, 222, 348, 188, 360); c.curve_to(172, 352, 166, 330, 176, 300); c.close_path()
    m(); p.ink(None, CREAM); m(); p.ink(11); p.line([(174, 322), (338, 322)], 7)
    for x in (212, 240, 272, 300): p.line([(x, 286), (x, 352)], 6)
    for (x, y, r) in ((352, 112, 0.2),):      # 불끈
        c.save(); c.translate(x, y); c.rotate(r)
        for k in range(4):
            c.save(); c.rotate(k * math.pi / 2); p.stroke((9, -40), (40, -9), (10, -10), 13, 7, RED); c.restore()
        c.restore()
    for sx in (-1, 1):       # 콧김
        x = 256 + sx * 150
        p.arc(x, 262, 17, 0, 360, 7); p.arc(x + sx * 24, 244, 13, 0, 360, 6)

def tease(p):
    p.stroke((140, 200), (216, 190), (180, 158), 19, 9)          # 윙크
    p.stroke((288, 146), (372, 150), (332, 118), 15, 7); eye(p, 332, 196, 24)
    p.stroke((158, 262), (354, 262), (256, 318), 16, 9)
    c = p.c
    def t(): c.new_path(); c.move_to(226, 286); c.curve_to(222, 360, 232, 392, 262, 392); c.curve_to(294, 392, 302, 356, 296, 282); c.curve_to(272, 292, 250, 292, 226, 286); c.close_path()
    t(); p.ink(None, RED); t(); p.ink(9); p.line([(261, 300), (262, 352)], 6)

def dance(p):
    for sx in (-1, 1): p.stroke((256 + sx * 78 - 38, 222), (256 + sx * 78 + 38, 222), (256 + sx * 78, 176), 19, 9)
    p.stroke((186, 290), (326, 290), (256, 372), 20, 9)
    p.ell(138, 270, 26, 15); p.ink(None, (0.80, 0.42, 0.34)); p.ell(374, 270, 26, 15); p.ink(None, (0.80, 0.42, 0.34))
    note(p, 126, 164, 0.95, -0.25); note(p, 352, 158, 1.1, 0.12)
    note(p, 386, 372, 0.72, 0.2)

def shock(p):
    for sx in (-1, 1):
        x = 256 + sx * 76
        p.circ(x, 196, 44); p.ink(None, CREAM); p.circ(x, 196, 44); p.ink(10); p.circ(x, 200, 12); p.ink()
        p.stroke((x - 34, 124 + sx * 2), (x + 34, 124 - sx * 2), (x, 104), 14, 7)
    p.ell(256, 322, 40, 54); p.ink(); p.ell(256, 348, 24, 20); p.ink(None, RED)
    for a in (-150, -30): 
        for d in (-13, 0, 13):
            r = math.radians(a + d); p.line([(256 + math.cos(r) * 168, 256 + math.sin(r) * 168), (256 + math.cos(r) * 192, 256 + math.sin(r) * 192)], 8)

def sleep(p):
    for sx in (-1, 1):
        p.stroke((228 + sx * 74 - 38, 216), (228 + sx * 74 + 38, 216), (228 + sx * 74, 252), 18, 9)
    p.ell(232, 318, 24, 18); p.ink()
    c = p.c; p.circ(300, 296, 38); c.set_source_rgba(*BLUE, 0.55); c.fill(); p.circ(300, 296, 38); p.ink(6); p.arc(300, 296, 24, 190, 250, 6, CREAM)
    for x, y, k in ((316, 176, 1.0), (366, 122, 0.74)):
        p.line([(x, y - 34 * k), (x + 46 * k, y - 34 * k), (x, y + 20 * k), (x + 46 * k, y + 20 * k)], 13 * k)

def spin(p):
    spiral(p, 176, 200, 46, 2.4, 11); spiral(p, 336, 200, 46, 2.4, 11, -1)
    c = p.c; c.new_path(); c.move_to(190, 320); c.curve_to(214, 284, 230, 352, 256, 320); c.curve_to(282, 288, 298, 356, 322, 316); p.ink(15)
    p.arc(256, 246, 176, 205, 250, 9, sy=0.9); p.arc(256, 246, 176, 290, 335, 9, sy=0.9)
    p.arc(256, 262, 172, 32, 66, 9); p.arc(256, 262, 172, 114, 148, 9)

def rocket(p):
    c = p.c; c.save(); c.translate(262, 236); c.rotate(0.62)
    def body(): c.new_path(); c.move_to(0, -150); c.curve_to(56, -104, 60, -20, 44, 56); c.line_to(-44, 56); c.curve_to(-60, -20, -56, -104, 0, -150); c.close_path()
    for sx in (-1, 1):
        def fin(): c.new_path(); c.move_to(sx * 46, 6); c.curve_to(sx * 92, 34, sx * 90, 72, sx * 84, 98); c.line_to(sx * 40, 58); c.close_path()
        fin(); p.ink(None, RED); fin(); p.ink(9)
    body(); p.ink(None, CREAM)
    c.save(); body(); c.clip(); c.rectangle(-70, -160, 140, 68); p.ink(None, RED); c.restore(); body(); p.ink(11)
    p.line([(-46, -92), (46, -92)], 8); p.circ(0, -34, 25); p.ink(None, BLUE); p.circ(0, -34, 25); p.ink(9); p.arc(0, -34, 14, 190, 260, 6, CREAM)
    def fl(k, col): c.new_path(); c.move_to(-34 * k, 64); c.curve_to(-40 * k, 100, -12 * k, 112, 0, 64 + 108 * k); c.curve_to(12 * k, 112, 40 * k, 100, 34 * k, 64); c.close_path(); p.ink(None, col)
    fl(1.0, INK); fl(0.82, GOLD); fl(0.45, RED); c.restore()
    p.stroke((118, 236), (166, 178), (138, 200), 10, 4); p.stroke((276, 398), (336, 352), (312, 384), 10, 4)

def flat(p):
    for sx in (-1, 1):
        x = 256 + sx * 86; p.line([(x - 30, 206), (x + 30, 250)], 16); p.line([(x + 30, 206), (x - 30, 250)], 16)
    c = p.c; p.ell(256, 296, 62, 17); p.ink()
    def t(): c.new_path(); c.move_to(268, 302); c.curve_to(270, 336, 282, 346, 298, 342); c.curve_to(314, 336, 310, 316, 304, 298); c.close_path()
    t(); p.ink(None, RED); t(); p.ink(7)
    p.line([(98, 146), (414, 146)], 15)
    for x in (158, 256, 354): p.stroke((x, 92), (x, 130), (x, 110), 11, 7)
    p.ell(256, 372, 168, 12); p.ink(None, (0.55, 0.42, 0.27)); 
    for sx in (-1, 1): p.stroke((256 + sx * 150, 336), (256 + sx * 186, 316), (256 + sx * 174, 336), 10, 4)

def rich(p):
    for sx in (-1, 1): coin(p, 256 + sx * 82, 200, 47); p.line([(256 + sx * 82, 176), (256 + sx * 82, 224)], 9)
    mouth_open(p, 256, 270, 90, 74)
    coin(p, 118, 322, 26, 0.7); coin(p, 392, 336, 28, 0.85); coin(p, 256, 92, 24, 0.6)
    p.stroke((104, 268), (112, 284), (106, 276), 7, 3); p.stroke((404, 280), (398, 298), (402, 288), 7, 3)

def kraken(p):
    c = p.c
    for i, x in enumerate((-132, -80, -28, 28, 80, 132)):      # 다리
        sx = -1 if x < 0 else 1; bx = 256 + x * 0.62; ex = 256 + x * 1.18
        c.new_path(); c.move_to(bx, 288); c.curve_to(bx, 340, ex, 330, ex + sx * 4, 372); c.curve_to(ex + sx * 8, 404, ex + sx * 38, 392, ex + sx * 28, 368); p.ink(34); 
        c.new_path(); c.move_to(bx, 288); c.curve_to(bx, 340, ex, 330, ex + sx * 4, 372); c.curve_to(ex + sx * 8, 404, ex + sx * 38, 392, ex + sx * 28, 368); p.ink(20, GREEN)
    def h(): c.new_path(); c.move_to(152, 300); c.curve_to(92, 170, 160, 88, 256, 88); c.curve_to(352, 88, 420, 170, 360, 300); c.curve_to(320, 330, 192, 330, 152, 300); c.close_path()
    h(); p.ink(None, GREEN); h(); p.ink(11)
    p.stroke((176, 150), (222, 112), (190, 124), 13, 5, (0.52, 0.72, 0.58))
    for sx in (-1, 1):
        x = 256 + sx * 54; p.ell(x, 214, 31, 35); p.ink(None, (0.98, 0.86, 0.45)); p.ell(x, 214, 31, 35); p.ink(8); p.ell(x, 216, 8, 25); p.ink()
        p.stroke((x + sx * 40, 164), (x - sx * 28, 188), (x, 164), 17, 8)
    p.stroke((224, 278), (288, 278), (256, 300), 11, 6)

def bow(p):
    c = p.c
    def cr(): c.new_path(); c.move_to(150, 190); c.line_to(134, 88); c.line_to(196, 134); c.line_to(256, 66); c.line_to(316, 134); c.line_to(378, 88); c.line_to(362, 190); c.curve_to(300, 172, 212, 172, 150, 190); c.close_path()
    cr(); p.ink(None, GOLD); cr(); p.ink(11)
    for x, y in ((134, 84), (256, 62), (378, 84)): p.circ(x, y, 13); p.ink(None, RED); p.circ(x, y, 13); p.ink(6)
    for x in (208, 256, 304): p.ell(x, 158 if x != 256 else 154, 9, 12); p.ink(None, BLUE); p.ell(x, 158 if x != 256 else 154, 9, 12); p.ink(5)
    p.stroke((144, 250), (220, 250), (182, 222), 17, 8); p.stroke((292, 250), (368, 250), (330, 222), 17, 8)
    p.stroke((254, 318), (158, 296), (190, 348), 26, 6); p.stroke((258, 318), (354, 296), (322, 348), 26, 6)       # 콧수염
    p.stroke((222, 360), (290, 360), (256, 384), 12, 6)

ALL = dict(wave=wave, laugh=laugh, cry=cry, angry=angry, tease=tease, dance=dance, shock=shock, sleep=sleep,
           spin=spin, rocket=rocket, flat=flat, rich=rich, kraken=kraken, bow=bow)
if __name__ == "__main__":
    b = base(); sheet = Image.new("RGBA", (7 * 260, 2 * 260), (24, 40, 44, 255))
    for i, (n, f) in enumerate(ALL.items()):
        s, c = surf(); c.translate(C, C); c.scale(0.92, 0.92); c.translate(-C, -C); f(P(c)); d = img(s)
        # 먹이 종이에 스민 느낌: 가장자리를 살짝 거칠게
        sh = d.copy(); al = np.asarray(d)[:, :, 3]; so = Image.fromarray(al).filter(ImageFilter.GaussianBlur(5))
        stain = Image.new("RGBA", (S, S), (92, 60, 30, 0)); stain.putalpha(so.point(lambda v: int(v * 0.28)))
        im = b.copy(); im.alpha_composite(stain); im.alpha_composite(d); im = im.resize((OUT, OUT), Image.LANCZOS); im.save(os.path.join(DIR, n + ".png"))
        sheet.alpha_composite(im, ((i % 7) * 260 + 2, (i // 7) * 260 + 2))
    sheet.convert("RGB").save("/tmp/emotes.jpg", quality=92)
