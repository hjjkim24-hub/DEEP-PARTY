"""해변 레이스 특수 주사위 그림판 — 보통 주사위(make_dice.py)와 같은 오래된 상아 느낌에 색 · 눈만 다르게.
    python3 tools/make_race_dice.py  →  textures/dice/race/<id>_atlas.png · _normal.png · _rough.png
칸 순서: 1 2 3 / 4 5 6. 칸 k 에는 숫자 vals[(k-1) % len(vals)] 를 그림 (beach_race.gd 의 RACE_DICE 와 맞춤)
  big    꿀빛 호박색 · 검은 눈 (4 5 6)
  small  하얀 뼈 · 작은 회색 눈 (1 2 3)
  even   상아 · 짙은 남색 눈 (2 4 6)
  odd    상아 · 짙은 초록 눈 (1 3 5)
  gamble 검붉은 옻칠 · 금색으로 새긴 0 / 10
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_dice import SPOTS, noise  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "textures", "dice", "race")
FONT = os.path.join(os.path.dirname(HERE), "fonts", "GowunBatang-Bold.ttf")
C = 384

DICE = {
    "big": {"vals": [4, 5, 6], "body": [0.86, 0.66, 0.36], "ink": [0.08, 0.05, 0.03], "pip": 0.08},
    "small": {"vals": [1, 2, 3], "body": [0.95, 0.94, 0.9], "ink": [0.32, 0.31, 0.3], "pip": 0.062},
    "even": {"vals": [2, 4, 6], "body": [0.92, 0.88, 0.78], "ink": [0.06, 0.12, 0.38], "pip": 0.08},
    "odd": {"vals": [1, 3, 5], "body": [0.92, 0.88, 0.78], "ink": [0.05, 0.3, 0.14], "pip": 0.08},
    "golden": {"vals": [1, 2, 3], "body": [0.93, 0.68, 0.2], "ink": [0.3, 0.13, 0.02], "pip": 0.08},
    "skull": {"vals": [7, -3, 8, -3, 9, -3], "body": [0.1, 0.095, 0.11], "ink": [0.93, 0.9, 0.8], "neg": [0.86, 0.1, 0.07], "pip": 0.0},
    "gamble": {"vals": [0, 10], "body": [0.36, 0.06, 0.06], "ink": [0.93, 0.74, 0.34], "pip": 0.0},
}


def face(spec, v, seed):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:C, 0:C].astype(np.float32) / C
    body = np.array(spec["body"])
    warp = noise((C, C), 30, rng) * 0.03
    grain = np.sin((xx + warp) * 120 + noise((C, C), 20, rng) * 2.0) * 0.5 + 0.5
    tone = 1 + noise((C, C), 45, rng) * 0.04 + grain * 0.012
    col = body[None, None, :] * tone[..., None]
    e = np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy))
    grime = np.clip(1 - e / 0.12, 0, 1) ** 2 * (0.6 + 0.4 * np.clip(noise((C, C), 6, rng) + 0.5, 0, 1))
    col *= (1 - grime[..., None] * 0.25)
    height = np.zeros((C, C))
    rough = np.full((C, C), 0.4 if spec["pip"] > 0 else 0.3) + noise((C, C), 15, rng) * 0.04
    for _ in range(18):
        x0, y0 = rng.uniform(0, 1, 2)
        a = rng.uniform(0, np.pi)
        ln = rng.uniform(0.04, 0.2)
        t = np.linspace(0, 1, 160)
        px = ((x0 + np.cos(a) * ln * t) * C).astype(int)
        py = ((y0 + np.sin(a) * ln * t) * C).astype(int)
        ok = (px >= 0) & (px < C) & (py >= 0) & (py < C)
        height[py[ok], px[ok]] -= rng.uniform(0.15, 0.35)
        col[py[ok], px[ok]] *= 0.96
    height = ndimage.gaussian_filter(height, 0.7)
    ink = np.array(spec["neg"] if v < 0 and "neg" in spec else spec["ink"])
    if spec["pip"] > 0:
        r = spec["pip"]
        for (sx, sy) in SPOTS[v]:
            d = np.sqrt((xx - sx) ** 2 + (yy - sy) ** 2) + noise((C, C), 5, rng) * 0.001
            bowl = np.clip(1 - (d / r) ** 2, 0, 1)
            height -= bowl * 6.0
            inside = np.clip((r - d) / 0.004, 0, 1)
            ring = np.exp(-((d - r) / 0.006) ** 2)
            shade = 0.55 + 0.45 * np.clip((yy - sy) / r * 0.5 + 0.5, 0, 1)
            col = col * (1 - inside[..., None]) + (ink * shade[..., None]) * inside[..., None]
            col *= (1 - ring[..., None] * 0.25)
            rough = rough * (1 - inside) + 0.18 * inside
    else:
        # 새긴 숫자 (금박): 글자 모양으로 파고 금색을 채움
        img = Image.new("L", (C, C), 0)
        dr = ImageDraw.Draw(img)
        txt = str(v)
        size = int(C * (0.62 if len(txt) == 1 else 0.5))
        font = ImageFont.truetype(FONT, size)
        bb = dr.textbbox((0, 0), txt, font=font)
        dr.text(((C - (bb[2] - bb[0])) / 2 - bb[0], (C - (bb[3] - bb[1])) / 2 - bb[1]), txt, fill=255, font=font)
        if v in (6, 9):      # 6 과 9 구분: 밑줄
            dr.line([(C * 0.36, C * 0.8), (C * 0.64, C * 0.8)], fill=255, width=int(C * 0.035))
        m = np.asarray(img).astype(np.float32) / 255.0
        m = ndimage.gaussian_filter(m, 0.8)
        height -= m * 4.0
        shade = 0.75 + 0.25 * np.clip(noise((C, C), 10, rng) + 0.5, 0, 1)
        col = col * (1 - m[..., None]) + (ink * shade[..., None]) * m[..., None]
        rough = rough * (1 - m) + 0.22 * m
    return np.clip(col, 0, 1), height, np.clip(rough, 0.05, 1)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for did, spec in DICE.items():
        if len(sys.argv) > 1 and did not in sys.argv[1:]:
            continue
        col = np.zeros((C * 2, C * 3, 3))
        hgt = np.zeros((C * 2, C * 3))
        rgh = np.zeros((C * 2, C * 3))
        for k in range(6):
            v = spec["vals"][k % len(spec["vals"])]
            c, h, r = face(spec, v, 100 + k + sum(map(ord, did)) % 50)
            y0, x0 = (k // 3) * C, (k % 3) * C
            col[y0:y0 + C, x0:x0 + C] = c
            hgt[y0:y0 + C, x0:x0 + C] = h
            rgh[y0:y0 + C, x0:x0 + C] = r
        Image.fromarray((col * 255).astype(np.uint8)).save(os.path.join(OUT, f"{did}_atlas.png"))
        s = 0.35
        gx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * s
        gy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * s
        nrm = np.dstack([-gx, gy, np.ones_like(gx)])
        nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
        Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(OUT, f"{did}_normal.png"))
        Image.fromarray((rgh * 255).astype(np.uint8)).save(os.path.join(OUT, f"{did}_rough.png"))
    print("race dice ->", OUT)
