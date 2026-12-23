# Eisklänge (Christian 23.12.2026: „Eis am Wasser“), komplett errechnet: ice_break (Uferplatte bricht), ice_tick (Pfütze knackt),
# ice_sing (gefrorener See „singt“: hohe Töne laufen im Eis schneller als tiefe – daher das abfallende Zwitschern) + Rissbild.
# Aufruf: python3 -I tools/audio/ice_gen.py PROJEKT
import sys, os, subprocess, tempfile, wave, numpy as np
P = sys.argv[1]; R = 44100; out = P + "/assets/audio/sfx/"; r = np.random.default_rng(23)
def env(n, a, d): t = np.arange(n) / R; return np.minimum(t / a, 1) * np.exp(-t / d)
def lp(x, fc):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / R); return np.fft.irfft(f / (1 + (k / fc) ** 4), len(x))
def hp(x, fc): return x - lp(x, fc)
def room(x, sec, wet, fc):
    n = int(sec * R); ir = r.normal(0, 1, n) * np.exp(-np.arange(n) / R / (sec / 5)); ir = lp(ir, fc); ir /= np.sqrt((ir ** 2).sum()); m = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m); return np.pad(x, (0, n)) + y * wet
def save(name, x, peak):
    x = x / np.abs(x).max() * peak; f = int(.03 * R); x[-f:] *= np.linspace(1, 0, f); t = tempfile.mktemp(".wav")
    with wave.open(t, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", t, "-c:a", "libvorbis", "-q:a", "5", out + name + ".ogg"], check=True); os.remove(t); print(name, round(len(x) / R, 2), "s")
def snap(x, at, f, d, a):
    n = int(d * 9 * R); i = int(at * R); n = min(n, len(x) - i)
    if n < 10: return
    t = np.arange(n) / R; s = sum(np.sin(2 * np.pi * f * q * t + r.random() * 6) * np.exp(-t / d / q ** .5) / (k + 1) for k, q in enumerate((1, 1.47, 2.09, 2.76)))
    s += r.normal(0, 1, n) * np.exp(-t / .0025) * 1.6; x[i:i + n] += s * a
for i in range(5):
    x = np.zeros(int(1.0 * R)); n = int(.35 * R)
    x[:n] += lp(r.normal(0, 1, n), 420) * env(n, .003, .06) * 9                       # dumpfer Bruch
    t0 = 0.0
    for k in range(r.integers(7, 13)): snap(x, t0, r.uniform(700, 2600), r.uniform(.006, .03), r.uniform(.3, 1) * np.exp(-t0 * 3)); t0 += r.exponential(.045)
    n = len(x); x += hp(lp(r.normal(0, 1, n), 5200), 900) * env(n, .01, .11) * .35     # Krümel
    save("ice_break_%02d" % (i + 1), room(x, .35, .25, 3500), .8)
for i in range(6):
    x = np.zeros(int(.45 * R)); t0 = 0.0
    for k in range(r.integers(3, 7)): snap(x, t0, r.uniform(1500, 4200), r.uniform(.004, .014), r.uniform(.35, 1)); t0 += r.exponential(.028)
    n = len(x); x += hp(lp(r.normal(0, 1, n), 6500), 1500) * env(n, .004, .05) * .5
    save("ice_tick_%02d" % (i + 1), x, .7)
for i in range(6):
    n = int(2.2 * R); t = np.arange(n) / R; x = np.zeros(n)
    for k in range(1 if i % 2 else 2):
        st = int((0 if k == 0 else r.uniform(.25, .7)) * R); tt = t[:n - st]; lo = r.uniform(140, 260); hi = r.uniform(1800, 3600); tau = r.uniform(.05, .13)
        ph = 2 * np.pi * (lo * tt + (hi - lo) * tau * (1 - np.exp(-tt / tau)))
        x[st:] += (np.sin(ph) + .35 * np.sin(ph * 2.01 + 1)) * np.minimum(tt / .002, 1) * np.exp(-tt / r.uniform(.25, .5)) * (1 if k == 0 else .5)
    g = np.sin(2 * np.pi * np.cumsum(r.uniform(48, 75) * (1 + .12 * np.sin(2 * np.pi * .9 * t))) / R) * env(n, .12, .6) * .5   # Grollen
    save("ice_sing_%02d" % (i + 1), room(lp(x + g, 3800), 3.0, .9, 1600), .75)
# Rissbild: Stern aus gezackten Sprüngen mit Querrissen
import math, cairocffi as cairo
s = 512; sf = cairo.ImageSurface(cairo.FORMAT_ARGB32, s, s); c = cairo.Context(sf); c.set_line_cap(1)
def line(x, y, a, L, w):
    n = max(3, int(L / 18)); c.move_to(x, y); pts = []
    for i in range(n):
        a2 = a + r.normal(0, .32); x += math.cos(a2) * L / n; y += math.sin(a2) * L / n; c.line_to(x, y); pts.append((x, y, a2))
    c.set_source_rgba(1, 1, 1, .85); c.set_line_width(w); c.stroke(); return pts
rays = 9
for k in range(rays):
    a = 2 * math.pi * k / rays + r.uniform(-.2, .2)
    for (x, y, a2) in line(s / 2, s / 2, a, r.uniform(120, 225), r.uniform(1.6, 3.2)):
        if r.random() < .38: line(x, y, a2 + r.choice([-1, 1]) * r.uniform(.6, 1.3), r.uniform(25, 75), 1.2)
for q in (34, 78):
    for k in range(rays * 2):
        if r.random() < .6: a = 2 * math.pi * k / (rays * 2); c.arc(s / 2, s / 2, q * r.uniform(.9, 1.1), a, a + .3); c.set_source_rgba(1, 1, 1, .6); c.set_line_width(1.3); c.stroke()
g = cairo.RadialGradient(s / 2, s / 2, 2, s / 2, s / 2, 60); g.add_color_stop_rgba(0, 1, 1, 1, .55); g.add_color_stop_rgba(1, 1, 1, 1, 0); c.set_source(g); c.paint()
a = np.frombuffer(sf.get_data(), np.uint8).reshape(s, s, 4)[..., 3]
from PIL import Image
im = np.full((s, s, 4), 255, np.uint8); im[..., 3] = a; Image.fromarray(im).save(P + "/assets/textures/gen/ice_crack.png")
