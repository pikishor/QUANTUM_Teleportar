# Wave 146 district ambience beds

`godot/assets/audio/amb_market.ogg`, `amb_foundry.ogg`, `amb_slums.ogg`, `amb_towers.ogg`.

- Source: none. Every sample is computed by `godot/tools/audio/make_w146.py` (numpy: filtered noise, sine partials, envelopes). No recording, no sample pack, no SoundFont and
  no third-party material is used.
- Author: the Quantum Teleportar project.
- Licence: CC0 1.0 Universal (see LICENSE.txt), the same as the other sounds the project synthesises itself.
- Rebuild: `python3 godot/tools/audio/make_w146.py` (needs numpy and ffmpeg; the output is deterministic up to the Vorbis encoder).

The score moods of wave 146 (AudioDirector.MOODS) add no file: they are arrangements of the existing explore track (composed by `godot/tools/music/compose.py`,
rendered with the FluidR3 GM SoundFont, MIT licence, see `art_sources/soundfont_fluidr3_gm/`).
