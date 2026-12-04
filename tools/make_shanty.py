"""뱃노래 박자 미니게임용 곡 (직접 작곡 · 합성, 저작권 걱정 없음).

D 도리안 해적 뱃노래: 발 구르기(킥) · 손뼉 · 탬버린 · 콘트라베이스 · 아코디언 화음 · 피들 선율.
박자표가 정확히 알려진 곡이라 미니게임 노트(scripts/minigames/sea_shanty.gd)와 딱 맞음.

    python make_shanty.py  →  ../audio/music/mg_sea_shanty.ogg  (+ 노트 표 scripts/minigames/shanty_chart.gd)
"""
import json
import os
import subprocess

import numpy as np
from scipy.signal import butter, lfilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SR = 44100
BPM = 116.0
BEAT = 60.0 / BPM
INTRO_BARS = 2
BARS = 24                       # 본곡 (4/4)
TOTAL_BARS = INTRO_BARS + BARS + 1

rng = np.random.default_rng(7)
n_total = int((TOTAL_BARS * 4 * BEAT + 2.0) * SR)
mix = np.zeros((n_total, 2))


def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def put(sig, t, pan=0.0, gain=1.0):
    i = int(t * SR)
    if i >= n_total:
        return
    sig = sig[: n_total - i] * gain
    l = np.cos((pan + 1) * np.pi / 4)
    r = np.sin((pan + 1) * np.pi / 4)
    mix[i: i + len(sig), 0] += sig * l
    mix[i: i + len(sig), 1] += sig * r


def env(n, a, d, s, r_len, sus_len):
    e = np.zeros(n)
    ai = int(a * SR)
    di = int(d * SR)
    si = int(sus_len * SR)
    ri = int(r_len * SR)
    k = 0
    seg = np.linspace(0, 1, max(ai, 1))
    e[k: k + len(seg)] = seg[: n - k]
    k += len(seg)
    seg = np.linspace(1, s, max(di, 1))
    e[k: k + len(seg)] = seg[: max(0, n - k)]
    k += len(seg)
    if k < n:
        e[k: k + si] = s
        k += si
    if k < n:
        seg = np.linspace(s, 0, max(ri, 1))
        e[k: k + len(seg)] = seg[: n - k]
    return e


def lowpass(x, hz):
    b, a = butter(2, hz / (SR / 2), "low")
    return lfilter(b, a, x)


def bandpass(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], "band")
    return lfilter(b, a, x)


# ── 타악기 ──
def stomp():
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 55 + 70 * np.exp(-t * 30)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 11)
    wood = bandpass(rng.standard_normal(n), 120, 900) * np.exp(-t * 40) * 0.6
    return (body + wood) * 0.9


def clap():
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    noise = bandpass(rng.standard_normal(n), 900, 4000)
    e = np.exp(-t * 28)
    for dt in (0.0, 0.011, 0.022):
        i = int(dt * SR)
        e[i: i + 120] += 0.6
    return noise * e * 0.45


def tamb():
    n = int(0.12 * SR)
    t = np.arange(n) / SR
    return bandpass(rng.standard_normal(n), 5000, 11000) * np.exp(-t * 45) * 0.22


# ── 악기 ──
def bass(m, dur):
    n = int((dur + 0.3) * SR)
    t = np.arange(n) / SR
    f = midi_hz(m)
    s = np.sin(2 * np.pi * f * t) + 0.45 * np.sin(4 * np.pi * f * t) + 0.18 * np.sin(6 * np.pi * f * t)
    return lowpass(s * np.exp(-t * 4.5), 900) * 0.55


def accordion(ms, dur):
    n = int((dur + 0.15) * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for m in ms:
        f = midi_hz(m)
        for det in (-0.12, 0.0, 0.14):      # 리드 세 장이 살짝 어긋나 울림
            ff = f * 2 ** (det / 12.0)
            saw = 2 * ((t * ff) % 1.0) - 1
            sq = np.sign(np.sin(2 * np.pi * ff * t))
            out += 0.6 * saw + 0.25 * sq
    out = lowpass(out, 2600)
    trem = 1.0 + 0.12 * np.sin(2 * np.pi * 5.5 * t)
    e = env(n, 0.03, 0.08, 0.8, 0.12, max(dur - 0.11, 0.0))
    return out * trem * e * 0.05


def fiddle(m, dur):
    n = int((dur + 0.12) * SR)
    t = np.arange(n) / SR
    f = midi_hz(m)
    vib = 1.0 + 0.006 * np.sin(2 * np.pi * 5.8 * t) * np.clip(t * 4, 0, 1)
    ph = np.cumsum(f * vib) / SR
    saw = 2 * (ph % 1.0) - 1
    body = lowpass(saw, 3200) + 0.3 * bandpass(saw, 2500, 4500)
    e = env(n, 0.025, 0.06, 0.75, 0.09, max(dur - 0.08, 0.0))
    return body * e * 0.16


# ── 곡 ──
# 화음 (마디마다): Dm · C · Dm · Am  / Dm · C · F · A  … (D 도리안)
CHORDS = {
    "Dm": [50, 53, 57], "C": [48, 52, 55], "F": [53, 57, 60], "Am": [45, 48, 52], "A": [45, 49, 52], "G": [43, 47, 50],
}
PROG = ["Dm", "Dm", "C", "C", "Dm", "Dm", "Am", "A"] * 3
BASS_ROOT = {"Dm": 38, "C": 36, "F": 41, "Am": 33, "A": 33, "G": 31}
# 선율 (박 단위 [시작 박, 길이 박, 음]) — 한 덩어리 8 마디, 세 번 (세 번째는 조금 꾸밈)
PHRASE = [
    (0, 1, 69), (1, 1, 69), (2, 0.5, 69), (2.5, 0.5, 69), (3, 1, 69),
    (4, 1, 69), (5, 1, 62), (6, 1, 65), (7, 1, 69),
    (8, 1, 67), (9, 1, 67), (10, 0.5, 67), (10.5, 0.5, 67), (11, 1, 67),
    (12, 1, 67), (13, 1, 60), (14, 1, 64), (15, 1, 67),
    (16, 1, 69), (17, 1, 69), (18, 0.5, 69), (18.5, 0.5, 69), (19, 1, 69),
    (20, 1, 69), (21, 1, 71), (22, 1, 72), (23, 1, 74),
    (24, 1, 72), (25, 1, 69), (26, 1, 67), (27, 1, 64),
    (28, 2, 62), (30, 2, 62),
]
ORN = [  # 세 번째 덩어리: 사이사이 8 분음표 꾸밈
    (0.5, 0.5, 71), (4.5, 0.5, 72), (12.5, 0.5, 69), (20.5, 0.5, 72), (26.5, 0.5, 65),
]

t0 = INTRO_BARS * 4 * BEAT
chart = []                     # 노트: [시각(초), 줄(0 왼쪽 · 1 오른쪽)]

# 타악기: 처음부터 (전주에서 박자를 익힘)
for b in range(TOTAL_BARS * 4):
    t = b * BEAT
    if b % 4 in (0, 2):
        put(stomp(), t, 0.0, 1.0)
    else:
        put(clap(), t, 0.15, 1.0)
    put(tamb(), t + BEAT * 0.5, -0.4, 1.0)
    if b >= INTRO_BARS * 4 + 32:
        put(tamb(), t, -0.4, 0.7)

for bar in range(BARS):
    name = PROG[bar % len(PROG)]
    t = t0 + bar * 4 * BEAT
    put(accordion(CHORDS[name], 2 * BEAT), t, -0.25, 1.0)
    put(accordion(CHORDS[name], 2 * BEAT), t + 2 * BEAT, -0.25, 0.9)
    root = BASS_ROOT[name]
    for k, m in enumerate([root, root + 7, root, root + 7]):
        put(bass(m, BEAT * 0.9), t + k * BEAT, 0.1, 1.0)

prev_m = 69
for rep in range(3):
    base = t0 + rep * 8 * 4 * BEAT
    notes = list(PHRASE) + (ORN if rep == 2 else [])
    notes.sort()
    for (bt, ln, m) in notes:
        t = base + bt * BEAT
        put(fiddle(m + (12 if rep == 1 else 0), ln * BEAT * 0.95), t, 0.3, 1.0)
        lane = 1 if m > prev_m else (0 if m < prev_m else (len(chart) % 2))
        prev_m = m
        chart.append([round(t, 4), lane])

# 끝: 크게 한 번 쿵
end_t = t0 + BARS * 4 * BEAT
put(stomp(), end_t, 0.0, 1.3)
put(accordion(CHORDS["Dm"], 2.0), end_t, -0.2, 1.1)
put(bass(38, 1.5), end_t, 0.1, 1.2)

# 마무리: 살짝 압축 · 정규화
peak = np.max(np.abs(mix))
mix = np.tanh(mix / peak * 1.4) * 0.88
pcm = (mix * 32767).astype(np.int16)
raw = os.path.join("/tmp", "shanty.raw")
pcm.tofile(raw)
out = os.path.join(ROOT, "audio", "music", "mg_sea_shanty.ogg")
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", raw,
                "-c:a", "libvorbis", "-q:a", "6", out], check=True)
with open(os.path.join(ROOT, "scripts", "minigames", "shanty_chart.gd"), "w") as f:
    f.write("extends RefCounted\n## 뱃노래 박자 노트 표 (tools/make_shanty.py 가 곡과 함께 만듦 · 손대지 마세요)\n")
    f.write("const BPM := %s\nconst START := %s\nconst END := %s\n" % (BPM, round(t0, 4), round(end_t, 4)))
    f.write("const NOTES := " + json.dumps(chart) + "\n")
print("ok", out, len(chart), "notes", round(end_t, 2), "s")
