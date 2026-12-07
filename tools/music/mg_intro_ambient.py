"""미니게임 대기 화면 음악 (새 곡, 합성): 깊은 바닷속 같은 느린 D 단조 앰비언트.
   낮은 지속음 + 천천히 바뀌는 현악 패드 (Dm - B♭ - Gm - A) + 드문드문 울리는 종소리 선율 +
   화음이 바뀔 때 먼 북소리 + 옅은 물결 소리. 64 초가 끊김 없이 이어지게 꼬리를 앞에 겹침.
   python3 tools/music/mg_intro_ambient.py → audio/music/mg_intro.ogg"""
import numpy as np, os, subprocess, scipy.io.wavfile as wf
from scipy.signal import fftconvolve, butter, sosfilt

SR = 44100
L = 64.0                     # 한 바퀴 길이 (초)
N = int(SR * L)
TAIL = int(SR * 6)
rng = np.random.default_rng(11)
t = np.arange(N + TAIL) / SR
out = np.zeros((N + TAIL, 2))

def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)

def lp(x, fc, order=2):
    return sosfilt(butter(order, fc, 'low', fs=SR, output='sos'), x, axis=0)

def hp(x, fc, order=2):
    return sosfilt(butter(order, fc, 'high', fs=SR, output='sos'), x, axis=0)

# 화음 (8 초씩, 두 바퀴): Dm, B♭, Gm, A(sus→A)
CH = [[50, 57, 62, 65, 69], [46, 53, 58, 62, 65], [43, 50, 55, 58, 62], [45, 52, 57, 61, 64]]
SEG = 8.0
# ── 패드: 줄 소리처럼 배음을 깎은 톱니파 3 겹 (조금씩 어긋나게) · 느린 일렁임
pad = np.zeros((N + TAIL, 2))
for i in range(int(L / SEG)):
    notes = CH[i % 4]
    st, en = i * SEG, (i + 1) * SEG
    s0, s1 = int((st - 1.5) * SR) if i else 0, int((en + 2.5) * SR)
    s0 = max(0, s0); s1 = min(N + TAIL, s1)
    tt = t[s0:s1]
    env = np.clip((tt - (st - 1.5)) / 2.5, 0, 1) * np.clip(((en + 2.5) - tt) / 3.0, 0, 1)
    env = env ** 1.5
    for m in notes:
        f = midi(m)
        for ch, det in ((0, -0.004), (1, 0.004)):
            sig = np.zeros_like(tt)
            for d in (1 - 0.003, 1.0, 1 + 0.0035):
                ff = f * d * (1 + det)
                for h in range(1, 9):
                    sig += np.sin(2 * np.pi * ff * h * tt + h * 0.7 + d * 3) / h * np.exp(-h * 0.33)
            pad[s0:s1, ch] += sig * env * (0.55 if m < 52 else 0.32)
lfo = 0.75 + 0.25 * np.sin(2 * np.pi * t / 9.0)
pad *= lfo[:, None]
pad = lp(pad, 1300, 2)
out += pad * 0.05
# ── 낮은 지속음 (D) + 아주 느린 맥박
drone = np.sin(2 * np.pi * midi(26) * t) + 0.35 * np.sin(2 * np.pi * midi(38) * t + 0.3)
drone *= 0.8 + 0.2 * np.sin(2 * np.pi * t / 16.0)
out += np.stack([drone, drone], 1) * 0.11
# ── 먼 북 (화음이 바뀔 때 한 번, 그 사이 약하게 한 번)
for i in range(int(L / SEG) * 2):
    at = i * SEG / 2
    n = int(1.6 * SR); s0 = int(at * SR)
    tt = np.arange(n) / SR
    amp = 1.0 if i % 2 == 0 else 0.45
    hit = np.sin(2 * np.pi * (55 - 18 * tt) * tt) * np.exp(-tt / 0.45) * amp
    hit += lp(rng.standard_normal(n), 300) * np.exp(-tt / 0.08) * 0.4 * amp
    e = min(N + TAIL, s0 + n)
    out[s0:e] += np.stack([hit[:e - s0]] * 2, 1) * 0.22
# ── 종소리 선율 (D 단조 5 음계, 드문드문) : FM 종
SCALE = [62, 65, 67, 69, 72, 74, 77]
mel_t = 2.0
while mel_t < L - 1.0:
    m = SCALE[rng.integers(len(SCALE))]
    f = midi(m)
    n = int(4.0 * SR); s0 = int(mel_t * SR)
    tt = np.arange(n) / SR
    idx = 2.2 * np.exp(-tt / 0.5)
    bell = np.sin(2 * np.pi * f * tt + idx * np.sin(2 * np.pi * f * 3.5 * tt)) * np.exp(-tt / 1.4)
    bell += 0.3 * np.sin(2 * np.pi * f * 2.0 * tt) * np.exp(-tt / 0.7)
    pan = rng.uniform(0.25, 0.75)
    e = min(N + TAIL, s0 + n)
    seg = bell[:e - s0] * 0.075
    out[s0:e, 0] += seg * (1 - pan)
    out[s0:e, 1] += seg * pan
    mel_t += rng.choice([2.0, 3.0, 4.0, 4.0, 6.0])
# ── 물결 소리 (걸러진 잡음이 천천히 밀려왔다 빠짐)
wn = lp(hp(rng.standard_normal((N + TAIL, 2)), 200), 1500)
wn *= (0.5 + 0.5 * np.sin(2 * np.pi * t / 7.0 + np.array([0, 1.3])[None, :] * 1.0)[:, :] if False else (0.5 + 0.5 * np.sin(2 * np.pi * t / 7.0))[:, None])
out += wn * 0.012
# ── 잔향 (3 초 꼬리, 좌우 다르게)
ir_n = int(3.2 * SR)
it = np.arange(ir_n) / SR
for ch in range(2):
    ir = rng.standard_normal(ir_n) * np.exp(-it / 0.9)
    ir = lp(ir, 3500)
    ir /= np.sqrt((ir ** 2).sum())
    wet = fftconvolve(out[:, ch], ir)[:N + TAIL]
    out[:, ch] = out[:, ch] * 0.7 + wet * 0.55
# ── 끊김 없는 반복: 꼬리를 앞에 겹침
loop = out[:N].copy()
loop[:TAIL] += out[N:N + TAIL]
loop = hp(loop, 30)
loop /= np.abs(loop).max()
loop *= 10 ** (-2.0 / 20)
here = os.path.dirname(os.path.abspath(__file__))
wav = "/tmp/mg_intro_ambient.wav"
wf.write(wav, SR, (loop * 32767).astype(np.int16))
dst = os.path.join(here, "../../audio/music/mg_intro.ogg")
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-af", "loudnorm=I=-19:TP=-2", "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
print("saved", dst)
