"""Weihnachtslieder für das Funkgerät und für den Wald (Christian 20.12.2026: „die Radioansagen und die Lieder“).
Alte, gemeinfreie Melodien (Stille Nacht 1818, O Tannenbaum, Morgen kommt der Weihnachtsmann), hier selbst gespielt:
 - carol_<lied>_01.ogg  : wie aus einem alten Mittelwellenradio (Harmonium, dünn, Rauschen, leichtes Leiern)
 - carol_far_NN.ogg     : gesummt von ein paar Stimmen, weit weg (Sternsinger im Wald, für Unease „carol_far“)
Aufruf: python3 tools/audio/carols.py"""
import os, subprocess, tempfile, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/sfx")
N = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

def freq(name):
    # "G", "C'", "B," (Komma = Oktave tiefer, Apostroph = höher); Grundton C4
    semi = N[name[0]] + 12 * name.count("'") - 12 * name.count(",")
    return 261.63 * 2 ** (semi / 12.0)

SONGS = {
 "stille_nacht": (0.36, "G3 A1 G2 E6 G3 A1 G2 E6 D'4 D'2 B6 C'4 C'2 G6 A4 A2 C'3 B1 A2 G3 A1 G2 E6 A4 A2 C'3 B1 A2 G3 A1 G2 E6 "
                        "D'4 D'2 F'3 D'1 B2 C'6 E'6 C'3 G1 E2 G3 F1 D2 C10"),
 "o_tannenbaum": (0.27, "G2 C'3 C'1 C'4 D'4 E'3 E'1 E'6 E'2 D'2 E'2 F'4 B4 D'4 C'6 "
                        "G'2 G'2 E'2 A'6 G'2 G'2 F'2 F'6 F'2 F'2 D'2 G'6 F'2 F'2 E'2 E'6 "
                        "G2 C'3 C'1 C'4 D'4 E'3 E'1 E'6 E'2 D'2 E'2 F'4 B4 D'4 C'8"),
 "weihnachtsmann": (0.3, "C2 C2 G2 G2 A2 A2 G4 F2 F2 E2 E2 D2 D2 C4 G2 G2 F2 F2 E2 E2 D4 G2 G2 F2 F2 E2 E2 D4 "
                         "C2 C2 G2 G2 A2 A2 G4 F2 F2 E2 E2 D2 D2 C6"),
}

def parse(s):
    out = []
    for tok in s.split():
        i = 1
        while i < len(tok) and tok[i] in "',":
            i += 1
        out.append((tok[:i], float(tok[i:])))
    return out

def tone(f, dur, kind, rng):
    n = int(dur * SR)
    t = np.arange(n) / SR
    if kind == "radio":
        # Harmonium: ein paar Obertöne, leichtes Schweben
        y = sum(a * np.sin(2 * np.pi * f * k * t * (1 + d)) for k, a, d in [(1, 1.0, 0), (2, 0.5, 0.001), (3, 0.28, -0.001), (4, 0.12, 0.002), (0.5, 0.25, 0)])
        att, rel = 0.04, 0.09
    else:
        # gesummte Stimmen: drei leicht verstimmte, mit Vibrato, weicher Einsatz
        y = np.zeros(n)
        for _ in range(4):
            det = 1 + rng.normal(0, 0.006)
            vib = 1 + 0.006 * np.sin(2 * np.pi * rng.uniform(4.5, 6.0) * t + rng.uniform(0, 6))
            ph = 2 * np.pi * np.cumsum(f * det * vib) / SR
            y += np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)
        att, rel = 0.12, 0.2
    env = np.minimum(1, t / att) * np.minimum(1, (dur - t) / rel).clip(0, 1)
    return y * env

def render(song, kind, seed, transpose=0):
    rng = np.random.default_rng(seed)
    unit, notes = SONGS[song]
    if kind != "radio":
        unit *= 1.25
    parts = [tone(freq(nm) * 2 ** (transpose / 12.0), d * unit, kind, rng) for nm, d in parse(notes)]
    y = np.concatenate(parts)
    y /= np.abs(y).max()
    if kind == "radio":
        # leiern, Mittelwelle (300–2600 Hz), Rauschen, Knacken, Ein-/Ausblenden
        t = np.arange(len(y)) / SR
        wow = 1 + 0.004 * np.sin(2 * np.pi * 0.6 * t) + 0.002 * np.sin(2 * np.pi * 3.1 * t)
        idx = np.clip(np.cumsum(wow), 0, len(y) - 1)
        y = np.interp(idx, np.arange(len(y)), y)
        y = sosfilt(butter(4, [320, 2600], "bandpass", fs=SR, output="sos"), y)
        y = np.tanh(y * 2.2) * 0.6
        noise = sosfilt(butter(2, [500, 5000], "bandpass", fs=SR, output="sos"), rng.normal(0, 1, len(y)))
        fade = 0.75 + 0.25 * np.sin(2 * np.pi * 0.11 * t + 1.0)       # Empfang schwankt
        y = y * fade + noise * 0.05 * (1.2 - fade)
        for _ in range(int(len(y) / SR * 0.5)):
            k = rng.integers(0, len(y) - 40)
            y[k:k + 30] += rng.normal(0, 0.25, 30) * np.hanning(30)
    else:
        # weit weg: dumpf, verhallt
        y = sosfilt(butter(2, [180, 1500], "bandpass", fs=SR, output="sos"), y)
        out = y.copy()
        for delay, g in [(0.071, 0.5), (0.113, 0.42), (0.167, 0.35), (0.241, 0.28), (0.353, 0.2), (0.51, 0.14)]:
            d = int(delay * SR)
            out[d:] += y[:-d] * g
        y = out
    n = len(y)
    f = int(1.5 * SR)
    y[:f] *= np.linspace(0, 1, f)
    y[-f:] *= np.linspace(1, 0, f)
    return y / np.abs(y).max() * 0.7

def save(y, name):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        w = wave.open(tf.name, "wb")
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes()); w.close()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tf.name, "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, name)], check=True)
        os.unlink(tf.name)
    print(name, "%.1f s" % (len(y) / SR))

if __name__ == "__main__":
    for i, s in enumerate(SONGS):
        save(render(s, "radio", 10 + i), "carol_%s_01.ogg" % s)
    save(render("stille_nacht", "far", 31, -3), "carol_far_01.ogg")
    save(render("o_tannenbaum", "far", 32, -5), "carol_far_02.ogg")
    save(render("weihnachtsmann", "far", 33, -2), "carol_far_03.ogg")
