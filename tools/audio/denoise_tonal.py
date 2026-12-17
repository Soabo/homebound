## Rauschen aus Aufnahmen mit Tönen (Glocken, Schellen) entfernen – OHNE Kerbfilter, die würden die Glockentöne
## herausschneiden (Christian 17.12.: Perchten-Geläut aus der Ferne rauschte).
## Rauschprofil je Frequenz = leiseste Stellen dieser Frequenz über die Zeit (Glockenschläge sind kurz, das Rauschen liegt immer an).
## Aufruf: python3 denoise_tonal.py EINGANG AUSGANG [staerke=1.6] [hochpass_hz=120] [prozentil=20]
import sys, os, subprocess, numpy as np
from scipy.signal import butter, sosfiltfilt, stft, istft
sys.path.insert(0, os.path.dirname(__file__)); from analyze import load, SR
src, dst = sys.argv[1], sys.argv[2]
strength = float(sys.argv[3]) if len(sys.argv) > 3 else 1.6
hp = float(sys.argv[4]) if len(sys.argv) > 4 else 120.0
pct = float(sys.argv[5]) if len(sys.argv) > 5 else 20.0
x = load(src).astype(np.float64)
peak_in = np.abs(x).max()
x = sosfiltfilt(butter(4, hp, "highpass", fs=SR, output="sos"), x)
f, t, Z = stft(x, SR, nperseg=2048)
mag = np.abs(Z)
noise = np.percentile(mag, pct, axis=1, keepdims=True)
gain = np.clip(1.0 - strength * noise / (mag + 1e-12), 0.05, 1.0)
# über Zeit und Frequenz glätten, damit nichts „zwitschert“
k = np.ones(5) / 5
gain = np.apply_along_axis(lambda g: np.convolve(g, k, "same"), 1, gain)
gain = np.apply_along_axis(lambda g: np.convolve(g, np.ones(3) / 3, "same"), 0, gain)
_, y = istft(Z * gain, SR, nperseg=2048)
y = y[:len(x)].astype(np.float32)
y *= min(peak_in, 0.95) / (np.abs(y).max() + 1e-9)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "6", dst],
			   input=y.tobytes(), check=True)
print(os.path.basename(src), "entrauscht")
