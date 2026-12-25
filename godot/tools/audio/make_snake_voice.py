#!/usr/bin/env python3
"""w139-snakes (audit_w137 snakes_spec 3.8): THE QUANTUM SNAKE VOICE SET (assets/audio/sn_*.ogg). Original, synthesised here from noise and oscillators (no samples of any game).
Needs numpy and ffmpeg:  python3 godot/tools/audio/make_snake_voice.py
  sn_hiss_0..2        the creature hiss: band-passed noise 4-9 kHz on a breath envelope (every snake that is drawn out of the suit)
  sn_strike           the strike snap: a short click plus a whoosh
  sn_unthread         a snake unthreads into motes: a glassy shimmer that falls
  sn_<species>_throw / sn_<species>_burst   one voice per species (blaze crackle hiss, frost crystal chime hiss, shock rattle-buzz, acid wet sizzle, swarm many-voice chitter,
                                            gravity sub growl, venom rattle and spit, void a sound sucked backwards): the throw leaves the hand, the burst is the species' own bang layer
The family `sn_` of autoload/sfx.gd gives them four voices at most (the spec's snake voice cap) and a short gap."""
import os
import subprocess
import sys
import numpy as np

SR = 44100
OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio"))
rng = np.random.default_rng(1390)


def encode(x, name, q=2):
    x = np.clip(x, -1.0, 1.0).astype(np.float32)
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), path], input=x.tobytes(), check=True)
    print(name, round(len(x) / SR, 2), "s", os.path.getsize(path) // 1024, "KB")


def n_of(sec):
    return int(sec * SR)


def tt(n):
    return np.arange(n) / SR


def norm(x, peak=0.8):
    return x * (peak / max(np.abs(x).max(), 1e-6))


def band(x, lo, hi):
    """Band-pass by spectrum mask with soft edges (offline, so the FFT is fine)."""
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    X = np.fft.rfft(x)
    w = 1.0 / (1.0 + ((f - (lo + hi) / 2) / max((hi - lo) / 2, 1.0)) ** 6)
    return np.fft.irfft(X * w, len(x))


def env_ad(n, a, d, curve=2.0):
    t = tt(n)
    e = np.minimum(t / max(a, 1e-4), 1.0)
    tail = np.clip((t - a) / max(d, 1e-4), 0.0, 1.0)
    return e * (1.0 - tail) ** curve


def fade_out(x, sec=0.02):
    m = min(len(x), n_of(sec))
    x[-m:] *= np.linspace(1.0, 0.0, m)
    return x


def hiss(sec, lo=4000, hi=9000, breath=True):
    n = n_of(sec)
    x = band(rng.normal(size=n), lo, hi)
    t = tt(n)
    e = env_ad(n, 0.06, sec - 0.06, 1.5)
    if breath:
        e *= 0.75 + 0.25 * np.sin(2 * np.pi * (5.0 + rng.random() * 3.0) * t)      # the breath flutters
    return x * e


def chirp(sec, f0, f1, shape="sine"):
    n = n_of(sec)
    f = np.geomspace(f0, f1, n)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) if shape == "sine" else np.sign(np.sin(ph)) * 0.5


def click(sec=0.012, f=2500):
    n = n_of(sec)
    return np.sin(2 * np.pi * f * tt(n)) * np.exp(-tt(n) * 400)


def pad(x, sec):
    out = np.zeros(n_of(sec))
    out[:min(len(x), len(out))] = x[:len(out)]
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def at(x, sec, total):
    out = np.zeros(n_of(total))
    i = n_of(sec)
    m = min(len(x), len(out) - i)
    if m > 0:
        out[i:i + m] += x[:m]
    return out


def main():
    if "types" in sys.argv:
        return species()
    # --- the creature
    for v in range(3):
        sec = 0.55 + 0.12 * v
        encode(fade_out(norm(hiss(sec, 3800 + 300 * v, 8800 + 400 * v), 0.6)), "sn_hiss_%d" % v)
    whoosh = band(rng.normal(size=n_of(0.22)), 600, 3200) * env_ad(n_of(0.22), 0.05, 0.17)
    encode(fade_out(norm(mix(pad(click(0.015, 3200), 0.24) * 1.4, whoosh * 0.7, hiss(0.24, 5000, 9500, False) * 0.5), 0.85)), "sn_strike")
    # w139 checker: sn_tongue (the flick's tick) and sn_portal (the hex portal's swell) were made but nothing played them, so they are not built or shipped. To bring one
    # back, play it from the game first, then restore its line:
    #   encode(fade_out(norm(mix(click(0.008, 5200), at(click(0.008, 4600), 0.03, 0.07)), 0.5)), "sn_tongue")
    #   sw = chirp(0.8, 55, 110) * env_ad(n_of(0.8), 0.4, 0.4, 1.0); spk = band(rng.normal(size=n_of(0.8)), 6000, 12000) * (rng.random(n_of(0.8)) < 0.004) * 8.0
    #   encode(fade_out(norm(sw + spk * env_ad(n_of(0.8), 0.3, 0.5), 0.7)), "sn_portal")
    sh = sum(chirp(0.5, 3000 * (1 + 0.37 * k), 900 * (1 + 0.37 * k)) * (0.6 ** k) for k in range(4)) * env_ad(n_of(0.5), 0.02, 0.48, 1.5)
    encode(fade_out(norm(sh * (0.7 + 0.3 * np.sin(2 * np.pi * 23 * tt(len(sh)))), 0.55)), "sn_unthread")

    species()


def species():
    # --- the species
    def crackle(sec, rate=60.0):
        n = n_of(sec)
        imp = (rng.random(n) < rate / SR) * rng.normal(size=n) * 3.0
        return band(imp, 900, 6000)

    def blaze(sec, big):
        n = n_of(sec)
        roar = band(rng.normal(size=n), 120, 900) * (0.9 if big else 0.25)
        return (hiss(sec, 2500, 7000) * 0.6 + crackle(sec, 140 if big else 70) + roar) * env_ad(n, 0.02, sec - 0.02, 1.4)

    def frost(sec, big):
        n = n_of(sec)
        bells = sum(np.sin(2 * np.pi * f * tt(n)) * np.exp(-tt(n) * (6 + 2 * k)) for k, f in enumerate([2093, 2637, 3136, 4186]))
        return hiss(sec, 5000, 10000) * 0.5 + bells * (0.45 if big else 0.3) + (band(rng.normal(size=n), 200, 1200) * env_ad(n, 0.01, 0.3) * 0.6 if big else 0)

    def shock(sec, big):
        n = n_of(sec)
        t = tt(n)
        rate = np.where((t * 18.0) % 1.0 < 0.5, 1.0, 0.0)                        # a rattle rhythm made of electric ticks
        ticks = (rng.random(n) < 900 / SR) * rate * rng.normal(size=n) * 4.0
        buzz = np.sign(np.sin(2 * np.pi * 120 * t)) * 0.18 * (1 if big else 0.6)
        return (band(ticks, 1500, 8000) + buzz + hiss(sec, 4000, 9000) * 0.3) * env_ad(n, 0.01, sec - 0.01, 1.2)

    def acid(sec, big):
        n = n_of(sec)
        bub = sum(at(np.sin(2 * np.pi * np.geomspace(300 + rng.random() * 500, 900 + rng.random() * 800, n_of(0.04)) * tt(n_of(0.04))) * np.hanning(n_of(0.04)),
                     rng.random() * (sec - 0.05), sec) for _ in range(30 if big else 14))
        return (hiss(sec, 2000, 6500) * 0.7 + bub * 0.35) * env_ad(n, 0.02, sec - 0.02, 1.2)

    def swarm(sec, big):
        n = n_of(sec)
        out = np.zeros(n)
        for _ in range(9 if big else 5):                                          # many small voices chittering
            f = 2200 + rng.random() * 2600
            am = (np.sin(2 * np.pi * (25 + rng.random() * 20) * tt(n)) > 0.3).astype(float)
            out += np.sin(2 * np.pi * f * tt(n) + 3 * np.sin(2 * np.pi * 37 * tt(n))) * am * (0.4 + 0.6 * rng.random())
        return (band(out, 1800, 7000) * 0.6 + hiss(sec, 5000, 9000) * 0.4) * env_ad(n, 0.02, sec - 0.02, 1.3)

    def gravity(sec, big):
        n = n_of(sec)
        t = tt(n)
        growl = np.sin(2 * np.pi * np.geomspace(48, 32 if big else 40, n) * t) * (1 + 0.5 * np.sin(2 * np.pi * 11 * t))
        return (growl * 0.8 + band(rng.normal(size=n), 60, 400) * 0.5 + hiss(sec, 3000, 7000) * 0.25) * env_ad(n, 0.05 if not big else 0.15, sec - 0.15, 1.2)

    # w149-freedom: the two new types, and the WEB of every type (what a web of the type sounds like as it lands and as it catches: 0.34 s, the type's voice over a thread snap)
    def venom(sec, big):
        n = n_of(sec)
        t = tt(n)
        rattle = band(rng.normal(size=n), 3000, 6500) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * (34 if big else 42) * t)))      # a rattlesnake's tail
        spit = at(hiss(0.18, 1500, 5000, False), 0.05, sec) * (1.6 if big else 0.8)
        return (rattle * 0.8 + spit) * env_ad(n, 0.03, sec - 0.03, 0.8)

    def void(sec, big):
        n = n_of(sec)
        t = tt(n)
        rev = np.clip(t / (sec * 0.72), 0, 1) ** 3 * (t < sec * 0.72)                                                          # sucked in backwards, then a dead low drop
        drop = np.where(t > sec * 0.72, np.sin(2 * np.pi * 52 * t) * np.exp(-(t - sec * 0.72) * 9), 0.0)
        return band(rng.normal(size=n), 200, 2600) * rev * 0.9 + sum(np.sin(2 * np.pi * f * t) for f in (311, 330, 466)) * rev * 0.16 + drop * (1.3 if big else 0.7)

    voices = {"blaze": blaze, "frost": frost, "shock": shock, "acid": acid, "swarm": swarm, "gravity": gravity, "venom": venom, "void": void}
    old = "all" not in sys.argv          # the files of w139 stay byte for byte unless asked for
    for name, fn in voices.items():
        if not old or name in ("venom", "void"):
            encode(fade_out(norm(fn(0.34, False), 0.6)), "sn_%s_throw" % name)
            encode(fade_out(norm(fn(0.7, True), 0.85)), "sn_%s_burst" % name)
        n = n_of(0.34)
        twang = chirp(0.34, 900, 240) * np.exp(-tt(n) * 16) * 0.5
        encode(fade_out(norm(pad(fn(0.29, False), 0.34) * 0.8 + twang + pad(click(0.012, 1800), 0.34) * 0.8, 0.7)), "sn_%s_web" % name)


if __name__ == "__main__":
    main()
