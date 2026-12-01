#!/usr/bin/env python3
"""Wave 134 (w134-weapons, owner round 9): the voices of the four new energy weapons, pure synthesis (our own tones and noise, no recordings, nothing copied from any game).

  shot_w134_solar   SOLAR BOLTCASTER: a quick bright chirp with a warble and a hiss, 3 takes (a fast plasma bolt)
  shot_w134_hex     HEXCHARGE PISTOL light tap: a short soft 'tchew', 3 takes
  shot_w134_hexfull HEXCHARGE PISTOL charged release: a heavy falling whoomp with crackle, 2 takes
  wm_w134_hexcharge the pistol's charge-up: a rising whine (0.9 s), 2 takes
  shot_w134_fang    EMBERFANG BLADE swing: a band-swept whoosh over a low sizzling hum, 3 takes
  wm_w134_lunge     the blade's lunge: a rushing rise into a hit, 2 takes
  shot_w134_zenith  ZENITH LONGBEAM: a crack, a sub drop and a long shimmering falling ring, 2 takes
  wm_w134_zcharge   the beam rifle's charge-up (1.0 s), 2 takes
  w134_vent         the boltcaster venting its heat: a steam hiss and a falling tone, 2 takes
Run: python3 tools/audio/make_w134_energy.py [out_dir]     (numpy and ffmpeg; then tools/import.sh)
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_real as mrl  # noqa: E402
import make_weapons_v4 as v4  # noqa: E402

SR = mrl.SR
tone = v4.tone
noise_burst = v4.noise_burst
sm = v4.sm
n_ = v4.n_


def fm(f0, f1, dur, mod_f, mod_k, decay, attack=0.002):
    """A falling or rising tone with a vibrato (the warble of plasma)."""
    n = n_(dur)
    t = np.arange(n) / SR
    f = f0 * (f1 / f0) ** (t / dur) * (1.0 + mod_k * np.sin(2 * np.pi * mod_f * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph)
    return x * np.minimum(1.0, t / attack) * np.exp(-t * decay)


def rise(f0, f1, dur, seed):
    n = n_(dur)
    t = np.arange(n) / SR
    f = f0 * (f1 / f0) ** (t / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.minimum(1.0, t / (dur * 0.85)) ** 1.5 * np.minimum(1.0, (dur - t) / 0.03)
    x = (np.sin(ph) + 0.3 * np.sin(2.01 * ph) + 0.2 * np.sin(3.02 * ph)) * env
    return x + noise_burst(seed, dur, 2500, 9000, 0.5, attack=dur * 0.8) * 0.12 * env


def crackle(seed, dur, rate=180.0):
    rng = np.random.default_rng(seed)
    n = n_(dur)
    x = np.zeros(n)
    k = int(dur * rate)
    for p in rng.integers(0, n - 200, k):
        x[p:p + 60] += rng.standard_normal(60) * np.exp(-np.arange(60) / 12.0)
    t = np.arange(n) / SR
    return x * np.exp(-t * 5.0)


def build():
    ms = v4.master_set
    ms("shot_w134_solar", [lambda i=i: sm([fm(1500 + 120 * i, 420, 0.22, 38 + 6 * i, 0.06, 16.0), noise_burst(300 + i, 0.16, 3000, 10000, 26.0) * 0.35,
                                             tone(140, 0.12, decay=30.0, f1=70.0) * 0.6], 0.26) for i in range(3)], -12.0, 7.0, 120.0, 0.05, 0.26)
    ms("shot_w134_hex", [lambda i=i: sm([fm(950 + 60 * i, 330, 0.16, 22, 0.04, 20.0), noise_burst(310 + i, 0.08, 1500, 7000, 40.0) * 0.3], 0.18) for i in range(3)], -12.0, 7.0, 150.0, 0.04, 0.18)
    ms("shot_w134_hexfull", [lambda i=i: sm([fm(700 + 50 * i, 70, 0.7, 9, 0.08, 4.0), tone(90, 0.5, decay=7.0, f1=40.0, harm=(1.0, 0.5)) * 0.9, crackle(320 + i, 0.6) * 0.25,
                                               noise_burst(330 + i, 0.4, 800, 6000, 8.0) * 0.3], 0.8) for i in range(2)], -9.0, 6.5, 50.0, 0.12, 0.8)
    ms("wm_w134_hexcharge", [lambda i=i: rise(300 + 30 * i, 1700 + 100 * i, 0.9, 340 + i) for i in range(2)], -16.0, 8.0, 150.0, 0.03, 0.92)
    ms("shot_w134_fang", [lambda i=i: sm([noise_burst(350 + i, 0.3, 500 + 200 * i, 4000, 9.0, attack=0.05) * 0.9, tone(105 + 8 * i, 0.3, decay=8.0, harm=(1.0, 0.6, 0.3)) * 0.35,
                                            crackle(360 + i, 0.3, 120.0) * 0.12, fm(620, 380, 0.25, 50, 0.03, 10.0) * 0.2], 0.32) for i in range(3)], -12.0, 7.5, 70.0, 0.06, 0.32)
    ms("wm_w134_lunge", [lambda i=i: sm([noise_burst(370 + i, 0.32, 300, 6000, 3.0, attack=0.25) * 0.8, rise(200, 900, 0.3, 380 + i) * 0.4], 0.34) for i in range(2)], -13.0, 8.0, 80.0, 0.04, 0.34)
    ms("shot_w134_zenith", [lambda i=i: sm([noise_burst(390 + i, 0.06, 2000, 11000, 60.0) * 0.9, tone(60, 0.6, decay=6.0, f1=32.0, harm=(1.0, 0.4)) * 0.8,
                                              fm(2400 + 100 * i, 900, 1.1, 7, 0.015, 3.2) * 0.45, fm(3300, 1500, 0.9, 11, 0.02, 4.0) * 0.2], 1.15) for i in range(2)], -8.0, 6.5, 40.0, 0.2, 1.15)
    ms("wm_w134_zcharge", [lambda i=i: rise(180 + 20 * i, 2200 + 150 * i, 1.0, 400 + i) for i in range(2)], -16.0, 8.0, 120.0, 0.03, 1.02)
    ms("w134_vent", [lambda i=i: sm([noise_burst(410 + i, 0.9, 1800, 9000, 2.6, attack=0.02) * 0.8, tone(900, 0.6, decay=5.0, f1=300.0) * 0.25], 0.95) for i in range(2)], -12.0, 8.0, 300.0, 0.2, 0.95)


def main():
    args = sys.argv[1:]
    if args:
        mrl.OUT = args[0]
    os.makedirs(mrl.OUT, exist_ok=True)
    build()
    print("w134 energy weapon sounds written to", mrl.OUT)


if __name__ == "__main__":
    main()
