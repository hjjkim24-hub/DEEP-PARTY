"""해변 레이스 (PALM SHORE) 소리 — 직접 작곡 · 합성 (저작권 걱정 없음)

    python tools/music/beach_race.py
      → audio/music/race_beach.ogg   보드 배경음악 (100 BPM, D 장조, 32 마디 반복)
      → audio/sfx/race_victory.wav   결승 도착 짧은 축하 곡 (스틸팬 · 기타 · 콩가)
      → audio/sfx/surf.wav           파도 소리 배경 (46 초 반복)
      → audio/sfx/popper.wav         꽃종이 터지는 소리

악기: 스틸팬 (배음 합성 + 긴 음은 굴리기), 마림바 (막대 배음), 나일론 기타 (줄 튕김 합성 + 몸통 울림),
      콘트라베이스, 셰이커 · 콩가 · 클라베 · 킥. 마지막에 방 울림 (잔향) 을 입혀 섞음.
"""
import os
import subprocess

import numpy as np
from scipy.signal import butter, lfilter, sosfilt, fftconvolve

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SR = 44100
BPM = 100.0
BEAT = 60.0 / BPM
BAR = 4 * BEAT
rng = np.random.default_rng(11)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def lp(x, f, order=2):
    return sosfilt(butter(order, f / (SR / 2), "low", output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f / (SR / 2), "high", output="sos"), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo / (SR / 2), hi / (SR / 2)], "band", output="sos"), x)


class Mix:
    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.buf = np.zeros((self.n, 2))

    def put(self, sig, t, pan=0.0, gain=1.0):
        i = int(round(t * SR))
        if i >= self.n or i < 0:
            return
        s = sig[: self.n - i] * gain
        l = np.cos((pan + 1) * np.pi / 4)
        r = np.sin((pan + 1) * np.pi / 4)
        self.buf[i: i + len(s), 0] += s * l
        self.buf[i: i + len(s), 1] += s * r


# ── 악기 ─────────────────────────────────────────────────────
_cache = {}


def steelpan(m, vel=1.0):
    """스틸팬 한 번 치기: 바탕음 · 옥타브 · 12도 배음이 따로 줄어들고, 채가 닿는 '톡' 소리."""
    key = ("pan", m)
    if key not in _cache:
        f = hz(m)
        dur = 2.2
        t = np.arange(int(dur * SR)) / SR
        tau = 1.25 * (440.0 / f) ** 0.35
        s = np.zeros_like(t)
        for ratio, amp, tk, det in ((1.0, 1.0, 1.0, 0.0), (2.0, 0.62, 0.62, 0.35), (3.0, 0.3, 0.42, -0.5),
                                    (4.0, 0.12, 0.3, 0.8), (1.0, 0.25, 0.9, 0.6), (5.02, 0.05, 0.18, 0.0)):
            s += amp * np.sin(2 * np.pi * (f * ratio + det) * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau * tk))
        att = np.minimum(t / 0.004, 1.0)
        tick = bp(rng.standard_normal(len(t)), 1800, 6000) * np.exp(-t * 260) * 0.25
        s = s * att + tick
        # 금속 판이 살짝 '와우' 하며 울리는 느낌 (아주 약한 떨림)
        s *= 1.0 + 0.04 * np.sin(2 * np.pi * 5.5 * t) * np.exp(-t * 2)
        _cache[key] = lp(s, 7500) * 0.32
    return _cache[key] * vel


def pan_note(mix, m, t, beats, vel=1.0, pan=0.18):
    """긴 음은 스틸팬 연주자처럼 빠르게 굴림 (트레몰로)."""
    dur = beats * BEAT
    mix.put(steelpan(m, vel), t, pan)
    if dur > 0.55:
        k = 1
        step = BEAT / 4.0
        while k * step < dur - 0.08:
            v = vel * (0.5 + 0.12 * rng.random()) * (1.0 - 0.25 * k * step / dur)
            mix.put(steelpan(m, v), t + k * step + rng.normal(0, 0.004), pan)
            k += 1


def marimba(m, vel=1.0):
    key = ("mar", m)
    if key not in _cache:
        f = hz(m)
        t = np.arange(int(1.4 * SR)) / SR
        tau = 0.55 * (330.0 / f) ** 0.5
        s = (np.sin(2 * np.pi * f * t) * np.exp(-t / tau)
             + 0.28 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t / (tau * 0.22))
             + 0.07 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t / (tau * 0.08)))
        mallet = lp(rng.standard_normal(len(t)), 2500) * np.exp(-t * 400) * 0.3
        s = s * np.minimum(t / 0.002, 1.0) + mallet
        _cache[key] = s * 0.36
    return _cache[key] * vel


def _ks(f, dur, bright=0.5, decay=0.996):
    """줄 튕김 (Karplus-Strong) — 빗살 필터를 lfilter 로 한 번에."""
    n = int(dur * SR)
    N = max(2, int(round(SR / f - 0.5)))
    exc = np.zeros(n)
    burst = rng.uniform(-1, 1, N)
    burst = lp(burst, 1500 + 5000 * bright)
    # 튕기는 자리 (줄 가운데쯤): 짧은 빗살로 일부 배음을 줄임
    p = max(1, int(N * 0.18))
    burst = burst - np.concatenate([np.zeros(p), burst[:-p]]) * 0.7
    exc[:N] = burst
    a = np.zeros(N + 2)
    a[0] = 1.0
    a[N] = -decay * 0.5
    a[N + 1] = -decay * 0.5
    return lfilter([1.0], a, exc)


def nylon(m, vel=1.0, mute=False):
    key = ("gtr", m, mute)
    if key not in _cache:
        f = hz(m)
        s = _ks(f, 1.6 if not mute else 0.35, bright=0.35, decay=0.997 if not mute else 0.97)
        # 기타 몸통 울림 (낮은 공명 몇 개)
        body = bp(s, 90, 130, 1) * 0.6 + bp(s, 190, 250, 1) * 0.5 + bp(s, 380, 520, 1) * 0.3
        s = s + body
        if mute:
            s *= np.exp(-np.arange(len(s)) / SR * 14)
        _cache[key] = lp(s, 5200) * 0.33
    return _cache[key] * vel


def strum(mix, notes, t, vel=1.0, up=False, mute=False, pan=-0.3):
    order = list(reversed(notes)) if up else list(notes)
    gap = 0.011 if up else 0.016
    for k, m in enumerate(order):
        mix.put(nylon(m, vel * (0.82 + 0.18 * rng.random()) * (0.85 if up else 1.0), mute), t + k * gap, pan)


def upright(m, dur, vel=1.0):
    n = int((dur + 0.4) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    ph = 2 * np.pi * f * t
    s = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph) + 0.08 * np.sin(4 * ph)
    e = np.minimum(t / 0.006, 1.0) * np.exp(-t * 2.6)
    rel = np.clip((dur + 0.08 - t) / 0.08, 0, 1)
    thump = lp(rng.standard_normal(n), 300) * np.exp(-t * 60) * 0.4
    return lp(s * e * rel + thump, 1100) * 0.42 * vel


def shaker(vel=1.0):
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    e = np.minimum(t / 0.012, 1.0) * np.exp(-t * 55)
    return bp(rng.standard_normal(n), 4500, 11000) * e * 0.16 * vel


def conga(open_=True, low=False, vel=1.0):
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    f0 = (148.0 if low else 205.0)
    f = f0 * (1 + 0.12 * np.exp(-t * 45))
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * (7 if open_ else 26))
    slap = bp(rng.standard_normal(n), 700, 3500) * np.exp(-t * 90) * (0.25 if open_ else 0.55)
    return (tone + slap) * 0.42 * vel


def clave(vel=1.0):
    n = int(0.12 * SR)
    t = np.arange(n) / SR
    s = np.sin(2 * np.pi * 2480 * t) * np.exp(-t * 55) + 0.3 * np.sin(2 * np.pi * 1180 * t) * np.exp(-t * 40)
    return s * 0.12 * vel


def kick(vel=1.0):
    n = int(0.4 * SR)
    t = np.arange(n) / SR
    f = 52 + 60 * np.exp(-t * 35)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)
    return lp(s, 250) * 0.55 * vel


def reverb(x, secs=1.6, wet=0.2, seed=3):
    r = np.random.default_rng(seed)
    n = int(secs * SR)
    t = np.arange(n) / SR
    out = np.zeros_like(x)
    for ch in range(2):
        ir = r.standard_normal(n) * np.exp(-t * 4.2)
        ir = lp(ir, 5500)
        ir[: int(0.012 * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        out[:, ch] = fftconvolve(x[:, ch], ir)[: len(x)]
    return x * (1 - wet * 0.4) + out * wet


def master(x, ceiling=0.89):
    x = hp(x.T, 28).T
    peak = np.max(np.abs(x))
    x = np.tanh(x / peak * 1.25) / np.tanh(1.25)
    return x * ceiling


def to_ogg(x, path, q=7):
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    raw = "/tmp/_beach.raw"
    pcm.tofile(raw)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", raw,
                    "-c:a", "libvorbis", "-q:a", str(q), path], check=True)


def to_wav(x, path):
    import wave
    x = np.atleast_2d(x.T).T if x.ndim == 1 else x
    ch = 1 if x.ndim == 1 else x.shape[1]
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


# ── 곡 ───────────────────────────────────────────────────────
CH = {   # 기타 보이싱 (낮은 줄 → 높은 줄)
    "D": [50, 57, 62, 66, 69], "G": [43, 50, 55, 59, 62, 67], "Em": [40, 47, 52, 55, 59, 64],
    "A": [45, 52, 57, 61, 64], "Bm": [47, 54, 59, 62, 66], "F#m": [42, 49, 54, 57, 61],
}
ROOTS = {"D": 38, "G": 43, "Em": 40, "A": 45, "Bm": 47, "F#m": 42}
TONES = {"D": [62, 66, 69], "G": [62, 67, 71], "Em": [64, 67, 71], "A": [64, 69, 73], "Bm": [62, 66, 71], "F#m": [61, 66, 69]}

INTRO = ["D", "G", "Em", "A"]
A_PROG = ["D", "G", "Em", "A", "D", "G", "A", "D"]
B_PROG = ["Bm", "G", "D", "A", "Bm", "G", "Em", "A"]
TURN = ["D", "G", "A", "A"]

MEL_A = [   # (마디, 박, 길이(박), 음)
    (0, 0, 1, 78), (0, 1, .5, 81), (0, 1.5, .5, 78), (0, 2, .5, 76), (0, 2.5, 1.5, 74),
    (1, 0, 1, 83), (1, 1, .5, 81), (1, 1.5, .5, 79), (1, 2, 2, 81),
    (2, 0, .5, 79), (2, .5, .5, 78), (2, 1, 1, 76), (2, 2, .5, 71), (2, 2.5, .5, 74), (2, 3, 1, 76),
    (3, 0, .5, 73), (3, .5, .5, 76), (3, 1, 1.5, 81), (3, 2.5, .5, 79), (3, 3, .5, 78), (3, 3.5, .5, 76),
    (4, 0, 1, 78), (4, 1, .5, 81), (4, 1.5, 1, 86), (4, 2.5, .5, 85), (4, 3, 1, 83),
    (5, 0, .5, 81), (5, .5, .5, 83), (5, 1, .5, 81), (5, 1.5, .5, 79), (5, 2, 1, 76), (5, 3, 1, 79),
    (6, 0, 1, 78), (6, 1, .5, 76), (6, 1.5, .5, 73), (6, 2, .5, 76), (6, 2.5, 1.5, 81),
    (7, 0, 3, 74),
]
MEL_B = [
    (0, 0, .5, 74), (0, .5, .5, 78), (0, 1, 1, 83), (0, 2, .5, 81), (0, 2.5, 1.5, 78),
    (1, 0, .5, 79), (1, .5, .5, 83), (1, 1, 1, 86), (1, 2, .5, 83), (1, 2.5, 1.5, 79),
    (2, 0, 1, 81), (2, 1, .5, 78), (2, 1.5, .5, 81), (2, 2, 2, 86),
    (3, 0, .5, 85), (3, .5, .5, 83), (3, 1, .5, 81), (3, 1.5, .5, 76), (3, 2, 1, 73), (3, 3, 1, 76),
    (4, 0, 1.5, 78), (4, 1.5, .5, 76), (4, 2, .5, 74), (4, 2.5, 1.5, 78),
    (5, 0, 1, 79), (5, 1, .5, 83), (5, 1.5, .5, 81), (5, 2, .5, 79), (5, 2.5, .5, 78), (5, 3, 1, 76),
    (6, 0, .5, 76), (6, .5, .5, 79), (6, 1, 1, 83), (6, 2, .5, 81), (6, 2.5, .5, 79), (6, 3, .5, 78), (6, 3.5, .5, 79),
    (7, 0, 2, 81), (7, 2, .5, 85), (7, 2.5, 1.5, 88),
]

STRUM = [(0, False, 1.0, False), (1, True, 0.55, True), (1.5, True, 0.7, False), (2, False, 0.8, False),
         (2.5, True, 0.6, True), (3, False, 0.75, False), (3.5, True, 0.65, False)]


def swing(b):
    # 8분음표 뒷박을 살짝 늦게 (섬 리듬)
    return b + (0.06 if (b * 2) % 2 == 1 else 0.0)


def bar_groove(mix, t, chord, nxt, sec, k):
    """기타 · 베이스 · 타악기 한 마디."""
    full = sec != "intro" or k >= 2
    # 기타
    for b, up, v, mute in STRUM:
        strum(mix, CH[chord], t + swing(b) * BEAT + rng.normal(0, 0.003), v * (0.9 if sec == "intro" else 1.0), up, mute)
    # 베이스: 1박 근음, 2박반 5도, 4박 다음 화음으로 다가가는 음
    r = ROOTS[chord]
    if full:
        mix.put(upright(r, BEAT * 1.4), t, 0.05)
        mix.put(upright(r + 7, BEAT * 0.45, 0.8), t + swing(1.5) * BEAT, 0.05)
        mix.put(upright(r + 12 if chord != "G" else r + 7, BEAT * 0.9, 0.85), t + 2 * BEAT, 0.05)
        nr = ROOTS[nxt]
        app = nr - 1 if nr - 1 > r else nr + 2
        mix.put(upright(app, BEAT * 0.45, 0.75), t + swing(3.5) * BEAT, 0.05)
    # 셰이커 (16분음표, 뒷박 강하게)
    for s in range(16):
        b = s / 4.0
        acc = 1.0 if s % 4 == 2 else (0.7 if s % 2 == 0 else 0.45)
        mix.put(shaker(acc * (0.8 + 0.4 * rng.random())), t + swing(b) * BEAT + rng.normal(0, 0.002), 0.45)
    if not full:
        return
    # 킥 (1 · 3박, 가끔 2박반)
    mix.put(kick(), t, 0.0)
    mix.put(kick(0.75), t + 2 * BEAT, 0.0)
    if k % 2 == 1:
        mix.put(kick(0.5), t + swing(2.5) * BEAT, 0.0)
    # 콩가 (툼바오 비슷하게: 4박 · 4박반 열린 소리)
    for b, o, lo, v in ((0.5, False, False, 0.5), (1.0, False, False, 0.6), (1.5, False, False, 0.45),
                        (2.5, False, False, 0.5), (3.0, True, False, 0.9), (3.5, True, True, 0.95)):
        mix.put(conga(o, lo, v), t + swing(b) * BEAT + rng.normal(0, 0.003), -0.4)
    # 클라베 (두 마디짜리 2-3 손뼉 무늬)
    pat = [1.0, 2.0] if k % 2 == 0 else [0.0, 1.5, 3.0]
    if sec in ("B", "A2"):
        for b in pat:
            mix.put(clave(), t + b * BEAT, 0.55)


def marimba_arp(mix, t, chord, vel=0.55):
    tones = TONES[chord]
    seq = [tones[0] - 12, tones[1] - 12, tones[2] - 12, tones[1], tones[0], tones[2] - 12, tones[1] - 12, tones[2]]
    for s, m in enumerate(seq):
        mix.put(marimba(m, vel * (1.0 if s % 2 == 0 else 0.75)), t + swing(s * 0.5) * BEAT + rng.normal(0, 0.003), 0.35)


def melody(mix, t0, mel, inst, vel=1.0, shift=0, pan=0.18):
    for bar, b, ln, m in mel:
        t = t0 + bar * BAR + swing(b) * BEAT + rng.normal(0, 0.004)
        if inst == "pan":
            pan_note(mix, m + shift, t, ln, vel * (0.9 + 0.15 * rng.random()), pan)
        else:
            mix.put(marimba(m + shift, vel * (0.9 + 0.15 * rng.random())), t, pan)


def make_theme():
    sections = [("intro", INTRO), ("A", A_PROG), ("B", B_PROG), ("A2", A_PROG), ("turn", TURN)]
    bars = []
    for name, prog in sections:
        for k, c in enumerate(prog):
            bars.append((name, k, c))
    total = len(bars) * BAR
    mix = Mix(total + 4.0)
    for i, (sec, k, c) in enumerate(bars):
        t = i * BAR
        nxt = bars[(i + 1) % len(bars)][2]
        bar_groove(mix, t, c, nxt, sec, k)
        if sec in ("intro", "A", "turn"):
            marimba_arp(mix, t, c, 0.45 if sec == "intro" else 0.38)
        if sec == "A2":
            marimba_arp(mix, t, c, 0.3)
    starts = {}
    for i, (sec, k, c) in enumerate(bars):
        starts.setdefault(sec, i * BAR)
    melody(mix, starts["A"], MEL_A, "pan", 1.0)
    melody(mix, starts["B"], MEL_B, "mar", 1.15, -12, 0.25)
    # B: 스틸팬은 높은 화음음을 길게 굴려 받쳐 줌
    for k, c in enumerate(B_PROG):
        pan_note(mix, TONES[c][2] + 12, starts["B"] + k * BAR + 2 * BEAT, 1.8, 0.35, -0.1)
    melody(mix, starts["A2"], MEL_A, "pan", 1.0)
    melody(mix, starts["A2"], [(b, bt, ln, m - 4 if m - 4 not in (70, 75, 77, 82, 84, 87) else m - 3) for b, bt, ln, m in MEL_A], "pan", 0.5, 0, -0.25)   # 3도 아래 화음
    # 반복: 끝에서 넘친 울림을 맨 앞에 겹침
    x = reverb(mix.buf, 1.7, 0.22)
    n = int(total * SR)
    tail = x[n:]
    x = x[:n].copy()
    x[: len(tail)] += tail
    return master(x)


def make_victory():
    """결승 도착: 스틸팬 빠른 오름 → 기타 크게 한 번 → 화음 길게 굴림 (약 4.5초)."""
    mix = Mix(6.0)
    up = [62, 66, 69, 74, 78, 81]
    for k, m in enumerate(up):
        mix.put(steelpan(m, 0.8 + 0.04 * k), k * 0.075, 0.15)
        mix.put(marimba(m - 12, 0.6), k * 0.075, -0.2)
    t = len(up) * 0.075 + 0.05
    for k, m in enumerate([86, 81, 78]):
        pan_note(mix, m, t + k * 0.012, 7.0 * (1.0 - 0.1 * k), 0.95 - 0.15 * k, 0.15 - 0.15 * k)
    strum(mix, CH["D"] + [74], t, 1.3, False, False, -0.25)
    strum(mix, CH["D"], t + 0.42, 0.8, True, False, -0.25)
    strum(mix, CH["D"] + [74], t + 0.62, 1.1, False, False, -0.25)
    mix.put(upright(38, 2.2, 1.2), t, 0.0)
    mix.put(kick(1.1), t, 0.0)
    for b, o, lo in ((0.0, True, False), (0.21, True, True), (0.42, False, False), (0.62, True, True)):
        mix.put(conga(o, lo, 1.0), t + b, -0.4)
    for s in range(14):
        mix.put(shaker(1.0 - s * 0.05), t + s * 0.105, 0.45)
    x = reverb(mix.buf, 1.8, 0.26)
    n = len(x)
    fade = np.ones(n)
    fade[-int(0.8 * SR):] = np.linspace(1, 0, int(0.8 * SR))
    return master(x * fade[:, None], 0.92)


def make_surf(seconds=46.0, xfade=6.0):
    """파도 소리: 멀리서 늘 들리는 물결 + 몇 초마다 밀려와 부서지는 파도 (좌우 따로)."""
    n = int((seconds + xfade) * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    r = np.random.default_rng(5)
    for ch in range(2):
        brown = np.cumsum(r.standard_normal(n))
        brown = hp(brown, 20)
        brown /= np.max(np.abs(brown))
        bed = lp(brown, 500) * (0.55 + 0.25 * np.sin(2 * np.pi * t / 11.0 + ch))
        out[:, ch] += bed * 0.8
    tt = 0.5
    while tt < seconds + xfade - 2:
        dur = r.uniform(5.5, 8.5)
        m = int(dur * SR)
        i = int(tt * SR)
        m = min(m, n - i)
        tl = np.arange(m) / SR
        rise = r.uniform(1.4, 2.4)
        env = np.where(tl < rise, (tl / rise) ** 2.2, np.exp(-(tl - rise) / r.uniform(1.4, 2.2)))
        cut = np.where(tl < rise, 250 + 1700 * (tl / rise) ** 2, 1950 * np.exp(-(tl - rise) / 1.6) + 350)
        pan = r.uniform(-0.6, 0.6)
        g = r.uniform(0.55, 1.0)
        for ch in range(2):
            w = r.standard_normal(m)
            # 시간에 따라 거칠기가 변하는 저역 통과 (작은 덩어리마다 다른 차단 주파수)
            seg = int(0.05 * SR)
            y = np.zeros(m)
            zi = None
            from scipy.signal import sosfilt_zi
            for s0 in range(0, m, seg):
                sos = butter(2, min(cut[s0], 15000) / (SR / 2), "low", output="sos")
                if zi is None:
                    zi = sosfilt_zi(sos) * 0
                y[s0: s0 + seg], zi = sosfilt(sos, w[s0: s0 + seg], zi=zi)
            fizz = bp(r.standard_normal(m), 2200, 7000) * np.where(tl < rise, 0, np.exp(-(tl - rise) / 2.2)) * 0.1
            fizz *= (r.random(m) < 0.25) * 1.0 + 0.4      # 거품이 톡톡
            fizz = lp(fizz, 9000)
            lvl = np.cos((pan + 1) * np.pi / 4) if ch == 0 else np.sin((pan + 1) * np.pi / 4)
            out[i: i + m, ch] += (y * 1.6 + fizz) * env * g * lvl
        tt += r.uniform(3.2, 6.8)
    out = reverb(out, 1.2, 0.15, 9)
    k = int(xfade * SR)
    body = out[: n - k].copy()
    ramp = np.linspace(0, 1, k)[:, None]
    body[:k] = body[:k] * ramp + out[n - k:] * (1 - ramp)
    peak = np.max(np.abs(body))
    return body / peak * 0.7


def make_popper(src):
    import wave
    with wave.open(src) as w:
        ch = w.getnchannels()
        sw = w.getsampwidth()
        fr = w.getframerate()
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16 if sw == 2 else np.int32).astype(float)
        data /= np.max(np.abs(data))
        if ch == 2:
            data = data.reshape(-1, 2).mean(axis=1)
    if fr != SR:
        idx = np.arange(0, len(data), fr / SR)
        data = np.interp(idx, np.arange(len(data)), data)
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    pop = np.zeros(n)
    pop[: len(data)] += data
    # 종잇조각이 흩날리는 바스락 소리
    rustle = bp(rng.standard_normal(n), 3000, 9000) * np.exp(-t * 4.5) * (rng.random(n) < 0.3) * 0.25
    rustle = lp(rustle, 8000)
    s = pop + rustle * np.minimum(t / 0.05, 1)
    return s / np.max(np.abs(s)) * 0.85


if __name__ == "__main__":
    music = os.path.join(ROOT, "audio", "music")
    sfx = os.path.join(ROOT, "audio", "sfx")
    to_ogg(make_theme(), os.path.join(music, "race_beach.ogg"))
    to_wav(make_victory(), os.path.join(sfx, "race_victory.wav"))
    to_wav(make_surf(), os.path.join(sfx, "surf.wav"))
    import sys
    if len(sys.argv) > 1:
        to_wav(make_popper(sys.argv[1]), os.path.join(sfx, "popper.wav"))
    print("ok")
