# Fledermäuse stieben auf (Christian 23.12.2026), errechnet: viele schnelle, weiche Flügelschläge + feines Zirpen.
# Aufruf: python3 -I tools/audio/bats_gen.py PROJEKT
import sys, os, subprocess, tempfile, wave, numpy as np
P = sys.argv[1]; R = 44100; out = P + "/assets/audio/sfx/"; r = np.random.default_rng(814)
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / R); return np.fft.irfft(f / (1 + (k / hi) ** 4) * (k / lo) ** 2 / (1 + (k / lo) ** 2), len(x))
for v in range(3):
    n = int(3.2 * R); x = np.zeros(n)
    for b in range(10):
        t = r.uniform(0, .8); end = t + r.uniform(1.0, 1.9); rate = r.uniform(11, 15); g = r.uniform(.35, 1)
        while t < min(end, 3.0):
            m = int(.034 * R); i = int(t * R); e = np.sin(np.pi * np.arange(m) / m) ** 1.6
            k = max(0, 1 - abs((t - (end - .9)) / 1.1)) * .8 + .2
            if i + m < n: x[i:i + m] += band(r.normal(0, 1, m), 260, 1900) * e * g * k
            t += 1 / rate * r.uniform(.85, 1.15)
        for s in range(r.integers(1, 4)):
            m = int(r.uniform(.012, .035) * R); i = int(r.uniform(.05, 2.2) * R); q = np.arange(m) / R; f0 = r.uniform(7500, 10500)
            x[i:i + m] += np.sin(2 * np.pi * (f0 * q - r.uniform(20, 70) * 1000 * q * q)) * np.sin(np.pi * np.arange(m) / m) * r.uniform(.03, .10)
    ir = r.normal(0, 1, int(.9 * R)) * np.exp(-np.arange(int(.9 * R)) / R / .2); ir = band(ir, 200, 2600); ir /= np.sqrt((ir ** 2).sum())
    L = n + len(ir); y = np.pad(x, (0, len(ir))) + np.fft.irfft(np.fft.rfft(x, L) * np.fft.rfft(ir, L), L) * .35
    y = y / np.abs(y).max() * .7; y[-2000:] *= np.linspace(1, 0, 2000)
    t = tempfile.mktemp(".wav")
    with wave.open(t, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", t, "-c:a", "libvorbis", "-q:a", "5", out + "bats_flush_%02d.ogg" % (v + 1)], check=True); os.remove(t)
