# w130-life progress log
GOAL: wave 130 world life density (people, cars, animals, enemies that find you); test tests/test_life_w130.gd by real touch.
DONE
- 17:55 started, read ROUND7, PLAN, ROUND6 rules, HANDOFF tail.
- bus-stop flake cause (CI 45860881400 log: "stood 0.0 s inf m ... speed now 11.0"): the bus turned away (TURN_CHANCE 0.22) at the junction before its stop
- 18:40 code: NEW scripts/ambient/life_w130.gd (class LifeW130, import run; switch LifeW130.on, W130_OLD=1 = old): field folk at airport+army base (pinned crowd slots),
  fauna_here (city creatures over the city only), filter_species (livestock near farms/towns, zebras >320 m from towns/farms/airfield), BUS_ROUTE.
  Hooks: ambient_city.gd (field_folk setup/tier/reset/step), ambient_fauna.gd (step: off outside city, flocks reseeded over the roofs), wildlife_world.gd (_choose_species),
  near_traffic.gd (turn decision: `not _bus_route(i, u)`; new func _bus_route)
- tests/test_life_w130.gd written (airport, army base, animals, country, bus x8)
- 19:05 2nd bus cause found by the bus check (debug): the bus pulled to the kerb 24 m early over parked cars (field PARKED) and the overlap net removed it ("gone (overlap 1)").
  Fix near_traffic.gd: pull-in only where TrafficField.clear at the pulled pose. Bus part 8/8 PASS. Airport: +2 baggage crew per gate; fauna check = over the airfield (pad+40 m).
- 19:40 bus also blocked by test placement on a real car (setup now picks a clear spot); test split: tests/test_life_w130.gd (airport, base, animals, country, town) and
  tests/test_life_w130_b.gd (bus x8; runner caps a file at 140 s). Fauna hidden after the move too (1 creature slipped over the pad).
- 19:50 FOUND: the crowd MultiMesh cull box was the city (City.AABB_R 1140): folk at the army base / towns outside it never drawn (frames base old vs new).
  Fix ambient_city.gd _crowd_box(): the box of the crowd nodes (far, mirror, near) follows the hero. Check: _undrawn() in army base + town parts.
- results: new a PASS (before draw-box parts), b PASS 8/8 (x4 runs); OLD a FAIL 5/9, b FAIL 2 of 3 runs (turned away; gone by overlap)
- frames /tmp/claude-0/w130/lf2 (old base: no soldiers), lf3 (new: soldiers at the row), lf2/gates_aft (crew at the aft hold), lf4 + lf4o town
NEXT
- run test new + W130_OLD=1, frames (bot) of airport folk at 1200x540, perf at end
DECISIONS
- LifeW130.on / W130_OLD=1; AmbientCity.field_folk (LifeW130 instance); LifeW130.CAPS 8/12/16
TESTS AND PERF
OPEN PROBLEMS
- 18:20 density probe tests/dev_w130_probe.gd (MED, 16 s, max counts; civ/cars r60, city_fauna/wild r120, road_cars/foes r150):
  city (-30,0,4): civ 84 (walk 54, chat 27, shop 18), cars 50 (moving 21), sit 2, vendors 2, alien fauna 28, foes 2
  outskirts town (1440,-1010): civ 4 (pinned folk only), road cars 10, alien city fauna 10 (WRONG), wild 14 incl. zebra with cow/sheep
  airport apron (920,1144): civ 0, cars 0, alien city fauna 28 (WRONG: owner/critic "alien fauna on the apron"), wild 13 (fox, deer, coyote, sheep)
  army base (964,1369): civ 0, parked vehicles 19, alien fauna 11 (WRONG), wild 14 incl. zebra
  country (-1250,4,250): civ 0, road cars 5, alien fauna 9 (WRONG), wild 14 (wolf, fox, deer)
- bus-stop check test_life_w123 ran 2/2 PASS here (stood 5.5/5.8 s): flake not reproduced yet
- 19:50 restarted; perf1 (run 1 of 2) found complete: LOW death 108 OK, MED 146 / tris 274k OK, HIGH 161 OK, AIR LOW PASS. Now: final runs of test a+b new and a old.
- 19:55 final runs (new code): test_life_w130 PASS, test_life_w130_b PASS, test_life_w123 PASS, test_street_w124 PASS.
  test_integration: nodes 3145 (< 7000) ok, but the whole test hits its 120 s timeout under machine load for BOTH new and W130_OLD=1 (old 117 s pass once, then 121 s timeout): load, not this wave; not touched.
- frames checked: lf3/gates_aft (crew at the aft hold), lf4 vs lf4o town (one more person drawn at the door). Pre-existing: black slab in the town foreground (old too), not touched.
- perf (run 1 of 2, all code in): LOW draws 68/89 death 108 OK; MED 95/126 death 146, tris 274k OK; HIGH 111/146 death 161 OK; AIRFIELD LOW PASS (worst 107 tank9).
STATUS: DONE, report sent.
