#!/usr/bin/env python3
"""감정 표현 소리 14가지 (2026-12-31). 악기는 모두 직접 만든 소리(녹음 없음) + 게임에 이미 있는 효과음(동전 · 물방울 · 폭발 …)을 섞음.
쓰는 법: python3 tools/make_emote_sfx.py     → audio/sfx/emo_<id>.wav"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve, resample
SR = 44100
D = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio", "sfx")
rng = np.random.default_rng(3)
T = lambda d: np.arange(int(d * SR)) / SR
hz = lambda m: 440 * 2 ** ((m - 69) / 12)

def filt(x, kind, f, order=2): return sosfilt(butter(order, f, kind, fs=SR, output="sos"), x, axis=0)
def env(n, a, r, hold=1.0):
    e = np.ones(n) * hold; na, nr = int(a * SR), min(n, int(r * SR)); e[:na] = np.linspace(0, 1, na) ** 0.7; e[n - nr:] *= np.linspace(1, 0, nr) ** 1.5; return e
def mix(parts):
    n = max(int(t * SR) + len(x) for x, t, g in parts); o = np.zeros(n)
    for x, t, g in parts: s = int(t * SR); o[s:s + len(x)] += x * g
    return o
def sample(name, pitch=1.0):
    w = wave.open(os.path.join(D, name + ".wav")); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels()).mean(1) / 32768.0
    if w.getframerate() != SR: a = resample(a, int(len(a) * SR / w.getframerate()))
    return resample(a, int(len(a) / pitch)) if pitch != 1 else a
def room(x, sec=0.5, wet=0.2, seed=1):
    r = np.random.default_rng(seed); n = int(sec * SR); t = np.arange(n) / SR
    ir = filt(r.standard_normal(n) * np.exp(-t * 6.9 / sec), "low", 5200); ir[:int(0.008 * SR)] = 0; ir /= np.sqrt((ir ** 2).sum())
    y = fftconvolve(x, ir); o = np.zeros(len(y)); o[:len(x)] = x; return o + y * wet
def save(name, x, sec=0.45, wet=0.2, tail=0.12):
    L, R = room(x, sec, wet, 1), room(x, sec, wet, 2); y = np.stack([L, R], 1); y = np.tanh(y / np.abs(y).max() * 1.25)
    thr = np.where(np.abs(y).max(1) > 0.004)[0]; y = y[:thr[-1] + 1]; n = int(tail * SR); y[-n:] *= np.linspace(1, 0, n)[:, None]
    y = y / np.abs(y).max() * 0.89
    w = wave.open(os.path.join(D, "emo_%s.wav" % name), "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype(np.int16).tobytes()); w.close()
    print(name, round(len(y) / SR, 2), "s")

# ── 악기 ──
def marimba(m, d=0.7, amp=1.0):
    t = T(d); f = hz(m); x = np.sin(2 * np.pi * f * t) * np.exp(-t * 6) + 0.38 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 16) + 0.14 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t * 38)
    k = filt(rng.standard_normal(len(t)), "low", 1800) * np.exp(-t * 260) * 0.5
    return (x + k) * amp
def pluck(m, d=0.8, bright=0.55, amp=1.0):
    f = hz(m); n = int(d * SR); p = SR / f; N = int(p); b = rng.uniform(-1, 1, N); b = filt(b, "low", 2500 + 6000 * bright); b -= b.mean(); o = np.zeros(n); fr = p - N; y = np.concatenate([b, np.zeros(n)]); 
    for i in range(N, n):
        y[i] = 0.4965 * (y[i - N] + (y[i - N - 1] if i > N else 0)) if True else 0
    o = y[:n]; return o / (np.abs(o).max() + 1e-9) * amp * env(n, 0.001, 0.08)
def brass(m, d, wah=(700, 1500, 700), amp=1.0, bend=0.0, vib=0.0, buzz=1.0):
    """약음기 낀 트럼펫 · 트롬본: 배음 + '와우' 로 움직이는 입 모양"""
    t = T(d); n = len(t); u = np.linspace(0, 1, n); f = hz(m) * 2 ** (bend * u ** 2 / 12) * (1 + vib * np.sin(2 * np.pi * 5.6 * t) * np.minimum(1, t * 3)); f *= 1 - 0.03 * np.exp(-t * 60)
    ph = 2 * np.pi * np.cumsum(f) / SR; fc = np.interp(u, np.linspace(0, 1, len(wah)), wah); x = np.zeros(n)
    for k in range(1, 26):
        fk = f * k; form = np.exp(-((fk - fc) / (fc * 0.42)) ** 2) + 0.16 * np.exp(-((fk - 2600) / 700) ** 2) * buzz + 0.05; x += np.sin(ph * k + k * 0.7) * form * (fk < 12000) / k ** 0.35
    x += filt(rng.standard_normal(n), "band", [900, 4200]) * 0.05
    return x / np.abs(x).max() * env(n, 0.018, min(0.09, d * 0.4)) * amp
def kazoo(m, d, amp=1.0):
    t = T(d); f = hz(m) * (1 + 0.012 * np.sin(2 * np.pi * 6 * t)); f *= 1 - 0.06 * np.exp(-t * 40); ph = np.cumsum(f) / SR; x = 2 * (ph % 1) - 1; x = np.sign(x) * np.abs(x) ** 0.6
    x = filt(x, "band", [500, 3800]) + 0.5 * filt(x, "band", [1100, 1700]); return x / np.abs(x).max() * env(len(t), 0.012, 0.05) * amp
def whistle(f0, f1, d, amp=1.0, vib=0.01, curve=1.0):
    t = T(d); u = np.linspace(0, 1, len(t)) ** curve; f = f0 * (f1 / f0) ** u * (1 + vib * np.sin(2 * np.pi * 9 * t)); ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.12 * np.sin(2 * ph) + 0.05 * filt(rng.standard_normal(len(t)), "band", [1500, 6000]); return x * env(len(t), 0.03, 0.07) * amp
def drum(f, d=0.6, amp=1.0, tone=0.7):
    t = T(d); x = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.6 * np.exp(-t * 40))) / SR) * np.exp(-t * 7) * tone + filt(rng.standard_normal(len(t)), "low", 900) * np.exp(-t * 45) * 0.7; return x * amp
def noise(d, lo, hi, a, r, amp=1.0): n = int(d * SR); return filt(rng.standard_normal(n), "band", [lo, hi]) * env(n, a, r) * amp

# ── 소리들 ──
save("wave", mix([(marimba(72), 0, 0.8), (marimba(76), 0.12, 0.9), (marimba(79), 0.24, 1.0), (pluck(60, 0.7), 0, 0.35)]))
save("laugh", mix([(brass(m, 0.13, (650, 1500), 1.0 - i * 0.05), 0.0 + i * 0.165 + (0.12 if i > 3 else 0), 1) for i, m in enumerate((70, 69, 68, 67, 70, 69, 68, 67, 65))] + [(drum(110, 0.25, 0.4), 0, 1), (drum(110, 0.25, 0.4), 0.78, 1)]), wet=0.16)
save("cry", mix([(brass(58, 0.42, (420, 950, 420), 0.95, -0.4), 0, 1), (brass(57, 0.42, (420, 950, 420), 0.95, -0.4), 0.5, 1), (brass(56, 0.42, (420, 950, 420), 0.95, -0.4), 1.0, 1), (brass(55, 1.15, (420, 900, 520, 900, 420, 800, 360), 1.0, -2.2, 0.022), 1.5, 1)]), 0.7, 0.28)
save("angry", mix([(brass(38, 0.9, (300, 900, 1500, 1900), 1.0, 2.5, 0.03, 2.0), 0.0, 0.8), (brass(39, 0.9, (320, 950, 1500, 1800), 1.0, 2.5, 0.03, 2.0), 0.0, 0.6)] + [(drum(68, 0.4, 0.25 + i * 0.075), i * 0.085, 1) for i in range(10)] + [(drum(52, 0.9, 1.5), 0.92, 1), (noise(0.7, 1800, 7000, 0.01, 0.6, 0.28), 0.92, 1)]), 0.6, 0.22)
save("tease", mix([(kazoo(m, d), t, 1) for m, d, t in ((67, 0.17, 0), (64, 0.17, 0.2), (69, 0.17, 0.44), (67, 0.15, 0.62), (64, 0.34, 0.8))] + [(pluck(48, 0.4), 0, 0.5), (pluck(55, 0.4), 0.4, 0.5), (pluck(48, 0.5), 0.8, 0.5)]), wet=0.14)
g = []; ch = {0: (60, 64, 67, 72), 1: (65, 69, 72, 77), 2: (67, 71, 74, 79), 3: (60, 64, 67, 72)}
for b in range(4):
    for s, a in ((0, 1.0), (0.125, 0.0), (0.25, 0.7), (0.375, 0.6)):
        if a: g += [(pluck(m, 0.34, 0.7, a), b * 0.5 + s + k * 0.008, 0.36) for k, m in enumerate(ch[b])]
    g += [(drum(92, 0.25, 0.9), b * 0.5, 0.8), (noise(0.09, 1800, 7000, 0.002, 0.08, 0.5), b * 0.5 + 0.25, 1), (pluck(ch[b][0] - 24, 0.4, 0.3), b * 0.5, 0.8)]
    g += [(noise(0.045, 6000, 14000, 0.002, 0.04, 0.22), b * 0.5 + k * 0.125, 1) for k in range(4)]
g += [(marimba(m, 0.4), t, 0.5) for m, t in ((76, 0), (79, 0.25), (84, 0.375), (81, 0.5), (77, 0.75), (83, 1.0), (79, 1.25), (83, 1.375), (84, 1.5))]
save("dance", mix(g), 0.35, 0.16)
save("shock", mix([(brass(m, 0.55, (1500, 900, 600), 0.6), 0.0, 1) for m in (58, 61, 64, 67)] + [(drum(60, 0.9, 1.6), 0, 1), (noise(1.0, 3000, 12000, 0.002, 0.95, 0.4), 0, 1), (whistle(900, 1500, 0.16, 0.5), 0.0, 1)]), 0.8, 0.3)
def snore(d, a): n = int(d * SR); t = T(d); am = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * (24 + 6 * t / d) * t)); am = filt(am, "low", 160); return filt(rng.standard_normal(n), "band", [160, 900]) * am * env(n, d * 0.5, d * 0.3) * a
save("sleep", mix([(snore(0.75, 2.2), 0, 1), (whistle(1050, 640, 0.75, 0.32, 0.012), 0.85, 1), (noise(0.7, 900, 3500, 0.2, 0.4, 0.25), 0.85, 1), (snore(0.75, 2.2), 1.75, 1)]), 0.4, 0.16)
save("spin", mix([(whistle(420, 1500, 0.8, 0.8, 0.09), 0, 1), (whistle(1500, 380, 0.95, 0.8, 0.1), 0.78, 1), (noise(1.6, 500, 2400, 0.6, 0.8, 0.5), 0, 1), (pluck(43, 0.6, 0.4), 1.7, 0.9), (drum(80, 0.3), 1.7, 0.7)]), 0.4, 0.18)
save("rocket", mix([(noise(0.55, 3500, 11000, 0.02, 0.1, 0.55), 0, 1), (whistle(500, 2600, 0.75, 0.55, 0.006, 0.8), 0.5, 1), (noise(0.8, 700, 5000, 0.05, 0.6, 0.6), 0.5, 1), (sample("popper"), 1.32, 0.9), (sample("explode"), 1.3, 0.55), (whistle(1500, 330, 0.5, 0.3), 1.62, 1), (sample("thud"), 2.12, 0.9)]), 0.6, 0.2)
save("flat", mix([(whistle(1700, 500, 0.24, 0.4), 0, 1), (sample("thud", 0.8), 0.22, 1.3), (drum(58, 0.5, 1.4), 0.22, 1), (kazoo(43, 0.35, 0.35), 0.3, 1), (whistle(260, 1300, 0.2, 0.7, 0.05), 1.55, 1), (sample("snap", 1.4), 1.72, 0.7), (marimba(84, 0.4), 1.74, 0.6)]), 0.35, 0.16)
save("rich", mix([(sample("coins"), 0, 0.9), (sample("coins", 1.15), 0.35, 0.8), (sample("coins", 0.92), 0.7, 0.9), (sample("coins", 1.25), 1.05, 0.7)] + [(marimba(m, 0.5), 0.05 + i * 0.075, 0.4) for i, m in enumerate((72, 76, 79, 84, 88, 91))]), 0.5, 0.18)
save("kraken", mix([(sample("roar", 1.35)[:int(1.6 * SR)] * env(int(min(1.6 * SR, len(sample("roar", 1.35)))), 0.02, 0.6), 0.1, 0.8), (sample("bubbles", 0.7), 0, 0.8), (sample("bubbles", 0.9), 0.7, 0.8), (brass(31, 1.5, (200, 420, 260, 500, 220), 0.6, 0.6, 0.05), 0.05, 1)]), 0.9, 0.3)
save("bow", mix([(brass(m, d, (900, 1700, 1500), a), t, 1) for m, d, t, a in ((67, 0.14, 0, 0.8), (67, 0.1, 0.17, 0.7), (67, 0.1, 0.29, 0.7), (72, 0.75, 0.42, 1.0), (64, 0.75, 0.42, 0.7), (55, 0.75, 0.42, 0.7), (48, 0.75, 0.42, 0.6))] + [(drum(65, 0.7, 1.0), 0.42, 1), (noise(0.8, 5000, 13000, 0.002, 0.75, 0.2), 0.42, 1)]), 0.8, 0.28)
