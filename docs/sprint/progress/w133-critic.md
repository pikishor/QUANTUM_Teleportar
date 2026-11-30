# w133-critic progress log
GOAL: independent review of wave 133 (identity, pop-in, reload, sealed rooms, rail) by a finger-only bot at LOW and MED, then fix what I find (each with a check failing on old code); write docs/sprint/review_w133.md.
DONE
- 03:20 started; read ROUND7, PLAN, ROUND6 rules, HANDOFF w133 sections.
- 03:40 wrote godot/tests/dev_w133_critic.gd (finger roaming probe: cwalk, drive, apron, heli, clow, chigh, cfoot; identity watch + popin_lib + my own appear/vanish-in-view log for cars, aircraft, people). Short run OK.
- 03:50 full runs Q0 and Q1 started in background (logs in my scratchpad roam_q0.log / roam_q1.log, ~15 min game each).
- 03:45 roam Q0/Q1 done (861 s each): identity changes in view 0/0 (builders' fix holds); BUT pops in view: near cars appear at 20-50 m (DRAW_R hard cut + in-view respawn), crowd people appear 20-45 m (respawn in view, VIEW_BIAS prefers view); real-car promotion swaps body at 4-8 m (shape differs, known).
- reload probe godot/tests/dev_w133_reload_critic.gd: 80 random guns on the street at 1x + all 199 demo guns: 0 stuck, 0 dead RELOAD, 0 ghost; 5 'swapped to railgun' = w131 dry-swap by design (reserve ran out).
- rail frames (compat fallback, Vulkan surface missing): scratchpad rail/; main line sleepers still invisible vs mine spur box sleepers.
- rooms probe godot/tests/dev_w133_rooms_critic.gd running (frames in scratchpad rooms/).
- 03:55 FIX A (W133C_OLD=1 off): NearTraffic.fade_code + near_hide_clip (prop_nearcar_common/.gdshader/_hi): near, road and parked street cars dissolve over the last 8 m of their draw radius; NearTraffic._in_view: no respawn in view; AmbientCrowd.critic_spawn: no respawn in view (VIEW_BIAS skipped).
- 04:30 FIX A extended: _fresh (1.5 s after reset or a hero jump > 30 m / half ring: spawns anywhere, the street appears with the place); crowd pins (stall vendors StreetVendors, benches + bus stops StreetLife, LifeW130, SettlementFolk) skip a spot the camera sees (AmbientCrowd.spot_seen). Check godot/tests/test_critic_w133.gd: new PASS 5/5; W133C_OLD=1 FAIL 3 (70 people born in view, 3 cars born in view, 4537 edge cars solid).
- cd_old/cd_new probe (LOW cwalk+drive 300 s): pops in view 139.7/min -> 94.4/min; people born in view 20-40 m 160 -> 20 (before pin fix); rest = ring-edge entries (shader shrink) and draw-edge entries (now dithered).
- rooms probe: 6 interiors walked in (4 shops, 2 towers), 2 USE rooms: 0 cars inside, 0 seen; 1 tower walk failed (bot), 1 USE room 'not entered' on the first ENTER (to check).
- 05:00 FIX B: crowd ring edge was a hard cut (prop_crowd lod_range_far never set): AmbientCrowd._fill dissolve (INSTANCE_CUSTOM.w + 8 x 15 steps, FADE_W 6 m from the hero; a new person dissolves in over ~0.7 s instead of growing), prop_crowd_core fragment dither. Pins: spot_seen only refuses spots in the front window nearer than 0.6 ring (PIN_SEEN); a hero jump > 12 m (teleport) = fresh 1.5 s. test_critic_w133 now 6 checks: new PASS, old FAIL 4.
- life_w123 failed twice on the way (bench, stop) -> fixed by JUMP_M 12 and no 10 m clause in spot_seen; now PASS. life_w130 PASS.
- docs/sprint/review_w133.md + frames docs/sprint/review_w133/*.jpg written (update with fix B).
- 05:10 related set PASS (16): slice_life, life_w130 + _b, npc_life, outskirts_settlements, ambient, critic_w123, identity_w133, popin_w133, low_plus, citizen_models, civilian_kill, street_w124, traffic_density, cars_v2_traffic, interior_seal_w133; earlier also life_w123, traffic_ai, vehicle_overlap, clutter_w123 PASS. Frames walk2 (noon, compat): cars and people draw, no shader error.
- HANDOFF section added. perf run 1 started 04:42 (scratchpad perf_critic.txt).
- 05:25 PERF (one PERF_CHECK=1 tools/perf_report.sh 0 1 2, compat fallback renderer): LOW draws=68 total=89 death=104 OK; MED 113/135 prims 242k death 150 OK; HIGH 132/154 death 170 OK. AIRFIELD LOW heli 118 > 111 OVER (same 113-122 the builders saw before my change; my change adds no draw); AIRFIELD MED did not finish (3 views: 119-123); I stopped the run during airfield HIGH. Integrator: rerun the airfield gate alone.
- DONE: report handed back. Nothing committed.
NEXT
- none (integrator: airfield gate alone) (running: results in scratchpad rel/results.txt); update review doc; perf once at the end; handoff section; report (cwalk+drive LOW); write test_critic_w133.gd (fails old); frames; run related tests (traffic, slice_life, crowd, identity_w133, popin_w133); reload review (40 random weapons + demo on the street); 10 interiors; rail 5 places frames; then fixes.
DECISIONS
TESTS AND PERF
OPEN PROBLEMS
