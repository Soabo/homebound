# Bienenstock von innen (Christian 23.12.2026, „Das letzte Volk“), errechnet: viele leicht verstimmte Fluegel, tief und warm,
# durch Holz gehoert. Nahtlose Schleife (alle Schwingungen passen genau in die Laenge). Aufruf: python3 -I tools/audio/bees_gen.py PROJEKT
import sys, os, subprocess, tempfile, wave, numpy as np
P = sys.argv[1]; R = 44100; L = 14; N = L * R; r = np.random.default_rng(1998); t = np.arange(N) / R
x = np.zeros(N)
cyc = lambda f: round(f * L) / L          # Frequenz, die genau in die Schleife passt
for b in range(70):
    f = cyc(r.normal(208, 13)); ph = np.zeros(N)
    for k in range(3):                     # langsames Schwanken der Tonhoehe
        m = r.integers(1, 26) / L; ph += r.uniform(.6, 2.6) * np.sin(2 * np.pi * m * t + r.uniform(0, 6.3))
    p = 2 * np.pi * f * t + ph + r.uniform(0, 6.3)
    v = sum(np.sin(h * p + r.uniform(0, 6.3)) * a for h, a in [(1, 1), (2, .62), (3, .3), (4, .2), (5, .1), (6, .06)])
    am = 1 + .55 * np.sin(2 * np.pi * r.integers(1, 40) / L * t + r.uniform(0, 6.3))
    x += v * am * r.uniform(.4, 1)
# Krabbeln: leises Knistern tausender Beine, ringfoermig gefiltert (bleibt nahtlos)
n = r.normal(0, 1, N); F = np.fft.rfft(n); k = np.fft.rfftfreq(N, 1 / R)
n = np.fft.irfft(F * (k / 1800) ** 2 / (1 + (k / 1800) ** 2) / (1 + (k / 5200) ** 4), N); n /= n.std()
g = np.abs(np.fft.irfft(np.fft.rfft(r.normal(0, 1, N)) / (1 + (k / 14) ** 4), N)); g /= g.max()
x = x / x.std() + n * g ** 2 * .35
# Holzkasten: Buckel bei 190 und 420 Hz, oben dumpf
X = np.fft.rfft(x); H = (1 + 1.6 * np.exp(-((k - 195) / 60) ** 2) + .9 * np.exp(-((k - 420) / 90) ** 2)) / (1 + (k / 1500) ** 2.2) * (k / 90) ** 2 / (1 + (k / 90) ** 2)
x = np.fft.irfft(X * H, N); x *= 1 + .16 * np.sin(2 * np.pi * 3 / L * t); x = x / np.abs(x).max() * .6
w = tempfile.mktemp(".wav")
with wave.open(w, "wb") as o: o.setnchannels(1); o.setsampwidth(2); o.setframerate(R); o.writeframes((x * 32767).astype("<i2").tobytes())
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "5", P + "/assets/audio/sfx/bee_hum_01.ogg"], check=True); os.remove(w)
print("Sprung an der Naht:", abs(x[0] - x[-1]), "RMS", x.std())
