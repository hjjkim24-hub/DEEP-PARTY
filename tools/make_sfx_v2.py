#!/usr/bin/env python3
"""DEEP PARTY 효과음 2차: 장난감 같은 '띠링 · 삑 · 징글' 을 빼고 실제 녹음 소리(나무 · 금속 · 천 · 동전 · 배 종 · 물)로.
해적 · 심해 분위기에 맞게 묵직하고 차분하게. 원본은 모두 CC0 (audio/CREDITS.md).

쓰는 법:  python3 tools/make_sfx_v2.py <kenney 폴더> <lavender 폴더>
"""
import os
import sys

import numpy as np

sys.argv = [sys.argv[0], sys.argv[1], sys.argv[2], ""]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_audio as B  # noqa: E402

SR = B.SR
K = lambda p, **k: B.load(B.src("kn", p), **k)
L = lambda p, **k: B.load(B.src("lv", p), **k)
mix, save, _old_reverb, lowpass, norm, soft_clip, trim = B.mix, B.save, B.reverb, B.lowpass, B.norm, B.soft_clip, B.trim


reverb = None  # 아래에서 smooth_reverb 로 바꿈


def smooth_reverb(x, size="mid"):
    """매끄러운 공간 잔향: 지수로 사라지는 잡음 응답과 합성곱 (메아리가 '따다닥' 끊겨 반복되지 않음).
    big = 넓은 동굴 · 선창, mid = 배 갑판 아래, small = 작은 방"""
    from scipy.signal import fftconvolve, butter, sosfilt
    decay, wet, damp, pre = {"big": (1.6, 0.42, 3200, 0.025), "mid": (0.8, 0.32, 4500, 0.015),
                             "small": (0.25, 0.18, 6000, 0.006)}[size]
    n = int(decay * 3 * SR)
    t = np.arange(n) / SR
    rng = np.random.default_rng(11)
    out = []
    for ch in range(2):
        ir = rng.standard_normal(n) * np.exp(-t * 6.9 / (decay * 3))
        ir = sosfilt(butter(2, damp, "low", fs=SR, output="sos"), ir)
        ir[: int(pre * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
        out.append(fftconvolve(x[:, ch], ir)[: len(x) + n])
    w = np.stack(out, axis=1).astype(np.float32)
    dry = np.zeros_like(w)
    dry[: len(x)] = x
    return dry + w * wet * 3.0


reverb = smooth_reverb


def cut(x, a, b):
    return x[int(a * SR): int(b * SR)]


def hp(x, hz):
    return B._filt(x, f"highpass=f={hz}")


def sub_drop(dur, f0, f1, amp=1.0):
    """아주 낮은 '웅' (몸으로 느껴지는 저음)"""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f0 + (f1 - f0) * (t / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.minimum(1.0, t / 0.01) * np.exp(-t / (dur * 0.35))
    s = (np.sin(ph) * env * amp).astype(np.float32)
    return np.stack([s, s], axis=1)


IW = "kenney_impactsounds/Audio/"
RPG = "kenney_rpgaudio/Audio/"
CAS = "kenney_casinoaudio/Audio/"

# ── 메뉴 · UI: 나무 · 금속 · 천 소리 (전자음 확인음 없음) ─────────────────────────
save("hover", hp(cut(K(IW + "impactWood_light_001.ogg", pitch=1.35), 0, 0.07), 700), -1, 0.03)
save("click", mix([(cut(K(IW + "impactWood_light_000.ogg", pitch=1.1), 0, 0.16), 0, 1.0),
                   (cut(K(RPG + "metalClick.ogg"), 0, 0.09), 0.0, 0.35)]), -1, 0.05)
save("back", mix([(cut(K(IW + "impactWood_light_003.ogg", pitch=0.85), 0, 0.16), 0, 1.0),
                  (cut(K(RPG + "cloth1.ogg"), 0, 0.18), 0.0, 0.45)]), -1, 0.05)
save("toggle_on", K(RPG + "metalLatch.ogg", pitch=1.05), -1, 0.04)
save("toggle_off", K(RPG + "metalLatch.ogg", pitch=0.88), -1, 0.04)
save("tick", hp(cut(K(IW + "impactWood_light_002.ogg", pitch=1.6), 0, 0.05), 900), -1, 0.02)
save("tab", cut(K(RPG + "bookFlip2.ogg"), 0, 0.28), -1, 0.06)
save("color", K(CAS + "chipLay2.ogg"), -1, 0.04)
save("equip", mix([(K(RPG + "clothBelt.ogg"), 0, 1.0), (K(RPG + "beltHandle1.ogg"), 0.07, 0.6)]), -1, 0.05)
save("add", mix([(K(CAS + "chipsStack2.ogg"), 0, 1.0), (cut(K(RPG + "handleCoins.ogg"), 0, 0.4), 0.03, 0.6)]), -1, 0.05)
save("remove", mix([(K(CAS + "chipsHandle3.ogg"), 0, 1.0), (K(RPG + "cloth3.ogg"), 0.0, 0.5)]), -1, 0.05)
save("toast", mix([(K(RPG + "bookPlace1.ogg"), 0, 0.8), (L("100-CC0-SFX/paper_02.ogg"), 0.0, 0.5)]), -1, 0.06)

# ── 게임 시작: 깊은 북 + 배 종 + 바닷물이 크게 일렁임 (징글 대신) ────────────────
start = mix([(lowpass(L("25-CC0-bang-sfx/bang_03.ogg", pitch=0.4), 260), 0.0, 0.9),
             (K(IW + "impactSoft_heavy_002.ogg", pitch=0.6), 0.0, 0.9),
             (K(IW + "impactBell_heavy_002.ogg", pitch=0.7), 0.02, 0.55),
             (lowpass(L("40-cc0-water-splash-slime-sfx/splash_09.ogg", pitch=0.5), 1400), 0.05, 0.5),
             (L("Micro Pack - Organic Wooshes/Swish 5.wav", pitch=0.6), 0.0, 0.35),
             (sub_drop(1.6, 62, 38), 0.0, 0.6)])
save("start", soft_clip(norm(reverb(start, "big"), 0), 1.3)[: int(3.0 * SR)], -1, 0.8)

# ── 보드게임 상자: 무거운 나무 궤짝이 들썩이다 뚜껑이 터지듯 열림 ─────────────────
rum = mix([(K(IW + "impactWood_heavy_000.ogg"), 0.0, 0.8), (K(IW + "impactWood_heavy_003.ogg"), 0.16, 0.6),
           (K(IW + "impactWood_heavy_001.ogg"), 0.3, 0.85), (K(IW + "impactWood_heavy_004.ogg"), 0.42, 0.6),
           (K(IW + "impactWood_heavy_002.ogg"), 0.55, 0.9), (K(RPG + "creak2.ogg"), 0.05, 0.5),
           (lowpass(L("25-CC0-bang-sfx/bang_10.ogg", pitch=0.3), 200), 0.0, 0.6)], 1.3)
save("box_rumble", reverb(rum, "mid")[: int(1.6 * SR)], -1, 0.25)
burst = mix([(L("100-CC0-SFX/wooded_box_open.ogg"), 0.0, 0.9), (K(IW + "impactWood_heavy_002.ogg", pitch=0.8), 0.0, 1.0),
             (lowpass(L("25-CC0-bang-sfx/bang_05.ogg", pitch=0.5), 400), 0.0, 0.6),
             (L("40-cc0-water-splash-slime-sfx/splash_04.ogg"), 0.03, 0.55),
             (L("Micro Pack - Organic Wooshes/Swish 3.wav", pitch=0.8), 0.0, 0.5), (sub_drop(0.9, 70, 40), 0.0, 0.5)])
save("box_burst", soft_clip(norm(reverb(burst, "mid"), 0), 1.2), -1, 0.4)
save("box_whoosh", mix([(L("Micro Pack - Organic Wooshes/Swish 6.wav", pitch=0.75), 0, 1.0),
                        (lowpass(L("100-cc0-sfx-2/sfx100v2_air_02.ogg"), 3000), 0.0, 0.5)]), -1, 0.15)

# ── 보드 위 ───────────────────────────────────────────────────────────────
# 말이 칸에 내려앉음: 돌판 위 발소리 (메뉴 '틱' 대신)
save("step", mix([(cut(K(IW + "footstep_concrete_001.ogg", pitch=0.9), 0, 0.18), 0, 1.0),
                  (cut(K(IW + "impactGeneric_light_002.ogg", pitch=0.8), 0, 0.12), 0.0, 0.35)]), -1, 0.05)
# 말을 판에 내려놓음: 묵직한 말이 돌판에 '톡'
save("place", mix([(cut(K(IW + "impactWood_medium_002.ogg", pitch=1.15), 0, 0.2), 0, 1.0),
                   (cut(K(IW + "impactPlate_light_001.ogg", pitch=0.7), 0, 0.15), 0.0, 0.3)]), -1, 0.05)
# 트로피 획득: 배 종 + 동전 쏟아짐
save("trophy", reverb(mix([(K(IW + "impactBell_heavy_000.ogg", pitch=0.9), 0.0, 0.8),
                           (K(CAS + "chipsStack3.ogg"), 0.05, 0.6), (K(RPG + "handleCoins2.ogg"), 0.12, 0.8),
                           (K(IW + "impactBell_heavy_001.ogg", pitch=1.2), 0.25, 0.35)]), "mid"), -1, 0.5)
# 위험 표시가 박힘: 둔탁하고 끈적하게
save("mark", mix([(K(IW + "impactPunch_medium_001.ogg", pitch=0.6), 0, 1.0),
                  (cut(L("40-cc0-water-splash-slime-sfx/slime_03.ogg"), 0, 0.4), 0.02, 0.45)]), -1, 0.08)
save("dice_land", K(CAS + "dieThrow2.ogg"), -1, 0.08)
# 포탈: 물이 소용돌이치며 빨려 듦 (전자음 페이저 대신)
portal = mix([(L("40-cc0-water-splash-slime-sfx/loop_bubbles_1.ogg", pitch=0.7, af="atrim=0:1.4"), 0, 0.9),
              (L("Micro Pack - Organic Wooshes/Twirl 2.wav", pitch=0.6), 0.05, 0.9),
              (sub_drop(1.3, 80, 35), 0.0, 0.45)])
save("portal", reverb(portal, "big")[: int(2.4 * SR)], -1, 0.5)

# 카운트다운 3 · 2 · 1: 묵직한 나무북 한 번 (메뉴 '틱' 대신)
save("count", reverb(mix([(cut(K(IW + "impactWood_heavy_001.ogg", pitch=0.8), 0, 0.3), 0, 1.0),
                          (cut(K(IW + "impactSoft_heavy_000.ogg", pitch=0.7), 0, 0.3), 0.0, 0.6)]), "small"), -1, 0.15)

# ── 미니게임 시작 · 끝: 배 종 (삑 · 뿅 대신) ─────────────────────────────────
bell = lambda pitch=0.85: K(IW + "impactBell_heavy_003.ogg", pitch=pitch)
mgs = mix([(bell(), 0.0, 1.0), (bell(), 0.3, 0.9), (K(IW + "impactSoft_heavy_001.ogg", pitch=0.55), 0.3, 0.9),
           (L("Micro Pack - Organic Wooshes/Swish 1.wav", pitch=0.8), 0.24, 0.4)])
save("mg_start", reverb(mgs, "mid"), -1, 0.4)
mge = mix([(bell(0.8), 0.0, 0.9), (bell(0.8), 0.26, 0.85), (bell(0.72), 0.52, 1.0),
           (K(IW + "impactSoft_heavy_002.ogg", pitch=0.5), 0.52, 1.0), (sub_drop(1.0, 60, 40), 0.52, 0.5)])
save("mg_end", reverb(mge, "big")[: int(3.0 * SR)], -1, 0.8)
