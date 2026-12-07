"""곰덫 숨기는 소리: 모래에 쿵 → 스프링이 끼익 당겨지며 톱니가 딸깍딸깍 → 걸쇠가 '철컥' (쇠 울림 꼬리)
   numpy 로 합성해서 audio/sfx/trap_set.wav 로 저장 (44.1kHz 모노, 최고점 -1dB)"""
import numpy as np, scipy.io.wavfile as wf, os
SR = 44100
rng = np.random.default_rng(7)
T = 1.25
out = np.zeros(int(SR * T))

def add(sig, at):
    i = int(at * SR); n = min(len(sig), len(out) - i)
    out[i:i + n] += sig[:n]

def env(n, a, d):
    t = np.arange(n) / SR
    return np.minimum(1, t / max(a, 1e-4)) * np.exp(-t / d)

def bp_noise(n, lo, hi):
    x = rng.standard_normal(n)
    f = np.fft.rfft(x); fr = np.fft.rfftfreq(n, 1 / SR)
    f[(fr < lo) | (fr > hi)] = 0
    return np.fft.irfft(f, n)

def metal(dur, base, decay, amp=1.0, partials=(1.0, 2.76, 5.40, 8.93, 13.3)):
    n = int(dur * SR); t = np.arange(n) / SR; s = np.zeros(n)
    for k, r in enumerate(partials):
        s += np.sin(2 * np.pi * base * r * t + rng.random() * 6) * np.exp(-t / (decay / (1 + k * 0.7))) / (1 + k * 0.6)
    return s * amp

# 1) 모래에 내려앉는 둔탁한 쿵 (낮은 사인 + 걸러진 모래 소리)
n = int(0.35 * SR); t = np.arange(n) / SR
thud = np.sin(2 * np.pi * (85 - 30 * t) * t) * env(n, 0.003, 0.07) * 0.9
thud += bp_noise(n, 150, 1800) * env(n, 0.002, 0.05) * 0.5
add(thud, 0.0)
add(metal(0.3, 610, 0.05, 0.25), 0.005)             # 쇠가 모래에 닿는 짧은 울림
# 2) 스프링 당기는 끼익 (주파수가 오르는 거친 톱니 소리)
n = int(0.42 * SR); t = np.arange(n) / SR
f = 180 + 260 * (t / t[-1]) ** 1.6
ph = 2 * np.pi * np.cumsum(f) / SR
creak = (np.sign(np.sin(ph)) * 0.4 + np.sin(ph * 2.01) * 0.3) * (0.4 + 0.6 * np.abs(np.sin(2 * np.pi * 23 * t)))
creak *= np.minimum(1, t / 0.05) * np.minimum(1, (t[-1] - t) / 0.04) * 0.16
add(creak, 0.22)
# 톱니 딸깍 (점점 빨라짐)
for k, at in enumerate([0.26, 0.36, 0.44, 0.51, 0.57]):
    m = int(0.04 * SR)
    clk = bp_noise(m, 2500, 7000) * env(m, 0.0005, 0.006) * 0.55 + metal(0.04, 1900 + k * 120, 0.012, 0.25)
    add(clk, at)
# 3) 걸쇠 철컥: 큰 금속 타격 + 긴 쇠 울림 꼬리 + 낮은 몸체
add(bp_noise(int(0.05 * SR), 1500, 9000) * env(int(0.05 * SR), 0.0004, 0.01) * 1.1, 0.66)
add(metal(0.6, 410, 0.16, 0.9), 0.66)
add(metal(0.6, 1120, 0.09, 0.45, (1.0, 2.31, 3.97, 6.1)), 0.665)
n = int(0.25 * SR); t = np.arange(n) / SR
add(np.sin(2 * np.pi * 120 * t) * env(n, 0.002, 0.05) * 0.5, 0.66)
# 물속 느낌: 살짝 어둡게 (고역 감쇠) + 짧은 잔향
f = np.fft.rfft(out); fr = np.fft.rfftfreq(len(out), 1 / SR)
f *= 1 / (1 + (fr / 6500) ** 2)
out = np.fft.irfft(f, len(out))
rev = np.zeros_like(out)
for d, g in [(0.031, 0.35), (0.047, 0.28), (0.071, 0.2), (0.11, 0.12)]:
    i = int(d * SR); rev[i:] += out[:-i] * g
out = out + rev * 0.6
out *= np.minimum(1, (len(out) - np.arange(len(out))) / (0.08 * SR))
out = out / np.abs(out).max() * 10 ** (-1 / 20)
dst = os.path.join(os.path.dirname(__file__), "../../audio/sfx/trap_set.wav")
wf.write(dst, SR, (out * 32767).astype(np.int16))
print("saved", dst)
