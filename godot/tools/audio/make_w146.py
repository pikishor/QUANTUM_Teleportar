#!/usr/bin/env python3
"""Wave 146 audio: one ambience bed per city district (score_w145 gap 2: "add ambience / music variety by district").

    amb_market    a crowd: many murmuring voices, a vendor's call now and then, a small bell
    amb_foundry   a works: a low throb, hammer blows on steel, bursts of steam, a rattling belt
    amb_slums     a back street: drips, a buzzing neon tube, a dog far off, a muffled radio tune
    amb_towers    the glass towers: air handling, wind whistling along glass, soft chimes, a maglev gliding by

Everything is synthesised HERE with numpy (no recording, no sample, no third-party material), so the four files are our own work, released CC0 1.0 like the rest of the
game's own sounds (art_sources/audio_w146/LICENSE.txt, docs/AUDIO_SOURCES.md). Every sound is built circular (filters in the frequency domain, events wrapped around the
end), so each file loops with no seam and no crossfade.

The audio folder has a 27 MB budget (tests/test_audio_budget2.gd, test_audio_real_samples.gd) and stood at 26.76 MB: the beds are 12 s mono 22.05 kHz Vorbis, about 0.15 MB
together, and the game varies them itself (slow swells, the district blend) instead of shipping longer files.

Needs numpy and ffmpeg. Run: python3 tools/audio/make_w146.py [--out assets/audio] [--wav-dir DIR]   (--wav-dir keeps the uncompressed sources too)
"""
import argparse
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 22050
SEC = 12.0
N = int(SR * SEC)
HERE = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.abspath(os.path.join(HERE, "..", ".."))
TARGET_RMS_DB = {"amb_market": -24.0, "amb_foundry": -23.0, "amb_slums": -26.0, "amb_towers": -25.0}
PEAK_DB = -6.0


def rng(seed):
    return np.random.default_rng(seed)


def band(x, lo, hi, soft=0.25):
    """Circular band-pass: a raised-cosine window in the frequency domain (soft = edge width as a share of the edge frequency)."""
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    g = np.ones_like(f)
    if lo > 0.0:
        w = max(lo * soft, 1.0)
        g *= np.clip((f - (lo - w)) / (2.0 * w), 0.0, 1.0)
    if hi < SR / 2:
        w = max(hi * soft, 1.0)
        g *= 1.0 - np.clip((f - (hi - w)) / (2.0 * w), 0.0, 1.0)
    g = 0.5 - 0.5 * np.cos(np.pi * g)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def pink(n, r):
    f = np.fft.rfftfreq(n, 1.0 / SR)
    spec = np.fft.rfft(r.standard_normal(n))
    spec[1:] /= np.sqrt(f[1:])
    spec[0] = 0.0
    y = np.fft.irfft(spec, n)
    return y / (np.std(y) + 1e-12)


def slow(n, r, hz, lo=0.0, hi=1.0):
    """A slow random curve between lo and hi whose period is a whole number of loops (so it wraps)."""
    k = max(1, int(round(hz * n / SR)))
    t = np.arange(n) / n
    y = np.zeros(n)
    for i in range(1, 4):
        y += np.sin(2 * np.pi * (k * i * t + r.random())) / i
    y = (y - y.min()) / (y.max() - y.min() + 1e-12)
    return lo + (hi - lo) * y


def put(dst, src, at):
    """Adds src into dst at sample `at`, wrapped around the end."""
    idx = (at + np.arange(len(src))) % len(dst)
    np.add.at(dst, idx, src)


def env(n, attack, decay):
    t = np.arange(n) / SR
    return np.minimum(t / max(attack, 1e-4), 1.0) * np.exp(-t / decay)


def tone(freq, sec, decay, attack=0.004, harm=(1.0,)):
    n = int(sec * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for i, a in enumerate(harm):
        y += a * np.sin(2 * np.pi * freq * (i + 1) * t)
    return y * env(n, attack, decay)


def echo(x, delays=((0.11, 0.35), (0.23, 0.22), (0.37, 0.14))):
    """A circular early-reflection tail: the street's walls."""
    y = x.copy()
    for d, g in delays:
        y += g * np.roll(x, int(d * SR))
    return y


# ------------------------------------------------------------------ the four districts
def market():
    r = rng(1461)
    out = np.zeros(N)
    # the murmur: 26 voices, each a band of noise around a speech formant, gated by its own syllable rhythm
    for v in range(26):
        f0 = r.uniform(260.0, 1700.0)
        voice = band(r.standard_normal(N), f0 * 0.8, f0 * 1.3, 0.2)
        voice /= np.std(voice) + 1e-12
        syl = slow(N, r, r.uniform(2.6, 5.2)) ** 2.2
        phrase = (slow(N, r, r.uniform(0.17, 0.5)) > r.uniform(0.35, 0.6)).astype(float)
        phrase = band(phrase, 0.0, 4.0, 0.5)
        out += voice * syl * np.clip(phrase, 0.0, 1.0) * r.uniform(0.4, 1.0)
    out = band(out, 140.0, 3200.0)
    out /= np.std(out) + 1e-12
    out += 0.35 * band(pink(N, r), 110.0, 320.0) * slow(N, r, 0.17, 0.6, 1.0)          # feet, carts and awnings under the voices
    # a vendor calls (a vowel that glides up and falls), three times in the loop, from different stalls
    for at, base, gain in ((1.3, 196.0, 0.9), (5.6, 233.0, 0.6), (9.4, 174.0, 0.75)):
        n = int(0.62 * SR)
        t = np.arange(n) / SR
        f = base * (1.0 + 0.32 * np.sin(np.pi * t / 0.62) ** 2)
        ph = 2 * np.pi * np.cumsum(f) / SR
        call = sum(np.sin(ph * h) / h for h in range(1, 9))
        call = band(np.concatenate([call, np.zeros(N - n)]), 500.0, 2400.0)[: n + 2000]
        call[:n] *= np.sin(np.pi * t / 0.62) ** 0.7
        call[n:] *= 0.0
        put(out, 1.5 * gain * call / (np.max(np.abs(call)) + 1e-12), int(at * SR))
    # a stall bell
    for at in (3.2, 3.45, 10.7):
        put(out, 0.5 * tone(1975.0, 0.9, 0.22, harm=(1.0, 0.0, 0.45, 0.0, 0.2)), int(at * SR))
    return echo(out)


def foundry():
    r = rng(1462)
    t = np.arange(N) / SR
    # the works breathe: a 55 Hz throb and its second harmonic, 1.5 beats a second (18 beats in the loop)
    throb = (np.sin(2 * np.pi * 55.0 * t) + 0.8 * np.sin(2 * np.pi * 110.0 * t + 0.6) + 0.6 * np.sin(2 * np.pi * 165.0 * t + 1.1) + 0.45 * np.sin(2 * np.pi * 220.0 * t) + 0.3 * np.sin(2 * np.pi * 330.0 * t + 0.4)) * (  # harmonics: a phone speaker has no 55 Hz
        (0.55 + 0.45 * np.sin(2 * np.pi * 1.5 * t) ** 2))
    out = 0.3 * throb
    out += 0.5 * band(pink(N, r), 160.0, 1100.0) * slow(N, r, 0.25, 0.6, 1.0)        # furnace roar
    # hammer on steel: inharmonic partials, every 1.5 s with a late blow now and then
    for k in range(8):
        at = k * 1.5 + (0.0 if k % 3 else 0.09) + r.uniform(-0.015, 0.015)
        f0 = r.choice([412.0, 437.0, 466.0])
        hit = np.zeros(int(0.9 * SR))
        for ratio, a, d in ((1.0, 1.0, 0.16), (2.76, 0.7, 0.11), (5.4, 0.45, 0.07), (8.93, 0.25, 0.04)):
            hit += a * tone(f0 * ratio, 0.9, d, attack=0.001)
        hit += 0.8 * band(np.concatenate([r.standard_normal(600), np.zeros(len(hit) - 600)]), 900.0, 6000.0)[: len(hit)] * env(len(hit), 0.0005, 0.012)
        put(out, 0.8 * r.uniform(0.75, 1.1) * hit, int(at * SR))
    # steam: three bursts of hiss
    hiss = band(r.standard_normal(N), 2600.0, 9000.0)
    hiss /= np.std(hiss) + 1e-12
    gate = np.zeros(N)
    for at, length in ((2.2, 1.1), (6.9, 0.7), (10.4, 1.3)):
        n = int(length * SR)
        put(gate, np.sin(np.pi * np.arange(n) / n) ** 0.5 * np.exp(-np.arange(n) / (0.6 * n)), int(at * SR))
    out += 0.5 * hiss * gate
    # the belt: a rattle at 11 ticks a second (132 in the loop)
    tick = band(r.standard_normal(N), 700.0, 2300.0) * (np.sin(2 * np.pi * 11.0 * t) > 0.86)
    out += 0.3 * tick * slow(N, r, 0.17, 0.3, 1.0)
    return echo(out, ((0.07, 0.4), (0.19, 0.28), (0.31, 0.2), (0.53, 0.12)))


def slums():
    r = rng(1463)
    t = np.arange(N) / SR
    out = 0.35 * band(pink(N, r), 90.0, 900.0) * slow(N, r, 0.17, 0.5, 1.0)          # the alley's air
    # a neon tube: 100 Hz buzz with odd harmonics, flickering
    buzz = sum(np.sin(2 * np.pi * 100.0 * h * t) / h for h in (1, 3, 5, 7, 9, 11, 13))
    flick = np.where(slow(N, r, 1.5) > 0.22, 1.0, 0.15) * (0.8 + 0.2 * np.sign(np.sin(2 * np.pi * 23.0 * t)))
    out += 0.16 * band(buzz * flick, 80.0, 2600.0)
    # drips into a puddle: a blip that falls in pitch, with a small plop
    for at in np.sort(r.uniform(0.0, SEC, 15)):
        f0 = r.uniform(1100.0, 2500.0)
        n = int(0.11 * SR)
        tt = np.arange(n) / SR
        f = f0 * np.exp(-tt * 9.0) + 260.0
        drip = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.002, 0.03)
        put(out, r.uniform(0.35, 0.8) * drip, int(at * SR))
    # a dog two streets away: three barks
    for at in (4.1, 4.5, 8.8):
        n = int(0.2 * SR)
        tt = np.arange(n) / SR
        f = 330.0 * (1.0 + 0.5 * np.exp(-tt * 28.0))
        ph = 2 * np.pi * np.cumsum(f) / SR
        bark = sum(np.sin(ph * h) / h for h in range(1, 10)) + 0.6 * r.standard_normal(n)
        bark = band(np.concatenate([bark * env(n, 0.006, 0.055), np.zeros(4000)]), 380.0, 1500.0)
        put(out, 0.5 * bark / (np.max(np.abs(bark)) + 1e-12), int(at * SR))
    # a radio behind a wall: a slow minor tune, low-passed square notes (8 notes of 1.5 s)
    tune = np.zeros(N)
    for k, semi in enumerate((0, 3, 7, 5, 3, 0, -2, 0)):
        f = 220.0 * 2.0 ** (semi / 12.0)
        n = int(1.5 * SR)
        tt = np.arange(n) / SR
        note = np.sign(np.sin(2 * np.pi * f * tt)) * np.minimum(tt / 0.03, 1.0) * np.minimum((1.5 - tt) / 0.25, 1.0) * (1.0 + 0.004 * np.sin(2 * np.pi * 5.0 * tt))
        put(tune, note, int(k * 1.5 * SR))
    out += 0.13 * band(tune, 180.0, 520.0, 0.4)
    return echo(out, ((0.09, 0.45), (0.21, 0.3), (0.34, 0.22)))


def towers():
    r = rng(1464)
    t = np.arange(N) / SR
    out = 0.8 * band(pink(N, r), 70.0, 700.0) * slow(N, r, 0.08, 0.8, 1.0)           # air handling on forty roofs
    # wind along glass: a narrow band of noise whose pitch wanders
    wn = r.standard_normal(N)
    whistle = np.zeros(N)
    for lo, hi, hz in ((1150.0, 1320.0, 0.17), (1700.0, 1900.0, 0.25), (2500.0, 2750.0, 0.33)):
        whistle += band(wn, lo, hi, 0.05) * slow(N, r, hz) ** 2
    out += 2.2 * whistle
    # soft chimes: a pentatonic bell here and there (door tones, lift bells)
    for at, semi in ((0.8, 0), (2.9, 7), (3.3, 4), (6.4, 9), (8.6, 12), (9.0, 7), (11.0, 2)):
        f = 1046.5 * 2.0 ** (semi / 12.0)
        n = int(1.6 * SR)
        tt = np.arange(n) / SR
        bell = np.sin(2 * np.pi * f * tt + 1.8 * np.exp(-tt * 6.0) * np.sin(2 * np.pi * f * 3.5 * tt)) * env(n, 0.003, 0.42)
        put(out, 0.3 * bell, int(at * SR))
    # a maglev car glides by: a hum that rises and falls (one pass in the loop)
    n = int(5.0 * SR)
    tt = np.arange(n) / SR
    f = 150.0 + 90.0 * np.sin(np.pi * tt / 5.0) ** 2
    ph = 2 * np.pi * np.cumsum(f) / SR
    glide = (np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)) * np.sin(np.pi * tt / 5.0) ** 2
    put(out, 0.45 * glide, int(4.2 * SR))
    return echo(out, ((0.13, 0.3), (0.29, 0.2), (0.47, 0.13)))


BEDS = {"amb_market": market, "amb_foundry": foundry, "amb_slums": slums, "amb_towers": towers}


def master(name, x):
    x = band(x, 45.0, 9500.0)
    x = x - np.mean(x)
    rms = np.sqrt(np.mean(x * x)) + 1e-12
    x = x * (10.0 ** (TARGET_RMS_DB[name] / 20.0) / rms)
    lim = 10.0 ** (PEAK_DB / 20.0)
    x = lim * np.tanh(x / lim)                    # soft knee: a hammer blow never clips
    return x


def write_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2").tobytes())


def stats(x):
    spec = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    tot = spec.sum() + 1e-20
    cen = float((spec * f).sum() / tot)
    def share(lo, hi):
        return 100.0 * float(spec[(f >= lo) & (f < hi)].sum() / tot)
    seam = abs(x[0] - x[-1])
    steep = float(np.max(np.abs(np.diff(x))))
    return {"rms_db": 20 * np.log10(np.sqrt(np.mean(x * x)) + 1e-12), "peak_db": 20 * np.log10(np.max(np.abs(x)) + 1e-12), "centroid_hz": cen,
            "low_pct": share(0, 250), "mid_pct": share(250, 2000), "high_pct": share(2000, SR / 2), "seam": seam, "steepest": steep}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(GODOT, "assets", "audio"))
    ap.add_argument("--wav-dir", default="")
    ap.add_argument("--quality", default="0")
    a = ap.parse_args()
    total = 0
    print("name         | rms dB | peak dB | centroid Hz | <250 Hz | 250-2k | >2k   | seam / steepest step | bytes")
    for name, fn in BEDS.items():
        x = master(name, fn())
        s = stats(x)
        with tempfile.TemporaryDirectory() as tmp:
            wav = os.path.join(a.wav_dir or tmp, name + ".wav")
            if a.wav_dir:
                os.makedirs(a.wav_dir, exist_ok=True)
            write_wav(wav, x)
            ogg = os.path.join(a.out, name + ".ogg")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", a.quality, "-ac", "1", "-ar", str(SR), "-map_metadata", "-1", "-bitexact", ogg], check=True)
        size = os.path.getsize(ogg)
        total += size
        print("%-12s | %6.1f | %7.1f | %11.0f | %6.1f%% | %5.1f%% | %4.1f%% | %.4f / %.4f | %d" % (name, s["rms_db"], s["peak_db"], s["centroid_hz"], s["low_pct"], s["mid_pct"], s["high_pct"],
                                                                                              s["seam"], s["steepest"], size))
        if s["seam"] > s["steepest"]:
            print("FAIL: %s has a loop seam" % name)
            sys.exit(1)
    print("total %.3f MB" % (total / 1048576.0))


if __name__ == "__main__":
    main()
