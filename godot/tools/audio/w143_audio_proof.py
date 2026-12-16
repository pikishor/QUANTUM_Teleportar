"""Wave 143 audio proof: reads the game's own mix recorded by Movie Maker (tools/w143_proof.sh) and the bot's event times, and shows what a scorer cannot hear on a dummy driver.

  python3 -I tools/audio/w143_audio_proof.py <out_dir>     (needs out_dir/w143.wav and out_dir/events.txt)

Numbers (audio_proof.txt): loudness of the calm explore score, of each blast (peak, how long it stays within 20 dB of its peak, how many separate onsets the layers make in
the 1.5 s after it), of the score after the big blast (the surge) and of the payoff. Picture (audio_proof.png): spectrogram and loudness over the whole run, events marked.
"""
import re
import sys
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

out = Path(sys.argv[1])
src = out / "w143.wav"
if not src.exists():                       # re-analyse a committed run: decode its ogg to a temporary wav
    import subprocess
    import tempfile
    src = Path(tempfile.mkdtemp()) / "w143.wav"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(out / "w143_mix.ogg"), "-c:a", "pcm_s16le", str(src)], check=True)
with wave.open(str(src)) as w:
    sr = w.getframerate()
    ch = w.getnchannels()
    x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
x = x.reshape(-1, ch).mean(axis=1)
events = []
for line in (out / "events.txt").read_text().splitlines():
    m = re.match(r"W143EVENT (\S+) t=([0-9.]+)", line)
    if m:
        events.append((m.group(1).lstrip("_"), float(m.group(2))))

hop = int(sr * 0.01)
n = len(x) // hop
frames = x[: n * hop].reshape(n, hop)
rms_db = 20 * np.log10(np.sqrt((frames ** 2).mean(axis=1)) + 1e-9)


def win(a, b):
    i, j = int(a * 100), int(b * 100)
    seg = rms_db[max(i, 0): max(min(j, n), 0)]
    return seg if len(seg) else np.array([-120.0])


def lin_mean_db(seg):
    return float(10 * np.log10(np.mean(10 ** (seg / 10)) + 1e-12))


def band_db(lo, hi):
    """Loudness per 10 ms frame of one band (FFT of each frame pair, 20 ms window)."""
    nf = hop * 2
    out_db = np.full(n, -120.0)
    wf = np.hanning(nf)
    fr = np.fft.rfftfreq(nf, 1 / sr)
    sel = (fr >= lo) & (fr < hi)
    for k in range(n - 1):
        sp = np.abs(np.fft.rfft(x[k * hop: k * hop + nf] * wf))
        out_db[k] = 10 * np.log10((sp[sel] ** 2).sum() + 1e-12)
    return out_db


sub = band_db(20, 150)
hi = band_db(1500, 8000)


def onsets(t0, span=1.5):
    """Separate hits after t0: frames where the low or high band jumps 5 dB over its last 60 ms, at least 70 ms apart (each layer starts with its own hit)."""
    i0 = int(t0 * 100) - 3
    c = 0
    last = -99
    for k in range(max(i0, 6), min(i0 + int(span * 100), n)):
        jump = max(sub[k] - sub[k - 6: k].max(), hi[k] - hi[k - 6: k].max())
        if jump > 5.0 and k - last > 7:
            c += 1
            last = k
    return c


def blast_stats(t0):
    base = lin_mean_db(win(t0 - 1.5, t0 - 0.05))
    seg = win(t0, t0 + 8.0)
    pk = float(seg.max())
    above = np.where(seg > base + 6.0)[0]
    sb = float(sub[int(t0 * 100): int(t0 * 100) + 150].max() - np.mean(sub[int(t0 * 100) - 150: int(t0 * 100) - 5]))
    return base, pk, (above[-1] + 1) / 100.0 if len(above) else 0.0, onsets(t0), sb


ev = {}
for name, t in events:
    ev.setdefault(name, []).append(t)
lines = ["W143 audio proof: the game's own mix (Movie Maker, 48 kHz), events from the bot", f"length {len(x) / sr:.1f} s", ""]
calm = win(ev.get("explore", [3.0])[0] + 0.5, ev.get("open_board", [8.0])[0])
lines.append(f"explore score (calm, before any fight): mean {lin_mean_db(calm):.1f} dBFS")
for key in ("blast_small", "blast_huge"):
    if key in ev:
        base, pk, ring, on, sb = blast_stats(ev[key][0])
        lines.append(f"{key}: mix before {base:.1f} dBFS, peak {pk:.1f} dBFS (+{pk - base:.1f} dB), louder than the mix by 6 dB for {ring:.2f} s, "
                     f"sub band (<150 Hz) +{sb:.1f} dB, {on} separate hits in 1.5 s (layers)")
if "blast_huge" in ev:
    t = ev["blast_huge"][0]
    after = win(t + 6.0, t + 8.5)
    lines.append(f"score 6-8.5 s after the huge blast (fire, surge fading): mean {lin_mean_db(after):.1f} dBFS (calm was {lin_mean_db(calm):.1f})")
for i, t in enumerate(ev.get("complete", [])):
    seg = win(t, t + 3.0)
    lines.append(f"payoff {i + 1}: peak {float(seg.max()):.1f} dBFS, mean {lin_mean_db(seg):.1f} dBFS over 3 s, {onsets(t, 2.0)} onsets")
(out / "audio_proof.txt").write_text("\n".join(lines) + "\n")
print("\n".join(lines))

# picture: spectrogram (log frequency 40 Hz .. 16 kHz) over loudness
W, H1, H2 = 1600, 420, 200
nfft = 2048
step = max(1, (len(x) - nfft) // W)
win_f = np.hanning(nfft)
cols = []
for c in range(W):
    s = c * step
    seg = x[s: s + nfft]
    if len(seg) < nfft:
        seg = np.pad(seg, (0, nfft - len(seg)))
    cols.append(np.abs(np.fft.rfft(seg * win_f)))
spec = 20 * np.log10(np.array(cols).T + 1e-7)
freqs = np.fft.rfftfreq(nfft, 1 / sr)
fy = np.geomspace(40, 16000, H1)
idx = np.clip(np.searchsorted(freqs, fy), 0, len(freqs) - 1)
img = spec[idx][::-1]
img = np.clip((img - (img.max() - 80)) / 80, 0, 1)
rgb = np.stack([np.clip(img * 2.2 - 0.8, 0, 1), np.clip(img * 1.6 - 0.4, 0, 1) * 0.9, np.clip(img * 1.4, 0, 1) * (1 - img * 0.6)], axis=2)
canvas = Image.new("RGB", (W, H1 + H2 + 30), (8, 10, 16))
canvas.paste(Image.fromarray((rgb * 255).astype(np.uint8)), (0, 0))
d = ImageDraw.Draw(canvas)
dur = len(x) / sr
pts = []
for c in range(W):
    seg = win(c / W * dur, (c + 1) / W * dur)
    v = float(seg.max())
    pts.append((c, H1 + 10 + H2 - (np.clip(v, -70, 0) + 70) / 70 * H2))
d.line(pts, fill=(120, 230, 255), width=2)
for db in (-60, -40, -20, 0):
    y = H1 + 10 + H2 - (db + 70) / 70 * H2
    d.line([(0, y), (W, y)], fill=(50, 60, 70))
    d.text((4, y - 12), f"{db} dB", fill=(160, 170, 180))
colors = {"blast_small": (255, 170, 60), "blast_huge": (255, 80, 40), "complete": (90, 255, 120), "accept": (255, 255, 120), "open_board": (200, 200, 255)}
for name, t in events:
    xx = t / dur * W
    col = colors.get(name, (200, 200, 200))
    d.line([(xx, 0), (xx, H1 + H2 + 10)], fill=col, width=1)
    d.text((xx + 3, 4 if name != "complete" else 18), name, fill=col)
d.text((6, H1 + H2 + 14), "W143 game mix: spectrogram 40 Hz-16 kHz (top), loudness dBFS per 10 ms (bottom); seconds 0..%.0f" % dur, fill=(220, 220, 220))
canvas.save(out / "audio_proof.png")
