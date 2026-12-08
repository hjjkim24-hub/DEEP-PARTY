"""미니게임 대기 화면 음악 (합성, 2026-12-08): 진지하고 비장한 D 단조 행진.
   96 BPM · 16 마디(40 초) 반복. 현의 8분음 스타카토 반복 + 금관 같은 화음이 마디마다 부풀고 +
   큰북(타이코) 리듬 + 뒤 8 마디에 솟아오르는 호른 선율 + 끝에서 심벌 스웰로 다시 처음으로.
   python3 tools/music/mg_intro_epic.py → audio/music/mg_intro.ogg"""
import numpy as np, os, subprocess, scipy.io.wavfile as wf
from scipy.signal import fftconvolve, butter, sosfilt

SR = 44100
BPM = 96.0
BEAT = 60.0 / BPM
BARS = 16
L = BARS * 4 * BEAT
N = int(L * SR)
TAIL = int(3.0 * SR)
rng = np.random.default_rng(5)
out = np.zeros((N + TAIL, 2))

def midi(m): return 440.0 * 2 ** ((m - 69) / 12)
def lp(x, fc, o=2): return sosfilt(butter(o, fc, 'low', fs=SR, output='sos'), x, axis=0)
def hp(x, fc, o=2): return sosfilt(butter(o, fc, 'high', fs=SR, output='sos'), x, axis=0)

def put(sig, at, pan=0.5, gain=1.0):
    s0 = int(at * SR); e = min(N + TAIL, s0 + len(sig))
    if e <= s0: return
    out[s0:e, 0] += sig[:e - s0] * gain * np.sqrt(1 - pan)
    out[s0:e, 1] += sig[:e - s0] * gain * np.sqrt(pan)

def saw(f, dur, harm=14, det=(0.997, 1.0, 1.004)):
    t = np.arange(int(dur * SR)) / SR
    s = np.zeros_like(t)
    for d in det:
        for h in range(1, harm + 1):
            s += np.sin(2 * np.pi * f * d * h * t + h) / h
    return s / len(det)

# 화음 진행 (마디마다): Dm Dm B♭ B♭ C C A A (×2)
PROG = [("Dm", 38, [50, 53, 57, 62]), ("Dm", 38, [50, 53, 57, 62]), ("Bb", 34, [46, 50, 53, 58]), ("Bb", 34, [46, 50, 53, 58]),
        ("C", 36, [48, 52, 55, 60]), ("C", 36, [48, 52, 55, 60]), ("A", 33, [45, 49, 52, 57]), ("A", 33, [45, 49, 52, 57])] * 2

for bar, (_, root, chord) in enumerate(PROG):
    b0 = bar * 4 * BEAT
    # ── 현 오스티나토: 8분음 스타카토 (근음 · 옥타브 · 5도), 빠르게 끊김
    pat = [0, 12, 7, 12, 0, 12, 7, 15] if bar % 2 == 0 else [0, 12, 7, 12, 0, 10, 12, 7]
    for k, iv in enumerate(pat):
        f = midi(root + 12 + iv)
        n = saw(f, BEAT * 0.45, harm=10)
        env = np.exp(-np.arange(len(n)) / SR / 0.09) * np.minimum(1, np.arange(len(n)) / (0.004 * SR))
        acc = 1.0 if k % 4 == 0 else 0.7
        put(lp(n * env, 2600), b0 + k * BEAT * 0.5, pan=0.35 + 0.3 * (k % 2), gain=0.05 * acc)
    # ── 금관 화음: 마디 첫 박에 부풀었다가 유지 (어둡고 두꺼운 소리)
    dur = 4 * BEAT
    t = np.arange(int((dur + 0.4) * SR)) / SR
    env = np.minimum(1, t / 0.12) * (0.75 + 0.25 * np.exp(-t / 0.35)) * np.clip((dur + 0.4 - t) / 0.4, 0, 1)
    br = np.zeros_like(t)
    for m in chord:
        br += saw(midi(m), dur + 0.4, harm=12)[:len(t)]
    br = lp(br * env, 1400 if bar < 8 else 1900)
    put(br, b0, pan=0.5, gain=0.022 if bar < 8 else 0.03)
    # 낮은 저음 (근음 옥타브 아래)
    bass = saw(midi(root - 12), dur, harm=6)
    bt = np.arange(len(bass)) / SR
    put(lp(bass * np.minimum(1, bt / 0.03) * (0.6 + 0.4 * np.exp(-bt / 0.5)), 500), b0, gain=0.05)
    # ── 큰북: 1 박 쿵, 3 박 쿵, 짝수 마디 끝 쿵쿵
    hits = [0, 2] + ([3, 3.5] if bar % 2 == 1 else [])
    for hb in hits:
        n = int(1.2 * SR); tt = np.arange(n) / SR
        big = hb in (0,)
        f0 = 62 if big else 75
        drum = np.sin(2 * np.pi * (f0 - 25 * np.minimum(tt, 0.2)) * tt) * np.exp(-tt / (0.38 if big else 0.25))
        drum += lp(rng.standard_normal(n), 900) * np.exp(-tt / 0.03) * 0.5
        put(drum, b0 + hb * BEAT, gain=0.26 if big else 0.18)
    # 둘째 박 · 넷째 박 가죽 두드림 (높은 북)
    for hb in (1, 3):
        n = int(0.25 * SR); tt = np.arange(n) / SR
        rim = lp(hp(rng.standard_normal(n), 400), 4000) * np.exp(-tt / 0.04) + np.sin(2 * np.pi * 190 * tt) * np.exp(-tt / 0.06)
        put(rim, b0 + hb * BEAT, pan=0.6, gain=0.05)

# ── 호른 선율 (뒤 8 마디): D-F-A-D' / C-E-G-C' 식으로 솟아오름, 비브라토
MEL = [(8, 0, 2, 62), (8, 2, 1, 65), (8, 3, 1, 69), (9, 0, 4, 74),
       (10, 0, 2, 70), (10, 2, 2, 69), (11, 0, 4, 65),
       (12, 0, 2, 67), (12, 2, 1, 69), (12, 3, 1, 72), (13, 0, 4, 76),
       (14, 0, 2, 73), (14, 2, 1, 72), (14, 3, 1, 69), (15, 0, 4, 69)]
for bar, beat, dur, m in MEL:
    d = dur * BEAT
    t = np.arange(int((d + 0.3) * SR)) / SR
    f = midi(m) * (1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t / 0.4))
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = sum(np.sin(ph * h + h) / h ** 1.3 for h in range(1, 9))
    env = np.minimum(1, t / 0.07) * np.clip((d + 0.3 - t) / 0.3, 0, 1)
    put(lp(s * env, 2200), (bar * 4 + beat) * BEAT, pan=0.55, gain=0.05)

# ── 끝 두 마디: 심벌 스웰 (다시 처음으로 넘어가는 힘)
n = int(2 * 4 * BEAT * SR); tt = np.arange(n) / SR
sw = hp(rng.standard_normal((n, 2)), 3000) * (tt / tt[-1])[:, None] ** 3
s0 = int(14 * 4 * BEAT * SR)
out[s0:s0 + n] += sw * 0.02
# 첫 박 심벌 충돌 (반복 첫머리)
n = int(2.5 * SR); tt = np.arange(n) / SR
crash = hp(rng.standard_normal((n, 2)), 2500) * np.exp(-tt / 0.8)[:, None]
out[:n] += crash * 0.022

# ── 잔향 (넓은 홀)
ir_n = int(2.2 * SR); it = np.arange(ir_n) / SR
for ch in range(2):
    ir = lp(rng.standard_normal(ir_n) * np.exp(-it / 0.55), 4500)
    ir /= np.sqrt((ir ** 2).sum())
    wet = fftconvolve(out[:, ch], ir)[:N + TAIL]
    out[:, ch] = out[:, ch] * 0.8 + wet * 0.35
loop = out[:N].copy()
loop[:TAIL] += out[N:N + TAIL]
loop = hp(loop, 28)
loop /= np.abs(loop).max()
loop *= 10 ** (-1.5 / 20)
here = os.path.dirname(os.path.abspath(__file__))
wav = "/tmp/mg_intro_epic.wav"
wf.write(wav, SR, (loop * 32767).astype(np.int16))
dst = os.path.join(here, "../../audio/music/mg_intro.ogg")
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-af", "loudnorm=I=-17:TP=-1.5", "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
print("saved", dst, round(L, 1), "s")
