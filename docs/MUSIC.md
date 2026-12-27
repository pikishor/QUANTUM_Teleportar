# Music (MIDI + SoundFont)

Credit and licence summary: docs/AUDIO_SOURCES.md and docs/THIRD_PARTY.md. Test: `godot/tests/test_music_midi.gd`; numeric gate: `godot/tools/audio/check_audio.py`.

The old synthesised music (numpy stems) is gone. `godot/tools/music/compose.py` composes the music in code (mido), writes one MIDI file per stem (`godot/tools/music/midi/`, 27 files, 208 KB) and renders them with FluidSynth and the **FluidR3 GM SoundFont (Frank Wen, MIT licence**, `art_sources/soundfont_fluidr3_gm/` keeps the licence and SOURCE.md; the 148 MB `.sf2` is not committed, it comes from the Ubuntu package `fluid-soundfont-gm`). The composition (chords, bass lines, drum patterns, melodies) is original; nothing is sampled from other music.

| Track (state) | BPM / bars / key | Stems (one MIDI file each) |
|---|---|---|
| explore (calm, alert, driving, stealth) `music_pad, _pulse, _bass, _perc, _lead` | 96 / 12 / D minor | warm pad + strings + celesta; electric-piano tresillo arpeggio with a soft kick / rim / shaker skeleton; finger bass; full groove kit with fills; flute melody |
| menu (title) `mus_menu_*` | 64 / 8 / D minor | slow strings, choir, warm pad; harp arpeggios and piano; contrabass; timpani, taiko, reverse-cymbal swells; horn melody |
| combat (heat 3+, boss) `mus_combat_*` | 144 / 18 / E minor | polysynth strings; double-tracked power-chord chugs; pumping synth bass; power-kit drums with fills; saw lead and brass stabs |
| chase `mus_chase_*` | 160 / 20 / A minor | tremolo strings; pizzicato 16th ostinato; 16th synth bass; electronic kit with tom runs; saw hook and brass stabs |
| layers `music_district_0..3`, `music_night` (explore grid), `music_boss` (combat grid), `music_chase` (chase grid) | same as their track | marimba / kalimba market, tubular-bell foundry with taiko, electric-piano swing slums, celesta glass towers, atmosphere + voice-oohs night, choir + low brass + timpani boss, orchestra hits chase |

Every file is the same sample-exact 30.000 s loop (1,323,000 samples at 44.1 kHz: BPM x bars x 4 / 60 = 30 s for all four tracks), so five stems and a layer can be stacked at any time. Each stem has three to four sections (A restrained, B fuller, C lift, turnaround or fill) so a 30 s loop does not repeat a bar-for-bar riff. Adaptive layering: `Sfx` picks the track from the music state (`Sfx.track_for_state`, a 0.9 s equal-power crossfade between two players) and the state's stem levels (`Sfx.MUSIC_STATES`) pick how many of the five stems play, the same intensity ladder as before (explore: pad, pulse, bass; alert: + perc; combat: all five).

Loops: the composer plays the MIDI three times through FluidSynth, one event per 64-sample block, with a pass stretched to an exact number of blocks (6 ppm), so every pass is identical and the third pass carries the tails of the second across the seam; the loop window starts 5.8 ms before the downbeat so no attack sits on the seam. Measured on the encoded OGG files: the jump across the seam is at most 0.5 x the steepest step inside the file. Mastering: 30 Hz high-pass (filtered as a loop), per-stem trims, the five stems summed to -22 `lufs_like` (the K-weighted measure of `tools/audio/audio_metrics.py`; combat and chase -23 so shots dominate by at least 6 LU; about -19 .. -15 LUFS integrated by ITU BS.1770 / ffmpeg `ebur128`), one shared look-ahead limiter (every stem gets the same gain curve) capping the five-stem sum at -8 dBFS, layers at -25. OGG Vorbis q1 (bass mono): 20 stems + 7 layers + the legacy `music_ambient.ogg` = 7.1 MB. `tools/music/manifest.json` records what was measured (loudness, peak, seam, bytes of every file); `tests/test_music_midi.gd` and `tools/audio/check_audio.py` check it.

Run: `pip install mido numpy scipy pyfluidsynth; apt-get install fluidsynth fluid-soundfont-gm ffmpeg; python3 godot/tools/music/compose.py` (about 75 s; `--only explore menu combat chase layers`, `--midi-only`, `--soundfont path.sf2`), then `godot/tools/import.sh`. `tools/build_assets.sh` runs it when the tools exist and otherwise keeps the committed files.

Not done / blocked: the stings (`sting_*`, death, win, boss, chapter) are still the old synthesised ones (short, kept). No CC0 SoundFont was needed: FluidR3 GM is MIT and was reachable through the package mirror; opengameart.org was not searched for a second SoundFont. Nobody has listened to this on a phone: the checks are numeric (tempo, key, loudness, seams) and a spectrogram of every track was inspected for structure.


## Wave 148: a track per district and per kind of ride (`godot/tools/music/compose_w148.py`)

**Nobody has listened to these tracks.** They were written as notes in code and checked with numbers only.

| Track | Plays | BPM / key | What it is | Loop | LUFS (ITU, 5 stems) | Peak dBFS | Size |
|---|---|---|---|---|---|---|---|
| spice `mus_spice_*` | district: NEON MARKET | 102 / D phrygian dominant | sitar over hand drums, reed organ, plucked bass | 18.9 s | -22.0 | -7.1 | 183 KB |
| forge `mus_forge_*` | district: FOUNDRY ROW | 84 / C minor | half-time stomp, anvil hits, synth brass, muted guitar | 22.9 s | -22.0 | -6.5 | 217 KB |
| rain `mus_rain_*` | district: RAIN SLUMS | 74 / E dorian | brushes, electric piano, upright bass, saxophone | 25.9 s | -22.0 | -7.2 | 207 KB |
| glass `mus_glass_*` | district: GLASS TOWERS | 118 / A lydian | crystal and marimba patterns, choir pad | 16.3 s | -22.0 | -8.3 | 142 KB |
| drive `mus_drive_*` | ride: car | 110 / F# minor | gated drums, octave bass, saw arpeggio, square lead | 17.4 s | -21.9 | -8.9 | 162 KB |
| redline `mus_redline_*` | ride: bike, hover craft | 170 / C# minor | broken beat, sliding bass, stabs | 11.4 s | -21.9 | -6.4 | 116 KB |
| iron `mus_iron_*` | ride: truck, bus, tank | 68 / B minor | contrabass, slow drums, church organ, trombone | 28.2 s | -22.0 | -8.9 | 248 KB |
| ascent `mus_ascent_*` | ride: helicopter, plane | 132 / G major | strings, harp, horn, rolling timpani | 14.6 s | -22.0 | -10.8 | 138 KB |
| undertow `mus_undertow_*` | ride: boat | 90 / Bb major | offbeat organ, fretless bass, steel drums | 21.3 s | -22.0 | -7.2 | 173 KB |

Our own compositions (no sample, no quoted melody), kept as 45 MIDI files, rendered with FluidSynth and the same MIT SoundFont. A stem is as long as its phrase (perc 2 bars, pad, pulse and bass 4, lead 8)
and loops by itself inside the synchronized stream; every length is a whole number of bars and samples. Encoded at 24 kHz (perc 32, bass 12) to fit the unchanged 27 MiB audio budget. The room came from
`optivorbis` run over the 570 older OGG files: 1.6 MB smaller, and Godot's own decoder gives the same samples for all 570 (compared one by one).

When: on foot every 150 s block opens with 40 s of the main theme (its moods and district colours as before), then the district's track plays; out of the city the theme stays; a vehicle has its track at once.
The arrangement turns every 28 s. Alert, stealth, fight, chase, boss and menu are unchanged. In a vehicle the score is heard with the radio off (or in a fight), as before.
`AudioDirector.calm_track`, `Sfx.track_wanted`; numbers in `godot/tools/music/manifest_w148.json`; test `godot/tests/test_w148_music.gd`; `W148A_OLD=1` is the old score.
