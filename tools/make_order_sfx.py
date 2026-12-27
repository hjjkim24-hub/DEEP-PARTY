"""선장의 명령: 방향마다 음이 다른 짧은 나무 건반 소리 (위 = 높은 도 · 오른쪽 = 솔 · 왼쪽 = 미 · 아래 = 낮은 도) → audio/sfx/order_{a,b,c,d}.wav"""
import subprocess
import numpy as np
SR = 44100
for name, f in (("a", 1046.5), ("b", 784.0), ("d", 659.3), ("c", 523.3)):
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * f * t) * np.exp(-t * 9.0)
    x += 0.32 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 26.0)
    x += 0.10 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t * 55.0)
    x += 0.06 * np.random.default_rng(3).standard_normal(n) * np.exp(-t * 160.0)
    x *= np.minimum(1.0, t / 0.002) * np.minimum(1.0, (0.42 - t) / 0.03)
    x = x / np.abs(x).max() * 10 ** (-1 / 20)
    pcm = (np.stack([x, x], 1) * 32767).astype("<i2")
    subprocess.run(["ffmpeg", "-v", "quiet", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", f"audio/sfx/order_{name}.wav"], input=pcm.tobytes(), check=True)
