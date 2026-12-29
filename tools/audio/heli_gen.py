# Hubschrauber (Christian 29.12.2026: Abwurf an Tag 10): Rotorschlaege 13 Hz + Turbine, nahtlose Schleife.
# Aufruf: python3 -I tools/audio/heli_gen.py PROJEKT
import sys, os, subprocess, tempfile, wave, numpy as np
P = sys.argv[1]; R = 44100; L = 6; N = L * R; r = np.random.default_rng(10); t = np.arange(N) / R
k = np.fft.rfftfreq(N, 1 / R)
def noise(f): x = np.fft.irfft(np.fft.rfft(r.normal(0, 1, N)) * f(k), N); return x / x.std()
low = noise(lambda f: 1 / (1 + (f / 160) ** 4) * (f / 35) ** 2 / (1 + (f / 35) ** 2))
mid = noise(lambda f: (f / 300) ** 2 / (1 + (f / 300) ** 2) / (1 + (f / 1400) ** 3))
ph = (13.0 * t) % 1.0
slap = np.exp(-ph * 9.0) * (1 - np.exp(-ph * 90))
slap *= 1 + .18 * np.sin(2 * np.pi * 6.5 * t) + .1 * np.sin(2 * np.pi * 1 / 3 * t)
tone = sum(np.sin(2 * np.pi * 13 * h * t + r.uniform(0, 6.3)) / h ** .7 for h in range(2, 9))
turb = np.sin(2 * np.pi * 612 * t) * .05 + np.sin(2 * np.pi * 918 * t) * .025
x = low * slap * 1.5 + mid * slap * .55 + tone * .16 + noise(lambda f: 1 / (1 + (f / 500) ** 2)) * .12 + turb
x = np.tanh(x * .8); x = x / np.abs(x).max() * .75
w = tempfile.mktemp(".wav")
with wave.open(w, "wb") as o: o.setnchannels(1); o.setsampwidth(2); o.setframerate(R); o.writeframes((x * 32767).astype("<i2").tobytes())
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "5", P + "/assets/audio/sfx/heli_loop_01.ogg"], check=True); os.remove(w)
print("Naht", abs(x[0] - x[-1]), "RMS", x.std())
