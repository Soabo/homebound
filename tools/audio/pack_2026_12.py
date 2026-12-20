"""Bereitet die Klänge der Wunschliste 12/2026 auf (Christian 20.12.2026, erstes Soundpack: 101 Dateien, 26 Klänge).
Dateinamen wie in der Liste: <id>_NN.mp3  ->  assets/audio/sfx/<id>_NN.ogg
Christians Wünsche: (1) „Manche Sounds haben ein Rauschen … bitte entferne das.“  (2) „dass viele … zu gleich klingen. Du kannst
die Sounddateien gerne selbst verändern (strecken, Höhe ändern, Geschwindigkeit anpassen)“.
Was hier passiert:
  - Rauschen: Rauschprofil aus den leisen Stellen ZWISCHEN den Ereignissen, weich abgezogen (nur wenn es solche Stellen gibt und sie
    rauschen); Stille vorn/hinten weg, kurze Blenden.
  - Abwechslung: jede Aufnahme bekommt je nach Nummer eine eigene Tonhöhe/ein eigenes Tempo (rubberband, getrennt einstellbar) und
    eine Klangfarbe; zu JEDER Aufnahme entsteht zusätzlich eine zweite, deutlich andere Fassung (aus 4 Lieferungen werden 8 Dateien).
    Doppelt gelieferte Dateien (gleicher Inhalt) werden erkannt und wie eigene Fassungen behandelt.
  - Schleifen (LOOPS): nicht verändert, nur Ränder sauber verblendet und Pegel.
Aufruf: python3 tools/audio/pack_2026_12.py QUELLORDNER [--only=id,id] [--report]"""
import sys, os, glob, subprocess, hashlib, collections
import numpy as np
from scipy.signal import butter, sosfiltfilt, stft, istft
sys.path.insert(0, os.path.dirname(__file__)); from analyze import load, SR

OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/sfx")
LOOPS = ["manipulator_presence", "mauler_growl_idle", "organism_breath"]
# Wie stark ein Klang verändert werden darf (Halbtöne nach unten/oben, Tempo-Spanne). Stimmen/Rufe vorsichtiger als Geräusche.
RANGE = {"default": (4.0, 0.22), "raven_call": (2.5, 0.14), "mauler_howl_far": (3.0, 0.15), "creature_far_call": (3.5, 0.18),
         "creature_whisper": (2.5, 0.15), "perchta_bell_single": (5.0, 0.1), "deer_panic": (2.0, 0.15), "figure_run_far": (1.5, 0.18),
         "drone_lock": (3.0, 0.12)}
# Fassung je Nummer: (Tonhöhe -1..1, Tempo -1..1, Klangfarbe -1 dunkel .. 1 hell)
BASE = [(0.0, 0.0, 0.0), (-0.55, -0.5, -0.4), (0.5, 0.45, 0.3), (-1.0, -0.9, -0.7), (0.85, 0.8, 0.6), (-0.25, 0.3, 0.2)]
# zweite Fassung derselben Aufnahme: entgegengesetzt und weiter weg
EXTRA = [(0.75, 0.6, 0.5), (0.6, 0.7, 0.6), (-0.8, -0.7, -0.6), (0.55, 0.35, 0.5), (-0.7, -0.5, -0.6), (0.9, -0.6, -0.3)]


def denoise(x, strength=1.5):
    """Zieht gleichmäßiges Rauschen ab. Gibt (Signal, Absenkung in dB an den Rausch-Stellen) zurück.
    Vorsichtig, damit der Klang selbst heil bleibt:
      - Rausch-Stellen = der häufigste Pegel ZWISCHEN den Ereignissen: mindestens 22 dB unter den lauten Stellen, keine digitale
        Stille (die hängt mp3 an die Ränder), breitbandig, und von Bild zu Bild gleich gefärbt (Rauschen ändert seine Farbe nicht,
        ein ausklingender Ton schon). Gibt es so eine Stufe nicht, bleibt die Datei, wie sie ist.
      - Laute Stellen werden gar nicht angefasst (dort ist Rauschen ohnehin verdeckt), mittellaute nur anteilig."""
    f, t, Z = stft(x, SR, nperseg=2048)
    mag = np.abs(Z)
    e = mag.mean(axis=0)
    db = 20 * np.log10(e + 1e-9)
    hi = np.percentile(db, 97)
    rel = db - hi
    cand = (rel < -22.0) & (rel > -60.0)
    if cand.mean() < 0.1:
        return x, 0.0
    hist, edges = np.histogram(rel[cand], bins=np.arange(-60, -21, 2.0))
    k = int(np.argmax(hist))
    mode = (edges[k] + edges[k + 1]) * 0.5
    plateau = (rel > mode - 3.0) & (rel < mode + 3.0)
    if plateau.mean() < 0.1:
        return x, 0.0
    prof = np.median(mag[:, plateau], axis=1)
    band = prof[20:700] + 1e-12
    if np.exp(np.mean(np.log(band))) / np.mean(band) < 0.35:
        return x, 0.0
    # gleich gefärbt? Bandspektren der Rausch-Bilder gegen ihr Mittel
    ed = np.geomspace(100, 14000, 21)
    idx = [(f >= lo) & (f < hi_) for lo, hi_ in zip(ed[:-1], ed[1:])]
    bands = np.array([[np.log(mag[i, j].mean() + 1e-12) for i in idx] for j in np.where(plateau)[0]])
    ref = np.median(bands, axis=0)
    dev = np.sqrt(np.mean((bands - bands.mean(axis=1, keepdims=True) - (ref - ref.mean())) ** 2, axis=1))
    if np.median(dev) > 0.55:
        return x, 0.0
    noise = np.convolve(prof, np.ones(31) / 31, "same")[:, None]
    gain = np.clip(1.0 - strength * noise / (mag + 1e-12), 0.1, 1.0)
    kt = np.ones(5) / 5
    gain = np.apply_along_axis(lambda g: np.convolve(g, kt, "same"), 1, gain)
    # laute Bilder unberührt lassen (weich: ab 8 dB unter laut gar nicht, ab 20 dB darunter voll)
    w = np.clip((-8.0 - rel) / 12.0, 0.0, 1.0)
    w = np.convolve(w, np.ones(3) / 3, "same")[None, :]
    gain = 1.0 - w * (1.0 - gain)
    _, y = istft(Z * gain, SR, nperseg=2048)
    y = y[:len(x)].astype(np.float32)
    e2 = np.abs(stft(y, SR, nperseg=2048)[2]).mean(axis=0)
    n = min(len(e2), len(plateau))
    return y, float(20 * np.log10(e2[:n][plateau[:n]].mean() + 1e-9) - 20 * np.log10(e[plateau].mean() + 1e-9))


def trim(x, tail=0.1):
    hop = 240
    m = len(x) // hop
    e = np.sqrt(np.mean(x[:m * hop].reshape(m, hop) ** 2, axis=1))
    db = 20 * np.log10(e + 1e-7)
    on = np.where(db > db.max() - 42)[0]
    a = max(0, on[0] * hop - int(0.012 * SR))
    b = min(len(x), (on[-1] + 1) * hop + int(tail * SR))
    y = x[a:b].copy()
    fi, fo = int(0.005 * SR), int(min(0.18, len(y) / SR * 0.2) * SR)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo) ** 2
    return y


def shift(x, semis, tempo):
    """Tonhöhe und Tempo getrennt ändern (rubberband in ffmpeg)."""
    if abs(semis) < 0.05 and abs(tempo - 1.0) < 0.01:
        return x
    af = "rubberband=pitch=%.5f:tempo=%.5f:pitchq=quality:transients=crisp" % (2 ** (semis / 12.0), tempo)
    out = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", af,
                          "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], input=x.astype(np.float32).tobytes(), capture_output=True, check=True).stdout
    return np.frombuffer(out, dtype=np.float32).copy()


def tilt(x, amount):
    """Klangfarbe: amount < 0 dunkler (wie weiter weg), > 0 heller/näher. Sanfte Kippung um 1,5 kHz."""
    if abs(amount) < 0.05:
        return x
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    octs = np.log2(np.maximum(f, 40.0) / 1500.0)
    g = 10 ** (np.clip(octs * amount * 2.2, -9, 9) / 20.0)     # bis ±2,2 dB je Oktave
    return np.fft.irfft(X * g, len(x)).astype(np.float32)


def level(y, target=0.3):
    hop = 240
    m = max(1, len(y) // hop)
    e = np.sqrt(np.mean(y[:m * hop].reshape(m, hop) ** 2, axis=1)) if len(y) >= hop else np.array([np.abs(y).max()])
    y = y * target / (np.percentile(e, 98) + 1e-6)
    pk = np.abs(y).max()
    return y * min(1.0, 0.97 / (pk + 1e-9))


def write(y, name):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, name)], input=y.astype(np.float32).tobytes(), check=True)


def loop(x):
    # ElevenLabs liefert die Schleife schon nahtlos; mp3 hängt aber Stille an die Ränder
    nz = np.where(np.abs(x) > 1e-4)[0]
    x = x[nz[0]:nz[-1] + 1].copy()
    xf = int(0.06 * SR)
    body = x[:len(x) - xf].copy()
    t = np.linspace(0, np.pi / 2, xf)
    body[:xf] = body[:xf] * np.sin(t) + x[len(x) - xf:] * np.cos(t)
    rms = np.sqrt(np.mean(body ** 2))
    return body * 0.12 / (rms + 1e-6)


def main():
    src = sys.argv[1]
    only = None
    for a in sys.argv[2:]:
        if a.startswith("--only="):
            only = a[7:].split(",")
    hp = butter(4, 40, "highpass", fs=SR, output="sos")
    groups = collections.defaultdict(list)
    for p in sorted(glob.glob(os.path.join(src, "*.mp3"))):
        groups[os.path.basename(p)[:-4].rsplit("_", 1)[0]].append(p)
    total = 0
    for sid, files in groups.items():
        if only and sid not in only:
            continue
        for old in glob.glob(os.path.join(OUT, sid + "_[0-9][0-9].ogg")):
            os.remove(old)
        if sid in LOOPS:
            y = loop(sosfiltfilt(hp, load(files[0])).astype(np.float32))
            write(y, "%s_01.ogg" % sid)
            print("%-22s Schleife %.1f s" % (sid, len(y) / SR))
            total += 1
            continue
        semi_max, tempo_max = RANGE.get(sid, RANGE["default"])
        seen = {}
        n_out = 0
        notes = []
        for i, f in enumerate(files):
            h = hashlib.md5(open(f, "rb").read()).hexdigest()
            dup = h in seen
            seen[h] = True
            x = sosfiltfilt(hp, load(f)).astype(np.float32)
            x, cut = denoise(x)
            x = trim(x)
            recipes = [BASE[i % len(BASE)], EXTRA[i % len(EXTRA)]]
            if dup:
                # gleiche Datei noch einmal geliefert: beide Fassungen müssen anders sein als die der ersten
                recipes = [(-0.9, 0.5, -0.5), (0.35, -0.8, 0.7)]
            for r in recipes:
                y = shift(x, r[0] * semi_max, 1.0 + r[1] * tempo_max)
                y = tilt(y, r[2])
                y = trim(y, 0.06)
                n_out += 1
                write(level(y), "%s_%02d.ogg" % (sid, n_out))
            notes.append("%s%s" % ("%.0f" % cut if cut < -0.5 else "–", "*" if dup else ""))
        total += n_out
        print("%-22s %d -> %d   Rauschen abgezogen (dB je Datei, * = doppelt geliefert): %s" % (sid, len(files), n_out, " ".join(notes)))
    print("gesamt:", total, "Dateien")
    if "--report" in sys.argv:
        report(only)


def _feat(path):
    x = load(path)
    f, t, Z = stft(x, SR, nperseg=2048)
    m = np.abs(Z)
    e = m.mean(axis=0)
    db = 20 * np.log10(e + 1e-9)
    loud = m[:, db > np.percentile(db, 97) - 18]
    edges = np.geomspace(80, 12000, 25)
    spec = np.array([np.log(loud[(f >= a) & (f < b)].mean() + 1e-9) for a, b in zip(edges[:-1], edges[1:])])
    return spec - spec.mean(), len(x) / SR


def report(only):
    """Wie verschieden sind die Fassungen eines Klangs? (mittlerer Abstand der Klangfarbe, Spanne der Längen)"""
    groups = collections.defaultdict(list)
    for p in sorted(glob.glob(os.path.join(OUT, "*.ogg"))):
        groups[os.path.basename(p)[:-4].rsplit("_", 1)[0]].append(p)
    for sid in sorted(groups):
        if (only and sid not in only) or len(groups[sid]) < 2:
            continue
        F = [_feat(p) for p in groups[sid]]
        d = [np.sqrt(np.mean((F[i][0] - F[j][0]) ** 2)) for i in range(len(F)) for j in range(i + 1, len(F))]
        durs = [a[1] for a in F]
        print("%-22s %2d Fassungen  Klangabstand %.2f (kleinster %.2f)  Länge %.1f–%.1f s" % (sid, len(F), np.mean(d), np.min(d), min(durs), max(durs)))


if __name__ == "__main__":
    main()
