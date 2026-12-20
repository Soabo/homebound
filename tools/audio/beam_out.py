"""Wegbeam-Klänge (Christian 20.12.2026: „immer der gleiche Sound – mach ein paar neue, die dem jetzigen kaum ähneln“).
Der alte Klang war ein hochgepitchtes Rauschen + Signalton. Hier sechs ganz verschiedene, selbst erzeugte Klänge:
 01 Sog (Luft wird weggerissen, dann ein trockener Schnapper)     02 tiefer Schlag mit fallendem Ton
 03 gläsernes Klirren, das nach oben wegkippt                      04 Knisterschauer mit dumpfem Nachdruck
 05 Implosion: anschwellendes Fauchen, bricht ab, Klick            06 wabernder, fallender Summton mit Nachhall
Aufruf: python3 tools/audio/beam_out.py  → assets/audio/sfx/beam_out_01..06.ogg"""
import os, subprocess, tempfile, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/sfx")
rng = np.random.default_rng(2012)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def filt(x, lo=None, hi=None, order=4):
    if lo and hi:
        sos = butter(order, [lo, hi], "bandpass", fs=SR, output="sos")
    elif lo:
        sos = butter(order, lo, "highpass", fs=SR, output="sos")
    else:
        sos = butter(order, hi, "lowpass", fs=SR, output="sos")
    return sosfilt(sos, x)


def sweep_noise(sec, f0, f1, q=0.35):
    """Rauschen durch einen wandernden Bandpass (blockweise)."""
    n = int(SR * sec)
    src = rng.standard_normal(n + 2048)
    out = np.zeros(n)
    block = 1024
    win = np.hanning(block * 2)
    for i in range(0, n, block):
        f = f0 * (f1 / f0) ** (i / n)
        seg = src[i:i + block * 2]
        seg = filt(seg, f * (1 - q), min(f * (1 + q), SR * 0.45), 2) * win[:len(seg)]
        end = min(i + block * 2, n)
        out[i:end] += seg[:end - i]
    return out


def echo(x, delay, gain, times=4, lp=3500):
    tail = int(SR * delay * times)
    y = np.concatenate([x, np.zeros(tail)])
    cur = x.copy()
    for k in range(1, times + 1):
        cur = filt(cur, hi=lp) * gain
        off = int(SR * delay * k)
        y[off:off + len(cur)] += cur
    return y


def click(sec=0.012, f=2600):
    tt = t(sec)
    return np.sin(2 * np.pi * f * tt) * np.exp(-tt * 380)


def s01():
    x = sweep_noise(0.55, 300, 5200) * np.linspace(0.05, 1, int(SR * 0.55)) ** 2.2
    snap = np.concatenate([np.zeros(len(x) - 200), click(0.03, 1800) * 2.2, np.zeros(1)])[:len(x) + 1200]
    x = np.concatenate([x, np.zeros(len(snap) - len(x))]) + snap
    return echo(x, 0.07, 0.3, 3)


def s02():
    tt = t(0.9)
    f = 190 * np.exp(-tt * 3.2) + 34
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 4.0)
    thump = filt(rng.standard_normal(len(tt)), hi=240) * np.exp(-tt * 22) * 3.0
    return body + thump


def s03():
    tt = t(0.8)
    x = np.zeros(len(tt))
    for k in range(9):
        f0 = rng.uniform(1900, 5200)
        start = rng.uniform(0, 0.16)
        m = tt >= start
        tl = tt[m] - start
        fr = f0 * (1 + tl * rng.uniform(0.5, 1.6))
        x[m] += np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-tl * rng.uniform(7, 14)) * rng.uniform(0.4, 1.0)
    return echo(x, 0.045, 0.35, 4, 6000)


def s04():
    n = int(SR * 0.7)
    x = np.zeros(n)
    pos = 0
    while pos < int(SR * 0.42):
        c = click(rng.uniform(0.003, 0.01), rng.uniform(1200, 5200)) * rng.uniform(0.3, 1.0)
        x[pos:pos + len(c)] += c
        pos += int(SR * rng.uniform(0.004, 0.03))
    tt = t(0.7)
    sub = np.sin(2 * np.pi * 52 * tt) * np.clip((tt - 0.38) * 14, 0, 1) * np.exp(-np.clip(tt - 0.38, 0, None) * 9) * 1.6
    return filt(x, lo=700) + sub


def s05():
    x = sweep_noise(0.42, 900, 240, 0.6) * np.linspace(0.02, 1, int(SR * 0.42)) ** 3
    gap = np.zeros(int(SR * 0.05))
    return np.concatenate([x, gap, click(0.02, 900) * 1.8, np.zeros(int(SR * 0.15))])


def s06():
    tt = t(1.0)
    f = 520 * np.exp(-tt * 1.9) + 70
    car = np.sin(2 * np.pi * np.cumsum(f) / SR)
    ring = np.sin(2 * np.pi * (31 + 22 * np.sin(2 * np.pi * 3.1 * tt)) * tt)
    x = car * ring * np.exp(-tt * 3.0)
    return echo(filt(x, hi=2600), 0.11, 0.42, 4, 1800)


def save(name, x):
    x = np.asarray(x, dtype=np.float64)
    fade = int(SR * 0.004)
    x[:fade] *= np.linspace(0, 1, fade)
    x[-fade * 6:] *= np.linspace(1, 0, fade * 6)
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.82
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        w = wave.open(f.name, "wb")
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes()); w.close()
        dst = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f.name, "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
        os.unlink(f.name)
    print(name, "%.2f s" % (len(x) / SR))


if __name__ == "__main__":
    for i, fn in enumerate([s01, s02, s03, s04, s05, s06], 1):
        save("beam_out_%02d" % i, fn())
