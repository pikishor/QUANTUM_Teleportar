# w149-speed: phone speed, budget, stability, store

Branch `w149-speed` from local main 7c939821 (the merged Wave 148 code). Nothing pushed.
The machine was shared with the integrator and two other builders through one lock, so every number here is from a busy machine; where a number is a time, the
process's own CPU time is given beside the wall time.

## 1. Slow-phone simulation: where the frame went
Method of the simulation (unchanged, `tools/w147_throttled_cpu.sh`): the x86 game headless on ONE core (taskset) with a cgroup CPU quota of 1/N. It is not a phone.
What it measures starts 80 frames after loading, with 12 enemies on LOW+.

Found with two probes, not guessed:
- `godot -d --profiling` on `tests/cpu_probe.gd` (the engine's script function profiler; it prints a frame a second). All script on the main thread: about 7 ms a frame.
  Beside it, in the same frames: **`TerrainMesher.build`, 18.5 ms of script a frame on worker threads** (the far ring of the land, about 100 tiles of 1 km, 122 000
  samples of the height function, built again at every start). On one core that worker is in the frame time; on a phone it holds two of the cores for the first
  half minute or more.
- `tests/dev_w149_cpu_knock.gd` (new): the same fight with one part of the game switched off at a time, main-thread CPU time per frame. The full frame is 9 to 10 ms
  of main thread on this machine once the far ring is built, 20 ms of all threads while it is being built. Biggest parts (noise about 1 ms): the world (ambient
  life about 2 ms), the HUD and touch layers about 2 ms, the enemies about 1.5 ms.

## Log
- Store trailer of real play with the game's own sound: `godot/tests/dev_w149_trailer.gd` + `godot/tools/release/trailer_w149.sh` written (Movie Maker records picture and mix in one run).
