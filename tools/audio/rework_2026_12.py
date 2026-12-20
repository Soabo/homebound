"""Überarbeitet die ALTEN, schon eingebauten Klänge so wie das Soundpack (Christian 20.12.2026: „Überarbeite auch diese auf gleiche
Weise. Eventuelles Rauschen entfernen, vom Klangbild her unterschiedlich machen. Gerade die Kreatur klingt noch seltsam mit ihrem
Klicken“).
Quelle ist der Stand VOR der Überarbeitung (die Rohaufnahmen liegen nicht im Repo):
    mkdir /tmp/oldsnd && git archive 30b4795 assets/audio/sfx assets/audio/creature | tar -x -C /tmp/oldsnd
    python3 tools/audio/rework_2026_12.py /tmp/oldsnd/assets/audio
Was passiert:
  - sfx/<id>_NN.ogg (Einzelklänge): vorsichtig entrauscht (pack_2026_12.denoise), je Nummer eigene Tonhöhe/Tempo/Klangfarbe und zu
    jeder Aufnahme eine zweite Fassung (ein einzelner Klang bekommt zwei dazu). Lautstärke jeder Datei bleibt, wie sie war
    (SoundBank.GAIN ist darauf abgestimmt).
    Unverändert bleiben: Schleifen (SoundBank.LOOP_IDS), Musik/Glocken/Lieder, Menü-/Schalterklicks, die Stimme des Spielers
    und alles aus dem Soundpack 12/2026 (das hat pack_2026_12.py schon so behandelt).
  - creature/: Schrei, Schmerz, Zurückzucken, Kopfrucken wie oben; Atmen nur entrauscht + zwei leicht andere Fassungen.
    KLICKEN neu gebaut: aus den alten Dauer-Rasseln (10 Klicks je Sekunde, gleichmäßig wie eine Ratsche) werden die einzelnen Klicks
    herausgeschnitten und zu kurzen Folgen gesetzt – schneller werdend, langsamer werdend, Triller, einzelne Doppelklicks –, mit
    Pausen dazwischen, jede Folge in eigener Tonhöhe und mit etwas Kehle darunter. `click` = 8 Phrasen (für Ausschnitte),
    `click_short` = 12 einzelne Folgen (für kurze Laute)."""
import sys, os, glob, re, subprocess, collections
import numpy as np
from scipy.signal import butter, sosfiltfilt, resample_poly
sys.path.insert(0, os.path.dirname(__file__))
from analyze import load, SR, onsets
import importlib.util
_spec = importlib.util.spec_from_file_location("pk", os.path.join(os.path.dirname(__file__), "pack_2026_12.py"))
pk = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(pk)

ROOT = os.path.join(os.path.dirname(__file__), "../../assets/audio")
LOOPS = ["generator", "radio", "crickets", "birds", "frogs", "brook", "wind", "gusts", "silence", "drip", "monitor_hum", "fire", "static", "rain",
         "rain_roof", "rustle_loop", "changeling_drag", "changeling_drag_forest", "changeling_pull", "mauler_steps", "seeker_hum", "seeker_steps",
         "drone_hover", "organism_pulse", "perchta_bells", "perchta_steps", "manipulator_presence", "mauler_growl_idle", "organism_breath"]
KEEP = ["music_box", "church_bell", "sunken_bell", "sting_creature", "sting_dawn", "sting_dusk", "menu_click", "camera_switch", "light_switch",
        "motion_click", "shutter", "hurt", "faucet", "carol_far", "carol_o_tannenbaum", "carol_stille_nacht", "carol_weihnachtsmann"]
PACK = ["creature_far_call", "creature_sniff", "creature_wall_drag", "creature_whisper", "creature_window_tap", "deer_panic", "drone_lock",
        "figure_run_far", "manipulator_caught", "manipulator_click", "manipulator_shift", "mauler_breath", "mauler_charge", "mauler_howl_far",
        "organism_cut", "organism_squelch", "perchta_bell_single", "raven_call", "seeker_arm_reach", "seeker_found", "seeker_scan",
        "seeker_wall_pass", "tree_creak"]
# Stimmen und Tierrufe vorsichtiger als Geräusche: (Halbtöne, Tempo-Spanne)
SOFT = (1.6, 0.09)
HARD = (2.6, 0.14)
VOICES = ["owl", "owl_boreal", "owl_kuwitt", "crow", "deer_bark", "woodpecker", "wild_hunt", "mauler_roar", "mauler_snarl", "perchta_shriek",
          "changeling_shriek", "changeling_breath", "seeker_chitter", "perchta_bells_far", "perchta_bells_stop", "perchta_bell_deep"]
SINGLE = [(0.0, 0.0, 0.0), (-0.8, -0.6, -0.5), (0.7, 0.6, 0.45)]


def env98(y):
    hop = 240
    m = max(1, len(y) // hop)
    if len(y) < hop:
        return float(np.abs(y).max())
    e = np.sqrt(np.mean(y[:m * hop].reshape(m, hop) ** 2, axis=1))
    return float(np.percentile(e, 98))


def write(y, path):
    pk_ = np.abs(y).max()
    if pk_ > 0.98:
        y = y * 0.98 / pk_
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", path], input=y.astype(np.float32).tobytes(), check=True)


def groups(folder):
    g = collections.defaultdict(list)
    for p in sorted(glob.glob(os.path.join(folder, "*.ogg"))):
        m = re.match(r"(.+)_(\d\d)\.ogg$", os.path.basename(p))
        if m:
            g[m.group(1)].append(p)
    return g


def vary(files, out_dir, sid, rng_, quiet=False):
    """Entrauschen + Fassungen. Lautstärke je Datei wie im Original."""
    semi, tempo = rng_
    n_out = 0
    cuts = []
    for old in glob.glob(os.path.join(out_dir, sid + "_[0-9][0-9].ogg")):
        os.remove(old)
    for i, f in enumerate(files):
        x = load(f)
        ref = env98(x)
        y, cut = pk.denoise(x)
        cuts.append(cut)
        if len(files) == 1:
            recipes = SINGLE
        else:
            recipes = [pk.BASE[i % len(pk.BASE)], pk.EXTRA[i % len(pk.EXTRA)]]
        for r in recipes:
            z = pk.shift(y, r[0] * semi, 1.0 + r[1] * tempo)
            z = pk.tilt(z, r[2] * 0.8)
            z = z * ref / (env98(z) + 1e-9)
            n_out += 1
            write(z, os.path.join(out_dir, "%s_%02d.ogg" % (sid, n_out)))
    if not quiet:
        c = [c for c in cuts if c < -0.5]
        print("%-24s %d -> %d   entrauscht %d/%d%s" % (sid, len(files), n_out, len(c), len(files), (" (%.0f dB)" % np.mean(c)) if c else ""))
    return n_out, len([c for c in cuts if c < -0.5])


# --- Klicken der Kreatur neu bauen ------------------------------------------------------------------

def cut_clicks(files):
    clicks = []
    for f in files:
        x = load(f)
        res, env, floor, peak = onsets(x, 0.03)
        for k, s in enumerate(res):
            e = res[k + 1] if k + 1 < len(res) else len(x)
            a = max(0, s - int(0.002 * SR))
            b = min(e, s + int(0.075 * SR))
            c = x[a:b].copy()
            if len(c) < int(0.012 * SR) or np.abs(c).max() < 0.02:
                continue
            fo = int(len(c) * 0.5)
            c[-fo:] *= np.linspace(1, 0, fo) ** 2
            c[:48] *= np.linspace(0, 1, 48)
            clicks.append(c / (np.abs(c).max() + 1e-9))
    return clicks


def repitch(c, factor):
    """Klick höher/tiefer (dabei kürzer/länger – bei 20–70 ms fällt das nicht auf)."""
    if abs(factor - 1.0) < 0.01:
        return c
    up, down = 100, int(round(100 * factor))
    return resample_poly(c, up, down).astype(np.float32)


def burst(clicks, rng, kind=None):
    """Eine Klickfolge. Gibt (Signal, Art) zurück."""
    kind = kind or rng.choice(["accel", "decel", "trill", "double", "accel", "stutter"])
    base = rng.uniform(0.8, 1.18)            # Tonlage dieser Folge
    if kind == "accel":
        n = rng.integers(5, 12)
        iv = np.geomspace(rng.uniform(0.13, 0.2), rng.uniform(0.035, 0.05), n - 1)
        amp = np.linspace(0.45, 1.0, n)
        glide = np.linspace(0.94, 1.1, n)
    elif kind == "decel":
        n = rng.integers(5, 10)
        iv = np.geomspace(rng.uniform(0.04, 0.055), rng.uniform(0.16, 0.26), n - 1)
        amp = np.linspace(1.0, 0.4, n)
        glide = np.linspace(1.06, 0.9, n)
    elif kind == "trill":
        n = rng.integers(4, 8)
        iv = rng.uniform(0.042, 0.06, n - 1)
        amp = 0.7 + 0.3 * np.sin(np.linspace(0, np.pi, n))
        glide = np.ones(n)
    elif kind == "stutter":
        # zwei, drei kurze Gruppen mit Lücke: tk-tk … tk-tk-tk
        parts = [rng.integers(2, 4) for _ in range(rng.integers(2, 4))]
        iv = []
        for p in parts:
            iv += list(rng.uniform(0.05, 0.075, p - 1)) + [rng.uniform(0.18, 0.3)]
        iv = np.array(iv[:-1])
        n = len(iv) + 1
        amp = rng.uniform(0.6, 1.0, n)
        glide = np.ones(n)
    else:
        n = rng.integers(1, 3)
        iv = rng.uniform(0.1, 0.16, n - 1)
        amp = np.array([1.0, 0.7][:n])
        glide = np.ones(n)
    iv = iv * rng.uniform(0.9, 1.1, len(iv))
    starts = np.concatenate([[0.0], np.cumsum(iv)])
    out = np.zeros(int((starts[-1] + 0.14) * SR), np.float32)
    # je Folge ein kleiner Vorrat an Klicks (klingt wie EIN Kehlkopf, nicht wie zwanzig)
    pool = [clicks[i] for i in rng.choice(len(clicks), size=4, replace=False)]
    for k in range(n):
        c = repitch(pool[rng.integers(0, len(pool))], base * glide[k] * rng.uniform(0.97, 1.03))
        a = int(starts[k] * SR)
        c = c[:len(out) - a]
        out[a:a + len(c)] += c * amp[k] * rng.uniform(0.85, 1.0)
    # Kehle: dieselbe Folge eine Oktave tiefer, dumpf, leise darunter
    low = resample_poly(out, 2, 1).astype(np.float32)[:len(out)]
    low = sosfiltfilt(butter(2, [140, 900], "bandpass", fs=SR, output="sos"), low).astype(np.float32)
    out = out + low * 0.55
    return out, kind


def build_clicks(src_dir, out_dir):
    files = sorted(glob.glob(os.path.join(src_dir, "click_[0-9][0-9].ogg")))
    # Lautstärke nach der Spitze der einzelnen Klicks ausrichten (die neuen Phrasen haben Pausen – nach dem Mittel wären sie viel zu laut)
    ref = 1.5 * float(np.mean([np.percentile(np.abs(load(f)), 99.95) for f in files]))
    clicks = cut_clicks(files)
    rng = np.random.default_rng(1912)
    for old in glob.glob(os.path.join(out_dir, "click_[0-9][0-9].ogg")) + glob.glob(os.path.join(out_dir, "click_short_[0-9][0-9].ogg")):
        os.remove(old)
    for i in range(8):
        length = rng.uniform(5.0, 6.5)
        y = np.zeros(int(length * SR), np.float32)
        t = rng.uniform(0.0, 0.3)
        while True:
            b, _ = burst(clicks, rng)
            a = int(t * SR)
            if a + len(b) > len(y):
                break
            y[a:a + len(b)] += b * rng.uniform(0.6, 1.0)
            t += len(b) / SR + rng.uniform(0.3, 1.25)
        write(y * ref / (np.abs(y).max() + 1e-9), os.path.join(out_dir, "click_%02d.ogg" % (i + 1)))
    kinds = ["accel", "decel", "trill", "double", "stutter", "accel", "trill", "double", "decel", "stutter", "accel", "double"]
    for i, k in enumerate(kinds):
        b, _ = burst(clicks, rng, k)
        b = pk.trim(b, 0.05)
        write(b * ref / (np.abs(b).max() + 1e-9), os.path.join(out_dir, "click_short_%02d.ogg" % (i + 1)))
    print("%-24s %d Einzelklicks aus den alten Aufnahmen -> click: 8 Phrasen, click_short: %d Folgen" % ("click (neu gebaut)", len(clicks), len(kinds)))


def main():
    src = sys.argv[1]
    if "--clicks" in sys.argv:
        build_clicks(os.path.join(src, "creature"), os.path.join(ROOT, "creature"))
        return
    tot_in = tot_out = tot_dn = 0
    g = groups(os.path.join(src, "sfx"))
    for sid in sorted(g):
        if sid in LOOPS or sid in KEEP or sid in PACK:
            continue
        n, d = vary(g[sid], os.path.join(ROOT, "sfx"), sid, SOFT if sid in VOICES else HARD)
        tot_in += len(g[sid]); tot_out += n; tot_dn += d
    c = groups(os.path.join(src, "creature"))
    for sid in ["head_snap", "pain", "recoil", "shriek"]:
        n, d = vary(c[sid], os.path.join(ROOT, "creature"), sid, (2.2, 0.12))
        tot_in += len(c[sid]); tot_out += n; tot_dn += d
    for sid in ["breath", "breath_click"]:
        n, d = vary(c[sid], os.path.join(ROOT, "creature"), sid, (1.4, 0.07))
        tot_in += len(c[sid]); tot_out += n; tot_dn += d
    build_clicks(os.path.join(src, "creature"), os.path.join(ROOT, "creature"))
    print("gesamt: %d Aufnahmen -> %d Dateien, %d entrauscht" % (tot_in, tot_out, tot_dn))


if __name__ == "__main__":
    main()
