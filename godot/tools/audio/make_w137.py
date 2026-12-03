#!/usr/bin/env python3
"""Wave 137 audio: the sounds the functionality audit found missing (docs/sprint/audit_w137/audio.md). All synthesised here (numpy), mono OGG to stay in the size budget.

  footsteps   step_{grass,dirt,sand,snow,rock}_0..2      natural ground outside the city (A6)
  landings    land_{grass,dirt,sand,snow,rock}_0..1
  ambience    nature_leaves (loop)                       leaves and grass in the wind, the bed outside the city (A7)
  vehicles    tyre_burst, air_crash_0..1 (A10), hull_wash (loop: a boat's hull through water, A16)
  world       npc_blip_0..2 (dialogue), door_open, door_close, garage_door, spike_deploy, tank_gear (A16)

Run: python3 tools/audio/make_w137.py [name patterns]
"""
import fnmatch
import os
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_audio as ma  # noqa: E402,F401
from make_audio import SR, band, expenv, saturate, white, reverb, fm_bell, sine_sweep  # noqa: E402
import make_library as ml  # noqa: E402
from make_library import R, wet, scatter, modal  # noqa: E402
import make_music as mm  # noqa: E402


def _n(sec):
    return int(sec * SR)


def _sw(dur, f0, f1, n):
    s, _ = sine_sweep(dur, f0, f1)
    o = np.zeros(n)
    k = min(n, len(s))
    o[:k] = s[:k]
    return o


def _swell(n, peak_t, tau_in, tau_out):
    t = np.arange(n) / SR
    return np.where(t < peak_t, np.exp((t - peak_t) / tau_in), np.exp(-(t - peak_t) / tau_out))


def _noise(n, seed):
    return np.random.default_rng(seed).standard_normal(n)


# ------------------------------------------------------------------ footsteps on natural ground
def step_grass(seed):
    r = R(seed)
    n = _n(0.32)
    j = r.uniform(0.85, 1.2)
    x = band(white(n, seed), 1800 * j, 9000, 2) * _swell(n, 0.018, 0.008, 0.045) * 0.7          # blades brushed aside: a soft swish, no hard attack
    x += scatter(n, r, int(r.integers(5, 10)), 0.0, 0.14, 2500, 9000, 0.004, 0.22)                # stalks
    x += _sw(0.09, 150 * j, 70, n) * expenv(n, 0.03) * 0.45                                       # the soft earth under it
    return ml.done(saturate(x, 1.1), -23.0, 90.0, fout=0.1, max_len=0.32)


def step_dirt(seed):
    r = R(seed)
    n = _n(0.3)
    j = r.uniform(0.85, 1.2)
    x = band(white(n, seed), 500 * j, 4200, 2) * expenv(n, 0.016) * 0.8                           # a dry crunch
    x += scatter(n, r, int(r.integers(3, 7)), 0.0, 0.1, 900, 5000, 0.007, 0.35)                   # grit and small stones
    x += _sw(0.1, 170 * j, 75, n) * expenv(n, 0.035) * 0.7
    return ml.done(saturate(x, 1.25), -22.0, 80.0, fout=0.1, max_len=0.3)


def step_sand(seed):
    r = R(seed)
    n = _n(0.36)
    j = r.uniform(0.9, 1.15)
    x = band(white(n, seed), 900 * j, 5500, 2) * _swell(n, 0.03, 0.012, 0.06) * 0.8               # the foot sinks: a long dull hiss
    x += band(white(n, seed + 5), 3000, 9000, 2) * _swell(n, 0.05, 0.02, 0.05) * 0.2              # grains running
    x += _sw(0.08, 120 * j, 60, n) * expenv(n, 0.04) * 0.35
    return ml.done(x, -23.0, 80.0, fout=0.12, max_len=0.36)


def step_snow(seed):
    r = R(seed)
    n = _n(0.4)
    j = r.uniform(0.9, 1.15)
    x = band(white(n, seed), 1400 * j, 6000, 2) * _swell(n, 0.035, 0.014, 0.05) * 0.6             # the crust gives
    t = np.arange(n) / SR
    creak = np.sin(2 * np.pi * (520 * j + 260 * t / 0.12) * t) * band(white(n, seed + 2), 300, 3000, 2)
    x += creak * _swell(n, 0.045, 0.02, 0.04) * 1.6                                               # the squeak of packed snow
    x += scatter(n, r, int(r.integers(6, 12)), 0.01, 0.13, 2000, 7000, 0.003, 0.2)
    x += _sw(0.08, 110 * j, 55, n) * expenv(n, 0.04) * 0.3
    return ml.done(x, -23.0, 90.0, fout=0.12, max_len=0.4)


def step_rock(seed):
    r = R(seed)
    n = _n(0.3)
    j = r.uniform(0.9, 1.2)
    x = band(white(n, seed), 1600 * j, 8000, 2) * expenv(n, 0.004) * 0.9                          # a hard sole tick
    x += modal(n, np.array([620, 1340, 2210]) * j * r.uniform(0.94, 1.06, 3), [0.022, 0.016, 0.012], [0.3, 0.2, 0.12])
    x += scatter(n, r, int(r.integers(1, 4)), 0.02, 0.12, 1800, 6000, 0.006, 0.3)                 # a pebble rolls
    x += _sw(0.06, 210 * j, 100, n) * expenv(n, 0.02) * 0.5
    return ml.done(wet(saturate(x, 1.2), 0.3, mix=0.1, seed=seed), -22.0, 110.0, fout=0.1, max_len=0.3)


STEPS = {"grass": step_grass, "dirt": step_dirt, "sand": step_sand, "snow": step_snow, "rock": step_rock}


def land(seed, surface):
    x = STEPS[surface](seed + 900)
    n = _n(0.5)
    o = np.zeros(n)
    o[:len(x)] = x / (np.max(np.abs(x)) + 1e-9) * 0.9
    second = STEPS[surface](seed + 901)                                                             # two feet, a few milliseconds apart
    k = _n(0.025)
    m = min(len(second), n - k)
    o[k:k + m] += second[:m] / (np.max(np.abs(second)) + 1e-9) * 0.6
    o += _sw(0.22, 130, 50, n) * expenv(n, 0.07) * (0.75 if surface != "rock" else 0.5)           # the body's weight
    return ml.done(o, -17.0, 60.0, fout=0.12, max_len=0.5)


# ------------------------------------------------------------------ ambience
def nature_leaves():
    n = _n(6.0)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for i, (lo, hi, rate, ph) in enumerate(((1800, 7000, 1.0 / 6.0, 0.0), (900, 3500, 2.0 / 6.0, 1.7), (3500, 10000, 3.0 / 6.0, 4.1))):
        gust = 0.55 + 0.45 * np.sin(2 * np.pi * rate * t + ph)                                      # whole periods in 6 s: the loop seam is clean
        x += ma.fft_filter(_noise(n, 700 + i), lo=lo, hi=hi, order=2) * gust * (0.6 if i else 1.0)
    return ml.done_loop(x, -16.0, 250.0)


# ------------------------------------------------------------------ vehicles
def tyre_burst():
    n = _n(0.7)
    x = band(white(n, 41), 300, 9000, 2) * expenv(n, 0.012) * 1.6                                  # the bang
    x += _sw(0.12, 260, 60, n) * expenv(n, 0.04) * 1.1
    x += band(white(n, 42), 2500, 11000, 2) * expenv(n, 0.14) * 0.5                               # the air leaving
    flap = band(white(n, 43), 200, 1800, 2) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 17 * np.arange(n) / SR))) * _swell(n, 0.2, 0.05, 0.15) * 0.5
    x += flap                                                                                       # the carcass slapping the arch
    return ml.done(reverb(saturate(x, 1.5), 0.5, wet=0.15, seed=4), -11.0, 60.0, fout=0.15, max_len=0.7)


def air_crash(seed):
    r = R(seed)
    n = _n(1.6)
    x = band(white(n, seed), 60, 5000, 2) * expenv(n, 0.09) * 1.5                                  # the airframe folds
    x += _sw(0.5, 180, 34, n) * expenv(n, 0.22) * 1.4                                             # the ground takes it
    x += modal(n, np.array([310, 540, 870, 1420, 2300]) * r.uniform(0.9, 1.1, 5), [0.25, 0.2, 0.16, 0.1, 0.07], [0.45, 0.4, 0.3, 0.22, 0.15])   # torn skin ringing
    x += scatter(n, r, int(r.integers(14, 22)), 0.05, 1.1, 900, 8000, 0.012, 0.5, shape=1.6)       # debris raining
    x += band(white(n, seed + 7), 2000, 9000, 2) * _swell(n, 0.12, 0.03, 0.2) * 0.5               # glass and panels
    return ml.done(reverb(saturate(x, 1.8), 1.1, wet=0.25, damp=0.5, seed=seed), -9.0, 40.0, fout=0.3, max_len=1.6)


def hull_wash():
    n = _n(4.0)
    t = np.arange(n) / SR
    x = ma.fft_filter(_noise(n, 81), lo=250, hi=3200, order=2) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.5 * t))                 # water torn along the hull
    x += ma.fft_filter(_noise(n, 82), lo=2500, hi=9000, order=2) * (0.35 + 0.25 * np.sin(2 * np.pi * 1.25 * t + 1.1))      # spray
    x += ma.fft_filter(_noise(n, 83), lo=60, hi=260, order=2) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.75 * t + 2.0)) * 0.8     # the slap under the bow
    return ml.done_loop(x, -14.0, 50.0)


# ------------------------------------------------------------------ world
def _clk(n, seed, body, tau, lo, hi, g, t0):
    return ml._click(n, seed, body, tau, lo, hi, g, None, t0)


def npc_blip(seed):
    r = R(seed)
    n = _n(0.16)
    f = 520.0 * r.uniform(0.9, 1.25)
    b = fm_bell(0.16, f, 2.0, 1.2, 0.05, 0.04, seed=seed)
    x = np.zeros(n)
    k = min(n, len(b))
    x[:k] = b[:k] * 0.8                                                                            # a short soft comm chirp when a line opens
    x += _sw(0.05, f * 1.5, f * 2.0, n) * expenv(n, 0.02) * 0.25
    return ml.done(x, -20.0, 200.0, fout=0.05, max_len=0.16)


def door_open():
    n = _n(0.55)
    x = band(white(n, 21), 800, 6000, 2) * _swell(n, 0.16, 0.06, 0.12) * 0.5                       # the pneumatic slide
    x += _sw(0.3, 260, 420, n) * _swell(n, 0.14, 0.05, 0.1) * 0.25                                # servo rising
    x += _clk(n, 22, 180, 0.02, 1200, 5000, 0.7, 0.0)                                             # latch
    return ml.done(reverb(x, 0.4, wet=0.2, seed=6), -18.0, 100.0, fout=0.1, max_len=0.55)


def door_close():
    n = _n(0.5)
    x = band(white(n, 23), 700, 5000, 2) * _swell(n, 0.1, 0.05, 0.08) * 0.45
    x += _sw(0.25, 400, 240, n) * _swell(n, 0.08, 0.04, 0.08) * 0.25                              # servo falling
    x += _clk(n, 24, 120, 0.035, 600, 3500, 1.0, 0.2)                                             # it seats with a thud
    return ml.done(reverb(x, 0.4, wet=0.2, seed=6), -18.0, 90.0, fout=0.1, max_len=0.5)


def garage_door():
    n = _n(1.1)
    t = np.arange(n) / SR
    x = _sw(1.0, 90, 130, n) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 26 * t))) * _swell(n, 0.5, 0.2, 0.25) * 0.6    # the chain motor
    x += scatter(n, R(31), 16, 0.05, 0.95, 1200, 5000, 0.01, 0.35)                                # slats rattling in the guides
    x += _clk(n, 32, 150, 0.03, 800, 4000, 1.0, 0.95)
    return ml.done(reverb(saturate(x, 1.3), 0.6, wet=0.22, seed=8), -15.0, 70.0, fout=0.15, max_len=1.1)


def spike_deploy():
    n = _n(0.5)
    x = np.zeros(n)
    r = R(51)
    for k in range(6):                                                                              # the strip unrolls: steel links hitting the road
        t0 = 0.03 + 0.045 * k
        x += modal(n, np.array([1900, 3100, 4700]) * r.uniform(0.9, 1.1, 3), [0.03, 0.02, 0.015], [0.3, 0.22, 0.15], t0=t0) * (1.0 - 0.08 * k)
        x += _clk(n, 52 + k, 240, 0.01, 2000, 8000, 0.5, t0)
    return ml.done(reverb(x, 0.35, wet=0.15, seed=9), -15.0, 150.0, fout=0.1, max_len=0.5)


def tank_gear():
    n = _n(0.6)
    x = _clk(n, 61, 90, 0.05, 300, 2500, 1.2, 0.0)                                                # a heavy mechanical clunk (hull lock, brace, pivot)
    x += modal(n, np.array([210, 480, 930]), [0.12, 0.08, 0.05], [0.4, 0.25, 0.15], t0=0.01)
    x += band(white(n, 62), 1500, 7000, 2) * _swell(n, 0.2, 0.04, 0.1) * 0.25                     # hydraulics
    return ml.done(reverb(saturate(x, 1.5), 0.5, wet=0.2, seed=10), -13.0, 50.0, fout=0.15, max_len=0.6)


ONESHOTS = {"tyre_burst": tyre_burst, "door_open": door_open, "door_close": door_close, "garage_door": garage_door, "spike_deploy": spike_deploy, "tank_gear": tank_gear}
LOOPS = {"nature_leaves": nature_leaves, "hull_wash": hull_wash}


def main():
    only = sys.argv[1:]
    out_dir = ml.OUT_DEFAULT

    def want(name):
        return not only or any(fnmatch.fnmatch(name, p) for p in only)

    jobs = []
    for si, nm in enumerate(STEPS):
        for i in range(3):
            jobs.append(("step_%s_%d" % (nm, i), lambda nm=nm, i=i, si=si: STEPS[nm](3700 + i * 13 + si * 100)))
        for i in range(2):
            jobs.append(("land_%s_%d" % (nm, i), lambda nm=nm, i=i, si=si: land(3900 + i * 17 + si * 100, nm)))
    for i in range(2):
        jobs.append(("air_crash_%d" % i, lambda i=i: air_crash(4100 + i * 29)))
    for i in range(3):
        jobs.append(("npc_blip_%d" % i, lambda i=i: npc_blip(4200 + i * 11)))
    for name, fn in ONESHOTS.items():
        jobs.append((name, fn))
    for name, fn in LOOPS.items():
        jobs.append((name, fn))
    tmp = tempfile.mkdtemp(prefix="qt_w137_")
    total = 0
    for name, fn in jobs:
        if not want(name):
            continue
        x = fn()
        path = os.path.join(out_dir, name + ".ogg")
        mm.to_ogg(x[None, :], path, 2 if name in LOOPS else 3, tmp)
        total += os.path.getsize(path)
        print("%-18s %5.2f s %6d B" % (name, len(x) / SR, os.path.getsize(path)), flush=True)
    print("total %.1f KB" % (total / 1024.0))


if __name__ == "__main__":
    main()
