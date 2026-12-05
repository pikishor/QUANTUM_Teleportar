# Audit w137: QUANTUM SNAKES (what exists, what is broken) and the wave 138 design

Owner round 9 item 8: "Snakes (the snake gate and its powers) are neither fully working nor nicely designed. This is our own idea, so make it the best of the game."
Scope: every snake thing in the game: models and shader, animation, the free-snake AI, the hero's powers (traversal, verbs, bombs, species blasts), where snakes appear, how the player meets, fights and uses them, sounds, perf, tests.
Method: code read on the wave 136 tree (read only; wave 136 was editing game code during this audit), review frames in `docs/shots/round6/snake_*.jpg` and `docs/shots/round7/w119_snake_*.jpg`, HANDOFF / ARCHITECTURE sections of waves 115, 117, 119, 128, 131. No test was run (the machine is shared); every finding below cites the lines it was read from.

Note on "the snake gate": nothing in the code is called a snake gate. Two readings fit, and this spec covers both: (a) the whole QUANTUM SNAKE kit (the rope, the powers); (b) the SNAKE COURSE gates on the TEST GROUNDS island (`test_area_data.gd:230-240`, `test_area.gd:806-820`), which the wave 131 reviewer already found "hard to find". Ask the owner which one he meant in the wave 138 kickoff; the design below fixes both.

---

## 1. What exists (inventory)

| Part | Files | What it does now |
|---|---|---|
| Rope / tendril renderer | `scripts/quantum/snake_tendril.gd`, `snake_tendril_pool.gd`, `assets/shaders/snake_tendril.gdshader` | ONE MultiMesh draw for the hero's ropes. Tube placed on a Catmull-Rom spline from a 32 x 8 RGBA32F data texture. Caps LOW 4 / MED 6 / HIGH 8 ropes, plus 6 braid instances (the w117 rope of 3 plaited snakes: cyan, green, violet). Unshaded, glow-only skin, a swollen "viper head" with two dot eyes. |
| Free-snake renderer and sim | `snake_swarm.gd` (541 lines) | ONE MultiMesh draw for every free snake (bombs, shield, guards, net, trap, swarm, cobra, python, species). Same shader. Caps LOW 16 x 14 pts, MED 28 x 20, HIGH 44 x 26 (216 / 480 / 672 tris a body). Shapes crawl, coil, orbit, ball, ring, rise, free. Modes hunt / idle. w128 added a rear-and-strike to `crawl`. |
| Traversal | `snake_traversal.gd` (1052), `snake_swing.gd`, `swing_motion.gd`, `snake_zip.gd`, `snake_climb.gd`, `snake_flight.gd`, `snake_anchor.gd`, `snake_power.gd`, `snake_pose.gd`, `snake_camera.gd`, `snake_fx.gd`, `flight_view.gd` | SWING (pendulum, auto chain), ZIP (haul over the roof edge or a clean drop), CLIMB, FLIGHT (wing snakes), double / super jump, landing roll. Mature: three critic passes (w115, w116, w117). |
| Combat controller | `snake_war.gd`, `snake_rows.gd`, `snake_verbs.gd` (1219), `snake_bombs.gd` (724), `snake_holds.gd`, `snake_aim.gd`, `snake_react.gd`, `snake_ui.gd`, `snake_icons.gd`, `snake_warm.gd` | 10 VERBS (pull, grab, disarm, yank, net, lash, shield, decoy, trap, guard) and 12 BOMBS on two weapon-wheel wedges; 4 quick casts on the ABILITY wheel. Arming a power holsters the gun. |
| Species blasts | `snake_blasts.gd` (453) | 6 SPECIES (BLAZE, FROST, SHOCK, ACID, SWARM, GRAVITY), BlastTable `sp_*`, one context button BLAST (hold = aim ring, 3 charges, 5 s recharge), species picked on the ABILITY wheel SNAKE TYPE disc. |
| Missions | `snake_missions.gd`, `snake_mission_director.gd`, `snake_war_missions.gd` | SWING ACROSS THE CITY (tutorial), ROOFTOP CHASE, SNAKE ARENA, ROOFTOP SNAKE HUNT; one-line hints saved in `user://snake_traversal.cfg` and `user://snake_war.cfg`. |
| Snake course | `testarea/test_area_data.gd:230-240`, `test_area.gd:708,766,806-820,1352`, `test_area_art.gd:598-610` | 7 lattice pylons, 6 gates (midpoint of two pylons, half the lower pylon's height, radius 6 m, counted at 12 m), a clock and a best time. |
| Enemy side | `enemies/enemy_types.gd:105` (SNAKE HUNTER), `specialist.gd` (sniper lead, warden jam), `enemy_manager.gd:273-278` (decoy) | Only the sniper, the warden and the hunter react to snakes. |
| Hero animation | `snake_pose.gd` (traversal poses), `characters/hero_cast.gd` (w128 cast gestures for QUANTUM verbs only) | Traversal poses exist. |
| Sound | `tools/audio/make_snake.py` (12 `snk_*`), `make_snake_war.py` (24 `snw_*`) | Mechanical sounds (attach, zip, burst, coil). |
| Tests | `test_snake_traversal`, `test_snake_swing_run`, `test_snake_combat`, `test_play_critic_w115`, `test_critic_look_w115`, `test_rope_w117`, `test_swing_w117`, `test_snake_blasts_w119`, `test_w119_critic`, `test_anim_w128`, `test_flight_view_w116`, `test_flight_cost_w116`, `test_testarea_w131`; bots `bot_snake*`, `bot_critic_snake`, `bot_w117_*` | Wide functional coverage of traversal and casts. No test of the free-snake LOOK on MED / HIGH, of the slither, of a cast animation for snake powers, of the reset of snake flags, or of the snake course's readability. |

Counts: 28 snake powers (10 + 12 + 6) through 4 entry points, about 10 100 lines of snake code, 36 snake OGG files, 3 snake shaders.

---

## 2. What is broken or poor (verified by reading)

| # | Severity | Title | Where | Evidence | Fix (wave 138) | Test that fails on the current code |
|---|---|---|---|---|---|---|
| 1 | broken | On MED and HIGH, free snakes 17 and up are drawn as plaited rope strands on ANOTHER snake's path | `snake_swarm.gd:521`; `snake_tendril.gdshader:58-61, 90-115` | The swarm writes `INSTANCE_CUSTOM.x = float(r)` with r up to 27 (MED) / 43 (HIGH). The shared shader decodes `strand = rowx / 16`, `row = rowx - strand * 16`. So body 17 is read as strand 1 of row 1. It is drawn along body 1's spline, plaited 1 m off its axis (the swarm writes alpha 1.0 into texel 0, which the shader reads as the plait radius `b_r`), and recoloured green (strand 2) or violet (strand 3). Every crowded scene shows it: SWARM bomb, MEGA PYTHON, shield + guards + net. Listed open since wave 119 ("swarm rows 16+ drawn as rope strands"), never fixed. LOW (cap 16) is the only tier that is right. | Give the strand its own field. Use `x = row + 64 * strand`, with data textures 64 rows high. Better: the merged renderer of section 3.7, with an explicit `strand` in `INSTANCE_CUSTOM`. | `test_snakes_w138` "rows": spawn 28 bodies at MED and 44 at HIGH. Run the shader's decode as a GDScript mirror (`SnakeDraw.decode(custom)`) on every instance. Assert row == own index and strand == 0. The old code gives row 1, strand 1 for body 17. |
| 2 | broken | NEW GAME / RESET PROGRESS never resets the snake hints and flags; DEMO writes them into the real profile | `snake_missions.gd:27,52`; `snake_war_missions.gd:21,51`; `progress/progress.gd:786-798` | `reset_flags()` exists in both files and has no caller. After a reset, the first-use hints (HOLD SNAKE TO SWING, PICK THE SNAKE WEDGE, TRY THE BOMBS) never show again. Same root as `missions.md` rows 14-15 and `stability.md` row 3. | Call both from `Progress.reset_progress` and route both SAVE paths through `DemoMode.FILES`. | RESET PROGRESS by finger, then assert both cfg files are gone and the first hint shows on the next SNAKE press. Old: no hint. |
| 3 | poor | The free snake slides like a stick: no follow-the-leader body, no ground contact, a hop | `snake_swarm.gd:422-441, 388-392` | `crawl` puts every point at `pos - heading * s` plus a sine sideways. On a turn the whole body swings rigidly round the head, and it never follows the head's track. Only the head is ground-snapped (one ray every 0.1 s). The body copies the head's y, so it floats off kerbs and steps and cuts into slopes. `abs(sin(...)) * thick * 0.6` makes the body hop, which no snake does. | Spine IK (section 3.3). | `test_snakes_w138` "slither": crawl a body along an L path with a 0.15 m kerb step. Assert every point stays within 0.25 m of the head's recorded track (old: over 1 m at the turn). Assert point y is within 0.10 m of the ground ray (old: 0.15 m off at the kerb). Assert the vertical bob is under 0.02 m on flat ground (old: about 0.05 m). |
| 4 | poor | The snake LOOK: a bloated tube with dot eyes, no mouth, no form under light | `snake_tendril.gdshader:131-143` (head swell 2.1-2.5x, ±12 % muscle bulge), `:184-197` (head, eyes); frames `docs/shots/round7/w119_snake_species_lineup.jpg`, `docs/shots/round6/snake_combat_verbs_a_med.jpg` | In the lineup the species read as tadpoles, socks and spoons. The pattern is a flat texture on a sausage, and the head is a ball with two lit points. There is no jaw, fang, tongue or crest, and nothing opens when it strikes. The shader is `unshaded`, so the body has no shape in the city light; at combat distance (8-20 m) the snakes are coloured smears (verbs sheet: PULL, NET and GRAB read as pink and green blobs). | New anatomy and skin (section 3.1). | Look test by frames (`bot_snakes_w138`, sheet before / after) plus a render-free profile check: the CPU mirror of the head profile has a jaw gap over 0 while `strike > 0.5` (old: no parameter). |
| 5 | poor | No cast animation for any snake power: empty hands keep the rifle hold | `characters/hero_cast.gd:17` (`KINDS` has quantum verbs only); ARCHITECTURE "Gaps" of wave 115 | `SnakeWar.cast` and `SnakeBlasts` throw from a body that does not move. Nothing on the hero says "he threw a snake". | Snake gestures in HeroCast (section 3.5). | Arm `sv_pull`, then tap FIRE by finger. Assert `HeroCast.active` and a left `hand_w` over 0.5 within 0.2 s. Old: 0. Same check for a BLAST throw. |
| 6 | poor | 28 powers through 4 doors; duplicates; picking a species takes 3 taps | `snake_rows.gd`, `snake_blasts.gd:15-40`, `touch_controls.gd:50,127,882`; HANDOFF wave 119 open list | VERBS wedge (10), BOMBS wedge (12), BLAST button (6 species) and ABILITY quick casts (4) plus the SNAKE TYPE disc. These pairs do the same job: `sb_freeze` / `sp_frost`, `sb_swarm` / `sp_swarm`, `sb_gravity` / `sp_gravity`, `sb_chain` / `sp_shock`. A species pick is ABILITY, SNAKE TYPE, then a disc. An armed verb holsters the gun until WEAPON is tapped. On a phone the player cannot hold this in his head, so most powers are never found. | One snake kit of 3 thumbs (section 3.4). | Finger test: change the species with ONE gesture on the BLAST button. Old: 3 taps. Arm a verb, then FIRE the gun on the next tap of the gun wheel. |
| 7 | poor | The snake course gate is hard to find, and the course has no goal | `test_area.gd:806-820`, `test_area_data.gd:233-240`; HANDOFF lines 1794, 1810, 1821 | The next-gate marker sits high behind the pylon's top plates; the w131 bot read GATES 0 / 6 on the grass. Gates are counted, with no par time, medal or ghost. A gate is a plain ring, with nothing of a snake in it. | SNAKE GATES (section 3.6). | `test_snakes_w138` "gate": at the course start, the next gate is inside the frame or an edge arrow points to it. A par and medal are shown at DONE. Old: no arrow, no par. |
| 8 | poor | Snakes make machine sounds, not creature sounds | `assets/audio/snk_*`, `snw_*` (36 files); `snake_blasts.gd:35-40` (`snw_burst`, `shield_up` reused) | No hiss, scale rasp, strike snap or species voice. The FROST species plays the shield sound. | Snake voice set (section 3.8). | Throw each species and read the Sfx log. Assert each species plays its own `sn_<species>_*` and every spawn plays a hiss. Old: shared ids. |
| 9 | poor | Snakes have no place in the world: the player only meets his own | `enemy_types.gd:105`, `snake_react.gd` | No wild quantum snakes, no nests, no enemy that uses snakes, and no reason to go anywhere for them. Snake powers unlock by level only. | QUANTUM RIFTS and the snake hunter squad (section 3.6). | Finger test: walk into a rift, fight its snakes, seal it, and the species unlocks. Old: no rift. |
| 10 | polish | Wave 119 leftovers still open | HANDOFF line 1565 | White quads about 7 m up after a FROST burst on LOW; `test_snake_blasts_w119` flaky under load (FROST ring and SWARM button timing). | Find the FROST quad (likely a `BlastFx` bubble or dome with no depth fade on LOW). Make the test wait on counters, not frames. | Existing test, 3 runs in parallel, must stay green. |
| 11 | polish | Swing chains still die in open downtown | ARCHITECTURE wave 115 notes; HANDOFF 1410 | About 45 % of random downtown routes end the chain within 400 m, and about 45 % of boards have no roof anchor near the first roof. | Anchor fallback: the rope bites an AnchorWorld pylon or lamp mast, or a hovering "quantum knot" anchor the hero throws (costs energy). It never ends on the street. | `test_snake_swing_run` with random routes: at least 85 % reach 400 m. Old: about 55 %. |
| 12 | note | Neighbouring w137 rows that touch snakes | `combat.md` 3b and 17, `controls.md` 7, `world.md` 9 | RELOAD is hidden in snake flight; AIM is hold-only; the fall-through guard does not cover the snake tick. | These belong to wave 137; wave 138 must not regress them. | (theirs) |

Perf headroom today (HANDOFF line 1958, last gate): LOW death 113 of 115, MED death 146 of 150 and total triangles 282 121, OVER the 280 000 limit; HIGH death 169 of 170. **The snake rework must pay for itself: no extra draw call at death, and fewer MED triangles than today.**

---

## 3. Wave 138 design

### 3.1 The creature: an original QUANTUM SNAKE ("weaver")
These snakes come from the hero's suit. They are not animals, and they look like nothing from another game.
- **Body:** dark, obsidian-like glass. Each scale is a hexagonal plate with a thin lit edge, and the light runs along the spine as one ribbon (the "quantum line"), not on every seam. This gives far less noise than today's all-over seam glow. A soft underside band in the species' second colour shows the belly when it rears.
- **Lighting:** a cheap two-tone lambert from the sun direction, sent as a uniform, plus the current rim. This replaces pure `unshaded`, so the body has a top and a bottom in the city. The cost is a few ALU, no extra pass and no shadow.
- **Profile:** a real taper. The neck is narrow (0.7x body), the head is a flat wedge (1.6x wide, 0.7x high, never round), and the tail thins to a point that frays into 4-6 light motes (done in the vertex shader on the last rings; no particles). The ±12 % muscle bulge goes; the only motion is lateral, from the spine.
- **Head:** two light fins on the crown, swept back. They are original and read at 20 m as a "V" in the species colour. One vertical slit of light per eye. A JAW: the head rings below the mid-line part by `mouth` (0..1, driven by strike and hiss), so the mouth opens; two short fang spikes are vertices pulled down on the upper ring. A forked tongue flicks every 1-3 s at idle: the last 2 rings collapse to a thin forked strip while `tongue` is above 0.
- **Spawn and death:** a snake does not pop in. It is drawn out of a small hex portal (on the hand, or on the ground for a summon) over 0.25 s; at death it unthreads into motes from tail to head over 0.3 s. Both are done with the `fade_k` value that already exists.
- **Rope (braid):** the same skin, so the three plaited snakes are clearly the same creature as the free ones. Keep w117's plait, but give each strand the fins and jaw, because the bite is the most-seen moment of the swing.

### 3.2 Species and variants (one list, replaces the 12 bombs and 6 species)
| Species | Colours | Pattern | Silhouette | Gait | Role |
|---|---|---|---|---|---|
| WEAVER (hero base) | cyan / white | spine ribbon only | medium, fins | serpentine | rope, pull, grab, shield |
| BLAZE | orange / yellow belly | hot bands, embers at the tail | thick, short | fast serpentine | burst and burning ground |
| FROST | pale blue / white | diamond plates, frosted fins | long, thin | slow glide | freeze field, ice vipers |
| SHOCK | yellow / blue spark line | zig-zag | thin, wide head | SIDEWINDING (unique gait) | stun, chain lightning |
| ACID | toxic green / black blotches | spots, drips | squat | concertina | armour and vehicle eater |
| SWARM | violet / yellow stripes | two stripes | tiny (0.6 m), many | fast serpentine | splits into biters |
| GRAVITY | deep magenta / white spiral | spiral | huge python (3-4 m) | rectilinear (straight, slow) | pull well, collapse |

Each species has 3 FORMS, so variety comes from forms, not from more lists:
- **THROW** (tap BLAST): the burst, as now.
- **SUMMON** (hold BLAST past the aim, about 0.8 s): 1-3 snakes crawl out of a ground portal and hunt for 8 s. This takes the role of today's SWARM, SEEKER, BURROWER and COIL bombs.
- **TRAP** (BLAST while crouched): a coiled mine. This replaces CONSTRICTOR MINE and TRAP.

The MEGA PYTHON stays the ultimate (ULT) of the GRAVITY species. The surviving extras of the old bomb list (cluster, flare, storm cobra) become skill-tree upgrades of a species (for example BLAZE II: cluster), not separate wheel items.

### 3.3 Slither: spine IK
- **Track:** each free body keeps a ring buffer of its head's path, one sample per 0.05 m (64 samples, `PackedVector3Array`, no allocation per tick). Body point i sits at arc length `i * len / (n-1)` behind the head ON THAT TRACK (follow-the-leader). Turns are now carried down the body as an S.
- **Undulation in the track frame:** lateral offset `A(u) * sin(k*s - w*t)`. The amplitude envelope is 0 at the head, peaks at 60 % and tapers at the tail; `w` is tied to ground speed (no slither while it stands still, slow sway at idle). Per gait: serpentine as above; sidewinding (the body moves at 60-70 degrees to the heading, with segments lifted on alternate phases); concertina (bunch and stretch, for ACID and on walls); rectilinear (no lateral wave, a slow peristaltic radius ripple, for GRAVITY).
- **Ground contact:** 3 rays per body every 0.1 s (head, middle, tail, staggered across bodies so at most 1/3 of bodies cast per tick), linear in between. Every point is put at `ground + radius`. On a step over 0.3 m the body drapes (the point follows the edge) instead of floating.
- **IK pass (two FABRIK iterations)** for the moments the track does not describe: strike (head target ahead and up), wrap round an enemy (target points on a helix round the target's capsule), climb a wall, and the rope's last 2.6 m to the anchor. Constraints: segment length kept, minimum bend radius of 2x body radius. The head target is fed by behaviour (3.4).
- **Strike:** keep w128's rear-and-lunge. Add `mouth` 0 → 1 → 0 over 0.25 s and a 2-frame stretch of the neck.
- **CPU budget:** at most 0.25 ms per physics tick for a full MED pool (20 bodies) on the test machine. Measure it as SNAKECPU, as the swing run test does.

### 3.4 Behaviour (free snakes) and the player's capabilities
**Free-snake state machine** (`SnakeBrain`, data in `snake_rows`): EMERGE → SEEK (steer round props: 2 whisker rays every 0.2 s) → STRIKE (in reach) → WRAP or BITE (the hold rules of SnakeHolds stay) → GUARD / ORBIT (around the hero, never between the camera and the hero: keep NEAR_FROM / NEAR_TO) → RETURN → UNTHREAD. Idle snakes on the hero (shield, guards) flick their tongues, look at the nearest enemy and hiss when one aims.

**Player capabilities on touch: 3 thumbs, no wheel needed for the core**
1. **SWING / ZIP / FLY**: unchanged buttons. Plus row 11's anchor fallback: a held SWING with nothing to bite throws a "quantum knot" anchor 25 m ahead and above (cost 15 energy), so the chain never ends on the street.
2. **BLAST** (context slot): tap = THROW, hold = aim ring then SUMMON, crouched = TRAP. **Species change in ONE gesture:** swipe the button up or down. The new species name and icon pop above the thumb, and the arc ring takes its colour. A long press without moving still aims. The SNAKE TYPE disc stays on the ABILITY wheel for players who look there.
3. **HAND** (a new edge chip, replaces the 4 quick casts): ONE context verb chosen by what the crosshair is on, with the word on the chip: enemy in reach → PULL (hold = GRAB, release = THROW); enemy with a gun out → DISARM; car or prop → YANK; enemy group → NET; nothing, under fire → SHIELD. It casts WITHOUT holstering the gun. This removes the "gun gone" class of bugs for good.
- The SNAKE wedge on the weapon wheel stays for explicit choices (LASH, DECOY, GUARD, TRAP), with 6 discs, not 10. The BOMBS wedge goes: its contents are species forms now.
- **Energy:** one bar, as now. Species charges stay separate from energy (3 charges, 5 s), so ropes are never starved by fighting.

### 3.5 Combat feel
- **Cast gestures** in HeroCast: `snake_throw` (overarm sling from the hip, the snake leaves the right hand), `snake_hand` (left palm out, the snake runs down the forearm), `snake_summon` (palm down, then up), `snake_grab` (left hand closes and draws back to the hip, the existing `pull`). The rifle stays in the right hand, as w128 does.
- **Hit reads:** each bite sends a white flash and a short hitstop (40 ms) for the hero's own hits; the enemy staggers toward the snake. Wrapped enemies show the coils tightening (WRAP from 3.3), not a static helix.
- **Enemy answers:** the SNAKE HUNTER becomes a 3-unit squad (net launcher, a "cutter" with a blade that cuts a rope: SWING drops, with a 2 s jam, and a jammer drone). It comes after a run of powers, as now, and also at every rift (3.6). Troopers shoot snakes on the shield (each shot costs the pool), which makes the shield readable.
- **Numbers:** unchanged where the w137 combat audit did not ask otherwise. Species damage is checked against the energy weapons, so a species throw sits between a frag and a rocket.

### 3.6 Where the player meets snakes: QUANTUM RIFTS and SNAKE GATES
- **QUANTUM RIFTS** (new, 6 on the map, one per species: downtown roof, harbour, forest, mountain pass, the alien site, the test grounds). Each is a hex portal on the ground, ringed by its species' wild snakes, which hunt the hero. Seal it (destroy 3 nodes while the snakes defend) to UNLOCK that species for good (HERO MODE: all open). Map and minimap icon. This gives snakes a place in the world and a progression the player can see; the level unlock stays only as a fallback.
- **SNAKE GATES** (the owner's word): every gate of the SNAKE COURSE, and the rings of the snake missions, become a coiled quantum snake biting its own tail, lit in the course colour. It rotates slowly, and the head turns to face the hero as he nears. The NEXT gate opens its jaw and glows; passed gates close and dim. Readability: an edge arrow chip on the HUD when the next gate is off-screen, the minimap pin, and the marker moved to the gate's centre (not above the pylon plates). Goal: par time, BRONZE / SILVER / GOLD, best time and a ghost trail (the head track of the best run, drawn with the existing speed-line or marker shader). The course is re-set out at 3 heights so it needs SWING, ZIP and FLY.
- **Missions:** SNAKE ARENA and ROOFTOP SNAKE HUNT stay. Add SEAL THE RIFT (board mission per rift) and a SNAKE GATE RUN in the city (6 snake gates over real roofs, built from the tutorial's roof finder).

### 3.7 Rendering, LODs and perf budget
Limits: LOW death 115, MED death 150, HIGH death 170; MED total triangles 280 000 (now 282 121, over).
- **ONE renderer for all snakes** (`SnakeDraw`): the rope pool and the swarm are merged into ONE MultiMesh, one material and one 32 x 64 RGBA32F texture. INSTANCE_CUSTOM is x = row, y = radius, z = tension + 2 * pattern, w = length, and the strand is moved into COLOR.a's integer part (or a second texel column), so row and strand can never collide again (fixes row 1). Today ropes plus free snakes cost 2 draws; after, 1. Idle: 0 draws (hidden), as now.
- **Mesh per tier** (body rings + head rings, sides):

| Tier | Mesh | Tris / body | Free cap | Rope instances | Worst snake tris | Today |
|---|---|---|---|---|---|---|
| LOW | 10 + 6 rings x 5 sides | 160 | 12 | 3 + 3 braid (96 x 5) | about 4.8k | about 5.7k |
| MED | 14 + 8 x 6 | 264 | 20 | 4 + 3 braid (112 x 6) | about 9.3k | about 13.4k + 4.6k |
| HIGH | 18 + 10 x 8 | 448 | 32 | 6 + 3 braid (144 x 8) | about 21k | about 29.6k + 8.3k |

  The head gets its own dense rings (the jaw needs them); the body gets fewer, and the spine IK makes up for it with a smoother curve.
- **Distance LOD inside the one draw:** bodies farther than 30 m (LOW 20 m) collapse their side vertices in the vertex shader into a 2-sided ribbon facing the camera. The triangle count is the same, but the pixel and vertex shading cost is close to nothing. Bodies beyond 70 m are not written (`visible_instance_count` counts only the near ones; sorting by distance once per 0.2 s). SUMMON swarms above the cap merge visually: the farthest bodies are retired first, never the hero's shield.
- **Gates and rifts:** each gate snake is a body in the same MultiMesh (no new draw). The rift portal is one quad shared by the rift's 3 nodes (one MultiMesh, built near the rift only, within 150 m). With the hero in the gate course or at a rift: at most +1 draw over today. In the perf death scenario: +0.
- **Budget checks:** at MED, snakes plus gates may add at most 10k triangles (the merge must also bring MED total back under 280k with today's roster). Draws: idle +0, fighting +1 (merged snakes) +1 (aim ring only while BLAST is held). Memory: +64 KB of data texture, +300 KB of audio.

### 3.8 Sound (original, generated by `tools/audio/make_snake_voice.py`)
- **Creature voice set** (`sn_*`, about 22 files, about 300 KB OGG): hiss (band-passed noise 4-9 kHz with a breath envelope, 3 variants), strike snap (a short click plus a whoosh), scale rasp (granular dry noise, looped under a moving body, volume from speed), tongue flick (tiny tick), unthread (glassy shimmer down), portal open (low swell plus sparkle).
- **Per species:** BLAZE crackle hiss; FROST crystal chime hiss; SHOCK rattle-buzz (a rattle rhythm made of electric ticks); ACID wet sizzle; SWARM high many-voice chitter; GRAVITY sub growl. Each has throw / burst / summon variants.
- **Mix:** at most 4 snake voices at once (the existing Sfx family cap), the rasp loop on the nearest moving body only, and ducking under gunfire. The rope bite keeps `snk_attach`, layered with a soft hiss.
- All sounds are made by our own script; no samples from any game.

### 3.9 Tests for wave 138 (each must FAIL on the old code; `W138_OLD=1` switches every part back)
Each test runs in the real main scene at 1200x540 with real fingers (`tests/w116_fingers.gd`). Each checks counters, not frames, and finishes in under 120 s alone.

| Test | Checks | Why it fails on old code |
|---|---|---|
| `test_snakes_w138_rows` | Spawn the full cap at MED and HIGH. The GDScript mirror of the decode gives row == own index and strand == 0 for every body, and ropes decode their strand correctly. One MultiMeshInstance3D holds both ropes and free snakes. | Body 17 decodes as row 1, strand 1; two draws. |
| `test_snakes_w138_slither` | L-path crawl over a 0.15 m kerb: points within 0.25 m of the head track, ground error under 0.10 m, flat bob under 0.02 m. SHOCK moves sideways (the angle between heading and body axis is over 45 degrees). The strike opens the mouth (mirror profile jaw gap over 0). | Stick body, floating y, hop, no gait, no jaw. |
| `test_snakes_w138_controls` | One swipe on BLAST changes the species. HAND casts PULL on an enemy WITHOUT holstering (the gun fires on the next FIRE tap; ammo drops). Crouch plus BLAST lays a TRAP. Hold past the aim SUMMONs. | 3 taps; the gun is holstered; no forms. |
| `test_snakes_w138_cast` | HeroCast is active with left `hand_w` over 0.5 within 0.2 s for HAND, THROW and SUMMON. | No snake gesture. |
| `test_snakes_w138_world` | A rift is on the map. A finger walk-in spawns its wild snakes; destroying 3 nodes seals it and unlocks the species (a save round-trip). RESET PROGRESS clears the rifts and both snake cfg files, and the first hint shows again. | No rift; flags survive a reset. |
| `test_snakes_w138_gate` | Snake course: the next gate is on screen or the edge arrow shows. The gate counts at the ring. DONE shows par and medal. The next gate's jaw is open (body param) and passed gates are dimmed. | No arrow, par, medal or jaw. |
| `test_snakes_w138_sound` | Each species' throw, summon and burst plays its own `sn_<species>_*`. A spawn plays a hiss. At most 4 snake voices at once under a SWARM summon. | Shared `snw_burst` and `shield_up`; no hiss. |
| `test_snakes_w138_budget` (render-free) | Mesh triangles x cap per tier are within the table of 3.7. Idle snake draws are 0 (hidden). With ropes and free snakes live there is 1 snake MultiMeshInstance. SNAKECPU is at most 0.25 ms per tick with the full MED pool. | 2 instances; MED 13.4k + 4.6k triangles. |
| `test_snake_swing_run` (extended) | Random downtown routes: at least 85 % reach 400 m. | About 55 %. |
| Kept green | `test_snake_traversal`, `test_snake_combat` (moved for the merged list: the bomb ids map to species forms), `test_rope_w117`, `test_swing_w117`, `test_snake_blasts_w119`, `test_w119_critic`, `test_anim_w128`, `test_flight_view_w116`, `test_testarea_w131`, `test_controls_w118`, `test_touch_audit`, `test_blast_arsenal`. | |

Look loop: `bot_snakes_w138` (species lineup at 3, 10 and 25 m on LOW and MED; strike, wrap, summon, rope bite, gate course, rift). Before and after sheets go in `docs/sprint/review_w138/`, and a critic agent looks at them before the merge. Perf gate once at the end (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`): no limit raised, and MED triangles must end under 280 000.

### 3.10 Suggested agent split for wave 138
1. **w138-draw** (Opus): the merged `SnakeDraw`, the row and strand fix, the new skin and head shader, the LOD, and the budget test. Goes first, because every other part draws through it.
2. **w138-spine** (Opus): the track, the gaits, ground contact, FABRIK, strike and jaw; `SnakeBrain` behaviours; the slither test.
3. **w138-kit** (Fable): the BLAST swipe, the species forms (THROW / SUMMON / TRAP), the HAND chip, the shorter SNAKE wedge, the HeroCast gestures; the controls and cast tests.
4. **w138-world** (Fable): rifts, snake gates, the course re-layout, par and medals, the city gate run, the reset and DEMO fix; the world and gate tests.
5. **w138-sound** (Fable): `make_snake_voice.py` and the Sfx family; the sound test.
6. **w138-critic** (Opus): independent play by fingers on LOW and MED, frames and the perf gate.
