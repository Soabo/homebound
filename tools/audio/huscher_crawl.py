# Der Huscher ums Haus (Christian 24.12.2026: „man soll klar erkennen, dass da einer ums Haus rumkriecht … man weiß immer, wo er gerade ist“).
# Baut aus vorhandenen Aufnahmen seine eigenen Geräusche:
#   scurrier_hand_01..08  – eine Hand setzt auf: weicher Ballen + ganz kurz danach die Nägel (0,25 s)
#   scurrier_brush_01     – der Körper streift an den Balken entlang (nahtlose Schleife, wandert mit ihm)
# Aufruf: python3 -I tools/audio/huscher_crawl.py   (im Projektordner)
import subprocess, numpy as np, os
SR = 44100
A = "assets/audio/"


def load(p):
	r = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout
	return np.frombuffer(r, np.float32).astype(np.float64)


def save(p, x, peak):
	x = x / max(np.abs(x).max(), 1e-9) * peak
	subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", p], input=x.astype(np.float32).tobytes())


def band(x, lo, hi):
	X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
	g = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) * 1 / (1 + (f / hi) ** 4)
	return np.fft.irfft(X * g, len(x))


def speed(x, k):
	i = np.arange(0, len(x) - 1, k)
	return np.interp(i, np.arange(len(x)), x)


def onset(x, thr=0.12):
	e = np.abs(x); i = int(np.argmax(e > e.max() * thr))
	return max(i - int(0.004 * SR), 0)


rng = np.random.default_rng(24)
pads = [A + "steps/wood/sneak_%02d.ogg" % i for i in range(1, 25)]
pads = [p for p in pads if os.path.exists(p)]
taps = [A + "sfx/creature_window_tap_%02d.ogg" % i for i in range(1, 11)]
n = int(0.26 * SR)
for k in range(8):
	pad = load(pads[k % len(pads)]); pad = speed(pad, rng.uniform(0.92, 1.08)); pad = pad[onset(pad):][:n]
	pad = np.pad(pad, (0, n - len(pad)))
	pad = band(pad, 70, 1500); pad /= np.abs(pad).max()
	pad *= np.exp(-np.arange(n) / SR / 0.075)
	out = pad * 0.9
	# Nägel: zwei, drei winzige Klicks kurz nach dem Ballen
	src = load(taps[k % len(taps)]); src = band(src, 1300, 7500)
	o = onset(src, 0.3)
	click = src[o:o + int(0.028 * SR)]; click = click / np.abs(click).max() * np.exp(-np.arange(len(click)) / SR / 0.007)
	t = 0.016
	for c in range(rng.integers(2, 4)):
		q = speed(click, rng.uniform(0.95, 1.35)); i = int(t * SR)
		out[i:i + len(q)] += q * rng.uniform(0.28, 0.5)
		t += rng.uniform(0.010, 0.022)
	out[-400:] *= np.linspace(1, 0, 400)
	save(A + "sfx/scurrier_hand_%02d.ogg" % (k + 1), out, 0.85)

# Streifen: aus dem Wand-Schleifen der Kreatur, ohne Spitzen, gleichmäßig, leicht pulsierend im Takt der Schritte
parts = []
for i in [1, 3, 6, 7]:
	x = band(load(A + "sfx/creature_wall_drag_%02d.ogg" % i), 260, 5200)[int(0.35 * SR):-int(0.6 * SR)]
	env = np.sqrt(np.convolve(x ** 2, np.ones(4096) / 4096, "same")) + 1e-4
	x = np.tanh(x / env * 0.6)
	parts.append(x)
fade = int(0.25 * SR)
loop = parts[0]
w = np.sin(np.linspace(0, np.pi / 2, fade))
for x in parts[1:]:
	loop = np.concatenate([loop[:-fade], loop[-fade:] * w[::-1] + x[:fade] * w, x[fade:]])
head = loop[:fade].copy()
loop[-fade:] = loop[-fade:] * w[::-1] + head * w
loop = loop[fade:]
tt = np.arange(len(loop)) / SR
cyc = round(len(loop) / SR / 0.62)
loop *= 0.72 + 0.28 * np.sin(2 * np.pi * cyc * tt / (len(loop) / SR)) ** 2
save(A + "sfx/scurrier_brush_01.ogg", loop, 0.7)
print("fertig", len(loop) / SR)
