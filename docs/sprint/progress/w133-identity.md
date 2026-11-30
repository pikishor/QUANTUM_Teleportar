GOAL: every vehicle / aircraft / person keeps ONE identity (kind, model, colour, livery, damage) for its life (owner round 8 item 1).
DONE
- (started 2026-11-29) read ROUND7, OWNER_ROUND8, PLAN, ROUND6 rules, HANDOFF tail.
- step 1 (restart 2) mapped representations; CAUSES FOUND BY READING (probe to confirm):
  C1 near/road/parked car -> real Vehicle (promote*, VehicleManager.spawn_promoted*/spawn_parked): colour differs. Near shader near_paint(kind,pi)
     (prop_nearcar_common.gdshaderinc: taxi/truck/bus/police/amb/delivery/pickup own colours, PAINT[5],[7] differ from COLORS) vs VehicleVisual.set_paint
     -> VehicleSpecs.paint_for PALETTES (van/interceptor/bus palette by index): dark police -> white, white delivery -> oxblood, pickup other colour.
  C2 same promotion: activate() randomize_look adds random racing stripes (sport) and dirt.
  C3 ParkedCars kind = pick_kind(zone, NIGHT, hash): a regenerated cell gives the same bay another kind at another hour.
  C4 AirTraffic._next_kind at the gate / end of a crosser line swaps the model in place even in view.
  C5 AirTraffic model pool keyed by kind only: a pooled model keeps another flight's paint (livery swap on re-take).
  C6 AirTraffic._promote -> spawn_parked: random paint (activate) differs from the scenery model's paint.
  C7 fixed spawn points (VehicleManager._spawn_point: tanks, helis, planes): activate() random paint on every stream-in.
  C8 CitizenActors: a crowd person within 22 m becomes a pooled skinned actor of any variant (MED 2, HIGH 4), back at release.
  C9 AmbientCrowd.claim_slot takes the farthest walking person even in view (vendor pin changes seed).
  Vanish/appear in view (popin agent w133-popin owns those): real cars released at 124 m (shown to 140), near DRAW_R 42 m, spawns at 40 m.
- step 2: observer tests/identity_watch_w133.gd (tracks what is DRAWN: near MM lo/hi buffers, real vehicles, flights, crowd, actors; change = kind/colour/look
  change of a track in view) + probe tests/dev_w133_identity.gd (PROBE_Q, PROBE_SECS, PROBE_PHASES; run with runner --timeout=900). First LOW run (15 s phases):
  4 changes, all near->real colour (midnight compact, taxi) = C1 confirmed. Full old-code runs: /tmp/claude-0/w133id/probe_old_q{0,1}.txt
- step 3 (code, switch W133_OLD=1 = VehicleSpecs.identity_on false): VehicleSpecs.near_paint/wear_near_look + VehicleVisual.set_paint(c, exact)/plain_look,
  used by VehicleManager.spawn_promoted(+_path), ParkedCars.promote (C1, C2); ParkedCars kind without the hour (C3); AirTraffic._unseen defers _next_kind,
  pool key kind|paint, _promote wears the model's livery (C4-C6); VehicleManager._spawn_point paint+look from the point id (C7); CitizenActors._want_w133 +
  AmbientCrowd.life/seen (C8); AmbientCrowd.claim_slot skips seen people (C9).
- old-code probe 45 s phases: LOW 1 change (pickup red->green on promotion), MED 14 car (all near->real colour: red van->white, white delivery->orange,
  taxi, grey/midnight) + 1 air (pad heli hauler -> h_utility at 371 m in view). People 0 on old code (actors not seen: check HumanoidVariants.available).
- step 4: test written tests/test_identity_w133.gd (cars: set-up 12 kind/paint combos in the other lane, GAS by finger; kerb noon/midnight; people walk
  + claim_slot vs seen; air: pad heli lap end in view, swipe away, promotion livery, pool key). NOT RUN YET.
- new-code probe LOW+MED 45 s phases (foot, drive, fly): 0 changes in view (was LOW 1, MED 15).
- C10 found by the test: AmbientCrowd._unpin restored _seed0 in place (a vendor turned into another person). Fix: keeps the look, slot seed back at next spawn.
- test_identity_w133.gd: NEW PASS 14/14 (76 s), W133_OLD=1 FAIL 8 of 14 (cars colour 10, kerb, people 13, claim, heli lap, livery 2/4, air, pool).
- look bot tests/bot_w133_identity.gd: frames /tmp/claude-0/w133id/crop.png looked at: old red near van -> white real van; new red stays red.
- HANDOFF section written. Related tests running (22 files, log /tmp/claude-0/w133id/r_*.txt).
- related tests 22/22 PASS (air_w126, airport_aircraft, armour_w118, cars_v2(+traffic), garage, slice_life, street_w124, traffic_ai/density, vehicle_*, w126-w128 critics...).
- perf run 1 (machine load 16): LOW OK draws 70/91 death 105; MED OK 113/135 prims 274k death 150; HIGH NO_RESULT (bot did not finish under load);
  AIR LOW OVER: heli view worst 122 (budget 111). Checking A/B with W133_OLD=1 on AIR_VIEWS=heli tier 0.
- A/B AIR_VIEWS=heli tier 0: new 113, W133_OLD=1 113 (identical: the airfield heli view over 111 is not from this task; tree / other agent). perf run 1 timed out in MED air.
- perf run 2 (last allowed): HIGH only, PERF_AIR=0 -> /tmp/claude-0/w133id/perf2.txt
- perf run 2: HIGH NO_RESULT again (bot did not finish, machine load 12-16 with the other agent). Both allowed runs used: integrator must rerun HIGH.
DONE. Report delivered.
OLD NEXT
2. finger-only probe in main scene (LOW, MED) logging identity changes in view
3. fix root causes, test godot/tests/test_identity_w133.gd (fails on old code: W133_OLD=1)
DECISIONS
TESTS AND PERF
OPEN PROBLEMS
