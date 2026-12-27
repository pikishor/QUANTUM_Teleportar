#!/usr/bin/env python3
"""Wave 148: nine more tracks for the calm score, one per district and one per kind of ride (score_w146 gap 4: "11 moods of one track").

    track     BPM  key                  what it is
    spice     102  D phrygian dominant  NEON MARKET: sitar line over hand drums, a reed organ drone, plucked bass
    forge      84  C minor              FOUNDRY ROW: half-time stomp, anvil and tom hits, synth brass, a growling bass, muted guitar
    rain       74  E dorian             RAIN SLUMS: brushes, electric piano chords, upright bass, a lonely saxophone
    glass     118  A lydian             GLASS TOWERS: crystal and marimba in crossing patterns, a choir pad, a soft 808
    drive     110  F# minor             a car: gated electronic drums, octave bass, saw arpeggio and a square lead
    redline   170  C# minor             a bike or a hover craft: broken beat, a sliding bass, stabs
    iron       68  B minor              a truck, a bus, a tank: contrabass and tuba, slow drums, a church organ, low strings
    ascent    132  G major              a helicopter, a plane: strings, harp, horn, rolling timpani
    undertow   90  Bb major             a boat: offbeat organ, fretless bass, steel drums, shaker

Written as notes in this file (our own compositions), kept as MIDI in tools/music/midi/<track>_<stem>.mid, rendered with FluidSynth and the FluidR3 GM SoundFont (MIT licence)
like the four older tracks (compose.py, whose helpers and mastering this file uses). Five stems each, as Sfx wants them. A stem is as long as its own phrase (perc 2 bars, pad, pulse and bass 4,
lead 8): the synchronized stream loops each by itself, every length is a whole number of bars and a bar is a whole number of samples, so they never drift apart.
Mastering: 30 Hz high-pass, the five stems (tiled to 8 bars) to -22 LUFS with one shared limiter at -8 dBFS.

Run: python3 tools/music/compose_w148.py [--only spice forge] [--out assets/audio] [--packer <lossless ogg optimiser>]     needs what compose.py needs
Writes tools/music/manifest_w148.json: loudness, peak and seam measured on the encoded files. Nobody has LISTENED to these tracks: numbers only.
"""
import argparse
import json
import os
import subprocess
import sys

import mido
import numpy as np
from scipy import signal

import compose as C
from compose import Part, am, humanize, mid, pc, voicing, parse_line, bass_root, chord_pcs, jitter

SR = 44100
BARS = {"pad": 4, "pulse": 4, "bass": 4, "perc": 2, "lead": 8}
RATE = {"pad": 24000, "pulse": 24000, "bass": 12000, "perc": 32000, "lead": 24000}      # what each stem needs: a bar is a whole number of samples at every one of them (Track.bar)
QUALITY = {"pad": 0.0, "pulse": 0.0, "bass": 0.0, "perc": 0.0, "lead": 0.0}
LEVEL = {"pad": -28.0, "pulse": -30.5, "bass": -28.0, "perc": -28.5, "lead": -28.0}      # LUFS of each stem before the track is brought to its target
KICK, RIM, SNARE, CLAP, HAT, OHAT, CRASH, RIDE = C.KICK, C.RIM, C.SNARE, C.CLAP, C.HAT, C.OHAT, C.CRASH, C.RIDE


def ch(program, vol=100, pan=64, rev=50, cho=0, drum=False):
    return dict(program=program, vol=vol, pan=pan, rev=rev, cho=cho, drum=drum)


class Track:
    def __init__(self, name, bpm, chords, trims):
        self.name, self.bpm, self.chords, self.trims = name, bpm, [(pc(r), q) for r, q in chords], trims      # one chord a bar, 8 bars (bass and pulse play the first 4: they repeat under bars 5-8)
        assert len(chords) == 8 and all(chords[i] == chords[i + 4] for i in range(4)), name + ": bars 5-8 must carry the chords of bars 1-4 (the short stems repeat)"
        self.parts = {}
        self.bar = 882 * int(round(4 * 60.0 / bpm * SR / 882))              # whole at 44100, 32000, 24000 and 12000 Hz (20 ms steps: the tempo moves by less than 0.5 %)

    def pad(self, *voices, lo=50, hi=74, legato=1.0):
        """held chords; voices = (channel dict, velocity, octave shift, notes taken)"""
        p = Part({i: v[0] for i, v in enumerate(voices)})
        prev = None
        for b in range(4):
            r, q = self.chords[b]
            v = voicing(r, q, prev, lo, hi, skip_root=False)
            prev = v
            for i, (_, vel, shift, take) in enumerate(voices):
                for n in (v[-take:] if take else v):
                    p.add(i, n + shift, b * 4, 4 * legato + 0.05, vel + (4 if b % 2 else 0))
        self.parts["pad"] = p

    def arp(self, chan, steps, octs=(0,), lo=60, hi=79, dur=0.2, vel=74, order="updown", extra=None):
        """steps: 16th positions in a bar"""
        p = Part({0: chan})
        for b in range(4):
            r, q = self.chords[b]
            v = voicing(r, q, None, lo, hi, skip_root=False)
            seq = v + (v[-2:0:-1] if order == "updown" else [])
            for i, st in enumerate(steps):
                p.add(0, seq[(i + b) % len(seq)] + 12 * octs[i % len(octs)], b * 4 + st * 0.25, dur, vel if st % 4 == 0 else vel - 16)
        if extra:
            extra(p)
        self.parts["pulse"] = p

    def bassline(self, chan, pattern, lo=34, vel=92):
        """pattern: [(16th step, role, length in 16ths)] per bar (one list, or four)"""
        p = Part({0: chan})
        for b in range(4):
            r, q = self.chords[b]
            nr, _ = self.chords[(b + 1) % 4]
            root, nxt = bass_root(r, lo), bass_root(nr, lo)
            for st, role, ln in (pattern[b] if isinstance(pattern[0], list) else pattern):
                p.add(0, C.role_pitch(role, root, q, nxt), b * 4 + st * 0.25, ln * 0.25 * 0.92, vel if st == 0 else vel - 12)
        self.parts["bass"] = p

    def drums(self, kit, rows, vol=100):
        """rows: {note: (32 characters: a digit = loudness 1..9, '.' = nothing)}"""
        p = Part({9: ch(kit, vol, 64, 30, 0, True)})
        for note, text in rows.items():
            text = text.replace(" ", "")
            assert len(text) == 32, (self.name, note, len(text))
            for i, c in enumerate(text):
                if c != ".":
                    p.add(9, note, i * 0.25, 0.2, 14 + int(c) * 12)
        self.parts["perc"] = p

    def lead(self, chan, bars, vel=84, legato=0.9, second=None):
        p = Part({0: chan} if second is None else {0: chan, 1: second})
        for b, text in enumerate(bars):
            line = parse_line(text, b * 4)
            tot = sum(float(t.split()[1]) for t in text.split(","))
            assert abs(tot - 4) < 1e-9, (self.name, b, tot)
            for i, (n, s, d) in enumerate(line):
                p.add(0, n, s, d * legato, vel + (6 if s % 1.0 == 0 else 0))
                if second is not None:
                    p.add(1, n - 12, s + 0.02, d * legato, vel - 22)
        self.parts["lead"] = p


def build():
    out = []
    # --- districts
    t = Track("spice", 102, [("D", ""), ("Eb", "maj7"), ("C", "m7"), ("D", "7")] * 2, {"lead": 1.0, "perc": 0.0, "pulse": -1.0, "pad": -2.0})
    t.pad((ch(20, 80, 58, 60), 58, 0, 0), (ch(48, 60, 74, 80), 40, 12, 2), lo=50, hi=69)
    t.arp(ch(107, 100, 44, 50), [0, 3, 4, 6, 8, 10, 11, 14], lo=62, hi=79, dur=0.35, vel=82)
    t.bassline(ch(32, 110, 64, 20), [(0, "R", 3), (3, "O", 2), (6, "5", 2), (8, "R", 3), (11, "5", 2), (14, "A", 2)], vel=98)
    t.drums(0, {60: "7..4..6...6.4...7..4..6...6.45.6", 61: "..4..3..5..3..4...4..3..5..3..4.", 63: "....6.......6.......6.......6..7", 64: "8.....4.7.......8.....4.7....4..", 54: "3.5.3.5.3.5.3.5.3.5.3.5.3.5.3.5.", 41: "8.......6.4.....8.......6.4....."})
    t.lead(ch(104, 112, 72, 70), ["D5 .75, Eb5 .25, F#5 1, Eb5 .5, D5 1.5", "Bb4 .5, D5 .5, Eb5 1, G5 .5, F#5 .5, Eb5 1", "G5 .75, F5 .25, Eb5 .5, D5 .5, C5 1, Eb5 1", "D5 1, C5 .5, Bb4 .5, A4 1, F#4 1",
        "A5 .75, G5 .25, F#5 .5, G5 .5, A5 1, F#5 1", "G5 .5, F#5 .5, Eb5 1, D5 .5, Eb5 .5, Bb4 1", "C5 .5, D5 .5, Eb5 .5, F5 .5, G5 1, Eb5 1", "F#5 .5, Eb5 .5, D5 .5, C5 .5, D5 2"], 88, 0.85)
    out.append(t)
    t = Track("forge", 84, [("C", "m"), ("C", "m"), ("Ab", ""), ("G", "7")] * 2, {"perc": 1.5, "bass": 1.0, "pad": -2.0, "lead": -1.5})
    t.pad((ch(62, 82, 60, 60), 56, -12, 0), (ch(44, 70, 74, 70), 50, 0, 3), lo=50, hi=70)
    t.arp(ch(28, 104, 80, 30), [0, 2, 3, 6, 8, 10, 11, 14], lo=48, hi=63, dur=0.12, vel=88, order="up")
    t.bassline(ch(38, 112, 64, 10), [(0, "R", 3), (3, "R", 1), (6, "R", 2), (10, "3", 2), (12, "R", 2), (14, "A", 2)], lo=29, vel=104)
    t.drums(16, {KICK: "9.....7...8.....9.....7...8..7..", SNARE: "........9...............9......5", HAT: "4.3.4.3.4.3.4.3.4.3.4.3.4.3.4.3.", 67: "....6......6........6..6...6....", 45: "............................6.7.", 43: "..............6...............7.", 56: "2...2...2...2...2...2...2...2..."})
    t.lead(ch(29, 88, 52, 60), ["C4 1.5, Eb4 .5, G4 1, F4 .5, Eb4 .5", "D4 1, Eb4 .5, D4 .5, C4 2", "Ab4 1.5, G4 .5, F4 .5, Eb4 .5, C4 1", "B3 1, D4 1, F4 1, D4 1",
        "G4 1.5, Ab4 .5, G4 .5, F4 .5, Eb4 1", "F4 .5, G4 .5, Eb4 1, C4 2", "C5 1, Bb4 .5, Ab4 .5, G4 1, F4 1", "G4 1.5, F4 .5, D4 1, B3 1"], 80, 0.95)
    out.append(t)
    t = Track("rain", 74, [("E", "m9"), ("A", "7"), ("C", "maj7"), ("B", "m7")] * 2, {"lead": 0.0, "pad": -1.0, "perc": -2.0})
    t.pad((ch(4, 96, 58, 70, 40), 62, 0, 0), (ch(89, 60, 72, 90), 38, 12, 2), lo=52, hi=72)
    t.arp(ch(11, 84, 40, 100), [0, 5, 8, 11, 14], lo=64, hi=83, dur=0.9, vel=60)
    t.bassline(ch(32, 116, 64, 25), [[(0, "R", 6), (6, "5", 2), (8, "7", 4), (12, "5", 2), (14, "A", 2)], [(0, "R", 5), (6, "3", 2), (8, "5", 4), (12, "7", 2), (14, "a", 2)], [(0, "R", 6), (6, "3", 2), (8, "5", 6), (14, "A", 2)],
        [(0, "R", 4), (4, "3", 4), (8, "5", 4), (12, "7", 2), (14, "a", 2)]], lo=33, vel=88)
    t.drums(40, {KICK: "7......4..5.....7......4..6.....", SNARE: "....5..2....5..3....5..2....5.23", RIDE: "5..35.3.5..35.3.5..35.3.5..35.33", 44: "....4.......4.......4.......4..."})
    t.lead(ch(66, 104, 70, 100), ["B4 1.5, D5 .5, E5 1.5, D5 .5", "C#5 1, B4 .5, A4 .5, G4 2", "R .5, G4 .5, B4 .5, D5 .5, E5 1.5, D5 .5", "F#5 .5, E5 .5, D5 1, B4 2",
        "R 1, E5 .5, G5 .5, F#5 1, E5 1", "C#5 1.5, E5 .5, D5 .5, C#5 .5, A4 1", "B4 .75, C5 .25, D5 1, G4 2", "A4 .5, B4 .5, D5 .5, B4 .5, F#4 2"], 78, 0.95)
    out.append(t)
    t = Track("glass", 118, [("A", "add9"), ("B", ""), ("F#", "m7"), ("E", "add9")] * 2, {"pad": 0.0, "pulse": 0.0, "perc": -2.5, "lead": -2.0})
    t.pad((ch(91, 90, 54, 90, 30), 58, 0, 0), (ch(52, 60, 76, 100), 40, 0, 3), lo=54, hi=76)

    def marimba(p):
        p.channels[1] = ch(12, 100, 84, 50)
        for b in range(4):
            r, q = t.chords[b]
            v = voicing(r, q, None, 57, 74, skip_root=False)
            for i, st in enumerate(range(0, 16, 3)):
                p.add(1, v[(i * 2 + b) % len(v)], b * 4 + st * 0.25, 0.3, 74 if i % 2 == 0 else 58)
    t.arp(ch(98, 84, 40, 90), [0, 2, 4, 6, 8, 10, 12, 14], lo=69, hi=88, dur=0.4, vel=62, extra=marimba)
    t.bassline(ch(39, 100, 64, 10), [(0, "R", 6), (6, "R", 2), (10, "5", 4), (14, "O", 2)], lo=33, vel=86)
    t.drums(25, {KICK: "8.....5...7.....8.....5...7..4..", CLAP: "....6.......6.......6.......6...", HAT: "4.343.434.343.434.343.434.343.45", 75: "...4..4....4..4....4..4....4..4."})
    t.lead(ch(79, 90, 66, 110), ["E5 2, C#5 1, B4 1", "D#5 1.5, F#5 .5, B4 2", "A5 1, G#5 .5, E5 .5, C#5 2", "B4 .5, E5 .5, F#5 1, G#5 2",
        "C#6 1.5, B5 .5, A5 1, E5 1", "F#5 1, D#5 1, B4 2", "E5 .5, F#5 .5, A5 1, G#5 1, C#5 1", "B5 1, G#5 1, F#5 .5, E5 1.5"], 74, 0.95)
    out.append(t)
    # --- rides
    t = Track("drive", 110, [("F#", "m"), ("D", "maj7"), ("A", ""), ("E", "")] * 2, {"bass": 0.5, "perc": 0.5, "pulse": -2.0, "pad": -2.0, "lead": -1.0})
    t.pad((ch(90, 84, 56, 60, 50), 56, 0, 0), (ch(50, 70, 76, 70), 46, 12, 2), lo=52, hi=73)
    t.arp(ch(81, 74, 44, 60), list(range(16)), octs=(0, 0, 1), lo=61, hi=76, dur=0.16, vel=72, order="up")
    t.bassline(ch(39, 112, 64, 0), [(0, "R", 2), (2, "O", 2), (4, "R", 2), (6, "O", 2), (8, "R", 2), (10, "O", 2), (12, "5", 2), (14, "O", 2)], lo=30, vel=104)
    t.drums(24, {KICK: "9...9...9...9...9...9...9...9..6", SNARE: "....9.......9.......9.......9.6.", HAT: "4.6.4.6.4.6.4.6.4.6.4.6.4.6.4.66", OHAT: "..............5...............5.", 50: "..........................7.....", 47: "...........................7.7.."})
    t.lead(ch(80, 80, 72, 80), ["C#5 1.5, B4 .5, A4 1, F#4 1", "A4 .5, B4 .5, C#5 1, D5 1, C#5 1", "E5 1.5, C#5 .5, B4 1, A4 1", "G#4 1, B4 1, E5 2",
        "F#5 1.5, E5 .5, C#5 1, A4 1", "D5 .5, C#5 .5, B4 1, A4 1, F#4 1", "E5 1, A5 1, G#5 .5, E5 .5, C#5 1", "B4 1, G#4 .5, B4 .5, E5 1, C#5 1"], 82, 0.9, second=ch(87, 40, 56, 60))
    out.append(t)
    t = Track("redline", 170, [("C#", "m"), ("C#", "m"), ("A", ""), ("B", "")] * 2, {"perc": 1.0, "bass": 1.0, "pad": -3.0, "pulse": -2.0, "lead": -2.0})
    t.pad((ch(95, 80, 60, 70, 30), 54, 0, 0), lo=52, hi=71)
    t.arp(ch(55, 84, 72, 40), [0, 6, 10, 13], lo=61, hi=78, dur=0.18, vel=84, order="up")
    t.bassline(ch(38, 112, 64, 0), [[(0, "R", 5), (6, "R", 3), (10, "O", 2), (12, "5", 4)], [(0, "R", 5), (6, "3", 3), (10, "R", 6)], [(0, "R", 5), (6, "R", 3), (10, "O", 2), (12, "5", 4)], [(0, "R", 6), (6, "O", 2), (8, "5", 4), (12, "A", 4)]], lo=28, vel=108)
    t.drums(8, {KICK: "9.........8.....9..7......8.....", SNARE: "....9..4.4..9..4....9..4.4..9.46", HAT: "5.4.5.4.5.4.5.4.5.4.5.4.5.4.5.45", OHAT: "......5...............5.........", RIDE: "6...4...6...4...6...4...6...4..."})
    t.lead(ch(81, 72, 52, 60), ["G#4 1, C#5 1, E5 1, D#5 1", "C#5 2, B4 1, G#4 1", "A4 1, C#5 1, E5 1.5, C#5 .5", "D#5 2, F#5 1, D#5 1",
        "G#5 1.5, F#5 .5, E5 1, C#5 1", "E5 1, D#5 1, C#5 2", "A5 1, G#5 1, E5 1, C#5 1", "F#5 1, D#5 1, B4 2"], 80, 0.8)
    out.append(t)
    t = Track("iron", 68, [("B", "m"), ("G", ""), ("E", "m"), ("F#", "7")] * 2, {"bass": 1.5, "perc": 0.5, "pad": -1.0, "pulse": -2.0, "lead": -1.0})
    t.pad((ch(19, 76, 58, 90), 50, -12, 0), (ch(48, 84, 72, 80), 56, 0, 0), lo=47, hi=66)
    t.arp(ch(45, 104, 48, 60), [0, 4, 6, 8, 12, 14], lo=47, hi=62, dur=0.3, vel=84, order="up")
    t.bassline(ch(43, 116, 60, 40), [(0, "R", 7), (8, "R", 3), (12, "5", 2), (14, "A", 2)], lo=28, vel=108)
    t.drums(48, {KICK: "9.......7.......9.......7.....7.", 41: "9.......8..5....9.......8..5.6.7", 38: "........6......3........6.....45", 47: "....4.......4.......4.......4.6.", 49: "4..............................."})
    t.lead(ch(57, 96, 70, 80), ["F#3 2, B3 1, D4 1", "D4 1.5, B3 .5, G3 2", "E4 1.5, D4 .5, B3 1, G3 1", "A#3 2, C#4 1, F#3 1",
        "B3 1, D4 1, F#4 2", "G4 1.5, F#4 .5, D4 1, B3 1", "E4 1, G4 1, F#4 .5, E4 .5, B3 1", "C#4 2, A#3 1, F#3 1"], 86, 0.95, second=ch(58, 80, 54, 60))
    out.append(t)
    t = Track("ascent", 132, [("G", "add9"), ("D", ""), ("E", "m7"), ("C", "maj7")] * 2, {"pad": 1.0, "lead": 0.5, "perc": -2.0, "pulse": -1.0})
    t.pad((ch(48, 100, 58, 90), 66, 0, 0), (ch(49, 80, 74, 90), 54, 12, 2), lo=55, hi=76)
    t.arp(ch(46, 104, 40, 90), list(range(0, 16, 2)), octs=(0, 0, 0, 1), lo=62, hi=81, dur=0.45, vel=78)
    t.bassline(ch(43, 100, 64, 50), [(0, "R", 8), (8, "5", 6), (14, "O", 2)], lo=31, vel=86)
    t.drums(48, {41: "7.....4.5.......7.....4.5...4.5.", 47: "............3.4.............3.45", RIDE: "4...3...4...3...4...3...4...3...", 54: "..3...3...3...3...3...3...3...3."})
    t.lead(ch(60, 108, 68, 100), ["D5 3, B4 1", "A4 2, F#4 1, A4 1", "B4 1.5, D5 .5, G5 2", "E5 2, D5 1, C5 1",
        "D5 1, G5 1, B5 2", "A5 1.5, G5 .5, F#5 1, D5 1", "E5 1, G5 1, F#5 1, E5 1", "G5 2, E5 1, C5 1"], 84, 0.98)
    out.append(t)
    t = Track("undertow", 90, [("Bb", "maj7"), ("G", "m7"), ("Eb", "maj7"), ("F", "7")] * 2, {"bass": 1.5, "pulse": -1.0, "pad": -2.0, "perc": -1.0})
    t.pad((ch(89, 90, 56, 90, 40), 56, 0, 0), lo=53, hi=72)

    def skank(p):
        for b in range(4):
            r, q = t.chords[b]
            for st in (2, 6, 10, 14):
                for n in voicing(r, q, None, 58, 74, skip_root=False):
                    p.add(1, n, b * 4 + st * 0.25, 0.16, 74)
        p.channels[1] = ch(16, 92, 76, 40)
    t.arp(ch(12, 70, 42, 90), [3, 7, 11, 15], lo=65, hi=82, dur=0.4, vel=52, extra=skank)
    t.bassline(ch(35, 116, 64, 10), [[(0, "R", 4), (6, "5", 2), (8, "O", 3), (12, "5", 2), (14, "3", 2)], [(0, "R", 4), (4, "3", 2), (8, "5", 4), (14, "A", 2)], [(0, "R", 6), (8, "5", 2), (10, "O", 4), (14, "a", 2)], [(0, "R", 4), (6, "3", 2), (8, "5", 4), (12, "7", 4)]], lo=31, vel=96)
    t.drums(0, {KICK: "........8.......8.......8.....5.", RIM: "........7...............7..4....", 70: "4.344.344.344.344.344.344.344.34", 62: "...5..4....5..4....5..4....5.44.", 64: "......5.......5.......5.......5."})
    t.lead(ch(114, 104, 70, 90), ["D5 .5, F5 .5, A5 1, F5 .5, D5 1.5", "Bb4 .5, D5 .5, F5 1, D5 2", "G5 1, F5 .5, Eb5 .5, D5 1, Bb4 1", "C5 .5, Eb5 .5, F5 .5, A5 .5, G5 1, F5 1",
        "A5 1, Bb5 .5, A5 .5, F5 1, D5 1", "G5 .5, F5 .5, D5 1, Bb4 2", "Eb5 .5, G5 .5, Bb5 1, A5 .5, G5 .5, F5 1", "A4 .5, C5 .5, Eb5 1, D5 .5, C5 1.5"], 84, 0.9)
    out.append(t)
    return out


def render(path, sf2, bars, bar_samples, bpm):
    """the third pass of the phrase, exactly bars * bar_samples long (the way of compose.render_midi: events on 64-sample blocks, equal in every pass)"""
    want = bars * bar_samples
    C.LOOP_BLOCKS = int(round(want / C.BLOCK))
    C.PASS_SAMPLES = C.LOOP_BLOCKS * C.BLOCK
    C.N = want
    sec = want / SR
    return C.render_midi(path, sf2, bars * 4 * C.TPB, max(1, round(0.3 * sec)) / sec)      # the chorus makes whole turns in the phrase, or the seam would jump


def decode(path, rate):
    """the encoded file through the reference decoder (oggdec of vorbis-tools: ffmpeg trims the end of some files by a block), as a (2, n) array at 44.1 kHz"""
    raw = subprocess.run(["oggdec", "-Q", "-R", "-o", "-", path], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, "<i2").astype(np.float64) / 32768.0
    x = x.reshape(-1, 2).T if "_pad" in path else np.stack([x, x])
    return x if rate == SR else signal.resample(x, x.shape[1] * SR // rate, axis=1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--out", default=os.path.join(C.GODOT, "assets", "audio"))
    ap.add_argument("--soundfont", default=C.DEFAULT_SF2)
    ap.add_argument("--packer", default="")
    args = ap.parse_args()
    man = {"generator": "tools/music/compose_w148.py", "soundfont": "FluidR3_GM.sf2 (MIT)", "sample_rate": SR, "listened": False, "tracks": {}}
    mp = os.path.join(C.HERE, "manifest_w148.json")
    if args.only and os.path.exists(mp):
        man = json.load(open(mp))
    for t in build():
        if args.only and t.name not in args.only:
            continue
        arrs = {}
        for st in C.STEMS:
            humanize(t.parts[st], "%s_%s" % (t.name, st), 0.01, 4)
            path = os.path.join(C.HERE, "midi", "%s_%s.mid" % (t.name, st))
            C.write_midi(path, t.parts[st], t.bpm, BARS[st] * 4)
            x = render(path, args.soundfont, BARS[st], t.bar, t.bpm)
            if st != "pad":
                x = np.repeat(x.mean(axis=0, keepdims=True), 2, axis=0)
            arrs[st] = np.tile(x, (1, 8 // BARS[st]))                      # all to 8 bars for the mix
        n = 8 * t.bar
        # every stem to its own loudness first (LEVEL + the track's trim), so that no part is lost under the others; a short stem repeats, so it cannot carry a gain curve of 8 bars:
        # each gets a limiter on its own peaks and one static level, then the sum is checked
        arrs = {k: C.highpass(v) for k, v in arrs.items()}
        arrs = {k: v * 10 ** ((LEVEL[k] + t.trims.get(k, 0.0) - C.itu_lufs(np.tile(v, (1, 2)) / (np.max(np.abs(v)) + 1e-9)) - 20 * np.log10(np.max(np.abs(v)) + 1e-9)) / 20) for k, v in arrs.items()}
        scale, ceil = 1.0, -14.0
        for _ in range(30):
            lim = {}
            for k, v in arrs.items():
                m = v[:, :BARS[k] * t.bar] * scale
                lim[k] = np.tile(m * C.shared_gain(m, ceil + (3.0 if k == "perc" else 0.0))[None, :], (1, 8 // BARS[k]))
            tot = sum(lim.values())
            peak = 20 * np.log10(np.max(np.abs(tot)))
            err = C.TARGET_LUFS - C.itu_lufs(np.tile(tot, (1, 2)))
            if peak > -6.5:
                ceil -= 0.5
                continue
            if abs(err) < 0.1:
                break
            scale *= 10 ** (err / 20)
        rows = {}
        for st in C.STEMS:
            f = os.path.join(args.out, "mus_%s_%s.ogg" % (t.name, st))
            y = lim[st][:, :BARS[st] * t.bar]
            for q in (QUALITY[st], 1.0):                                  # the encoder does not know that the file loops: one step up until the seam is no steeper than the music
                C.SR = RATE[st]
                C.to_ogg(signal.resample(y, y.shape[1] * RATE[st] // SR, axis=1) if RATE[st] != SR else y, f, mono=(st != "pad"), quality=q)
                C.SR = SR
                if args.packer:
                    subprocess.run([args.packer, f], check=True, stdout=subprocess.DEVNULL)
                x = decode(f, RATE[st])
                x = x[:, :BARS[st] * t.bar]
                assert x.shape[1] == BARS[st] * t.bar, (f, x.shape[1], BARS[st] * t.bar)
                if C.seam_ratio(x) <= 1.0:
                    break
            rows[st] = dict(file=os.path.basename(f), bars=BARS[st], rate=RATE[st], samples=int(x.shape[1]) * RATE[st] // SR, lufs=round(C.itu_lufs(np.tile(x, (1, 4))), 2), peak_db=round(float(20 * np.log10(np.max(np.abs(x)) + 1e-9)), 2),
                            seam=round(C.seam_ratio(x), 3), bytes=os.path.getsize(f))
            lim[st] = np.tile(x, (1, 8 // BARS[st]))
        tot = sum(lim.values())
        man["tracks"][t.name] = dict(bpm=t.bpm, bars=8, bar_samples=t.bar, seconds=round(n / SR, 3), lufs=round(C.itu_lufs(np.tile(tot, (1, 2))), 2),
                                     peak_db=round(float(20 * np.log10(np.max(np.abs(tot)))), 2), bytes=sum(r["bytes"] for r in rows.values()), stems=rows)
        print(t.name, {k: man["tracks"][t.name][k] for k in ("bpm", "seconds", "lufs", "peak_db", "bytes")}, [(k, r["lufs"], r["bytes"]) for k, r in rows.items()], flush=True)
    with open(mp, "w") as f:
        json.dump(man, f, indent=1)
        f.write("\n")
    print("total bytes", sum(t["bytes"] for t in man["tracks"].values()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
