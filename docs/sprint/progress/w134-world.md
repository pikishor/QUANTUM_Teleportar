# w134-world progress log
GOAL: owner round 9 items 1-2: (1) no vegetation pop-in (trees, shrubs, grass, rocks) on foot / drive / fly low, LOW+MED, test failing on old code; (2) crisp world from the air (fog / haze by altitude, far LOD), before/after frames 50/150/400 m LOW+MED in docs/sprint/review_w134/.
DONE
- (start 2026-11-30) read ROUND7, OWNER_ROUND9, ROUND6 rules, HANDOFF tail, w133-popin log.
- CAUSE (veg): VegetationWorld wrote the dissolve (INSTANCE_CUSTOM.g) once per refill (every 5 m): grass/shrub bands 4-6 m and tree LOD bands 2.5 m were crossed in ONE refill -> pops;
  impostors: half the far trees dropped at r1 and the kept ones grew 1.25x at once; refills waited seconds in the shared WorkerThreadPool behind terrain jobs (pops when flying/driving).
- FIX (switch W134V_OLD=1): assets/shaders/veg_fade.gdshaderinc (global veg_eye, declared in LandClimate.ensure; out band in .g, in band in .a; collapse when gone) in
  vegetation / land_tree / land_impostor (smooth grow: grow/grow_at/grow_keep uniforms) / land_rock shaders; VegetationWorld._job_w134 (bands per LOD level, BAND_MIN 6 m, rocks/logs/
  driftwood LOD cross-fade, dropped impostors thin over 50 m past r1), capsule inclusion c -> c + vel * max(2 s, 2 lag + 0.3) (+ SLACK 6 m), own Thread for refills (+ lag stats).
- Tests: tests/veg_pop_lib.gd (per-plant detector), tests/forest_roam_w134.gd (body), test_popin_forest_w134.gd (LOW), _b (MED). LOW new PASS (0/0/0 walk 117 m, drive 250 m, fly 402 m).
  OLD LOW: FAIL 115 / 280 / 501 pops (first runs; walk then was blocked by a trunk, fixed the route).
- MED new PASS 0/0/0; OLD (W134V_OLD=1) LOW FAIL 355/455/477, MED FAIL 373/826/625 pops in view (12 s each).
- ITEM 2 causes (frames bot tests/bot_w134_air.gd): fog density 0.0052 city / 0.00156 country is the same at any height (400 m below = 87 % fog in the city); with less fog the
  city's building window (560 m x 0.65 LOW) showed empty lots; impostor crosses are edge-on from above (forest vanished from the air).
- ITEM 2 fixes (switch W134H_OLD=1 haze + city window; W134V_OLD=1 veg): Weather.air_cap (density <= 0.17 / height over 30 m, floor 0.00083/0.000625/0.0005 per tier);
  city_stream.gd Family.air (+3.2 m radius per m of camera height, 12 m steps) on Buildings_* and Skyline_* (city.gd); impostor TOP card (LandKit._make_cross, land_impostor.gdshader)
  + kept impostors reach farther with eye height (air_k/air_max, live via veg_eye.w = 1 + height).
- Found + fixed: VegetationWorld's "deep inside the city" skip measured the distance OUTSIDE the city: after a teleport from the city to a far forest no plant was drawn.
- tests/air_clear_w134.gd (body) + test_air_clear_w134.gd (LOW) / _b (MED): fingers climb to 150 m over city + forest. New PASS both; OLD (W134H_OLD=1 W134V_OLD=1) LOW FAIL 3, MED FAIL 4.
- LOW frames saved: docs/sprint/review_w134/w134_air_low_* (before/after + sheets), looked at: city whole + clear, forest drawn from 150 m.
- Budget fix (test_landscape_dressing tris LOW/MED/HIGH < 65k/120k/210k; mine were 65k/142k/245k): distances count the eye's height (veg_dist, sqrt(dxz^2 + alt^2)),
  SLACK 5 with band-aware margin max(SLACK - 0.4 band, 0) (half for the heavy LOD0), BAND_MIN 3 (widened by speed * 0.4 s), no inner slack, THIN_SPAN 30, refill when the
  stretch ahead is stale (start from rest). Now 105.8k / 115.8k(MED) / 207.9k(HIGH) at the test spot (old 42.7k/104.2k/201.4k). test_landscape_dressing imp tris 4 -> 6 (top card).
- Final forest tests: LOW PASS, MED PASS (0 pops all modes).
- test_outskirts_sites asserts imp <= 4 triangles: the extra top card (6 tris) was dropped (land_kit.gd restored, test_landscape_dressing restored); instead the second
  quad of the cross LAYS DOWN across the crown when the camera is high over the tree (land_impostor.gdshader top_on, to_cam.y 0.45-0.7, dithered mapping change). 4 tris.
- Related: test_popin_w133 PASS, test_touch_buttons_r7 PASS, test_w127_critic PASS, test_landscape_dressing PASS (before the lay-down change: rerun).
- eye_alt eased (delta*3): a bridge end under a driven car snapped grass bands (8 pops LOW driving) -> 0.
- FINAL checks (this tree): test_popin_forest_w134 PASS / _b PASS (0 pops on foot 117/97 m, drive 249 m, fly 402 m); W134V_OLD=1 LOW FAIL 358/535/525.
  test_air_clear_w134 PASS / _b PASS; OLD (both switches) FAIL 3 (LOW) / 4 (MED). test_landscape_dressing PASS (50.4k/115.8k/207.9k < 65k/120k/210k), test_outskirts_sites PASS,
  test_popin_w133 PASS, test_touch_buttons_r7 PASS, test_w127_critic PASS.
- Frames: docs/sprint/review_w134/w134_air_{low,med}_{forest,city}_{50,150,400}m_{before,after}.jpg + sheets (looked at).
NEXT
(done) report. HANDOFF section written. Nothing committed (integrators commit).
DECISIONS
- Switches: W134V_OLD=1 vegetation (live fades, impostor air reach / lay-down / grow, refill thread, city-skip fix); W134H_OLD=1 haze cap (Weather.air_cap) + city window air grow.
- Global shader param `veg_eye` (vec4, LandClimate.ensure). Dev probes: tests/dev_w134_forest_find.gd, dev_w134_city_count.gd, dev_w134_vegtris.gd; bot tests/bot_w134_air.gd.
TESTS AND PERF
- PERF_CHECK=1 tools/perf_report.sh 0 1 2 (run 1 of max 2, load 5-9 from other agents): LOW draws=71 total=92 prims=139k death=107 OK; MED 93/124 prims=274k death=142 OK;
  HIGH 106/141 prims=378k death=157 OK. AIR LOW PASS (flight 102 draws 149k prims, heli 105). AIR MED did not finish (heli 134 / 151 ok, every view inside); AIR HIGH first half
  PASS, second half did not finish (jet 122, heli 139 inside). Rerun alone (AIR_VIEWS=tank9,flight tools/air_perf.sh 1 2): MED tank9 109 / flight 112 draws (169k prims) PASS; HIGH tank9 125 / flight 130 (219k) PASS.
OPEN PROBLEMS
- Forest from 400 m still sparse (impostor reach max 700/850/1000 m with linear thinning); the city's props (lamps, AC) still vanish with camera height (w124 height_fade).
- Driving test car sometimes stops dead on road 10 near (-1590,-247) (MED, not traced; the check needs > 30 m).
