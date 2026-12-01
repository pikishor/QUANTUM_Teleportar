# w135-enemies progress log
GOAL: owner round 9 item 5, raise blocky ("lego") enemies to the level of the best ones; audit A/B/C, rebuild C, lift B, test test_enemy_look_w135.gd.

## DONE
- (start 2026-12-01) read ROUND7, PLAN_116_150, ROUND6 rules, HANDOFF w133/w134, OWNER_ROUND9.

- audit bot godot/tests/bot_enemy_audit_w135.gd (copy of bot_critic_foes + em:<EnemyTypes id>, wl:<animal>, FL_CAM=1 camera at the true distance, hero hidden and standing at the camera for LODs,
  HUD hidden, clear weather, no traffic). Spot FL_SPOT="-315,21.3,0" (wide road). 82 ids in scratchpad w135/rows.txt; before frames scratchpad w135/before/ (running).
  Run: FL_OUT=dir FL_TAG=1 FL_CAM=1 FL_SPOT="-315,21.3,0" FL_ROWS="em:sentinel;hiveling" FL_DIST=3,15 BOT_RES=844x390 QUALITY=1 ENGINE_ARGS="--fixed-fps 12" tools/bot.sh res://tests/bot_enemy_audit_w135.gd dir/seq 100000 1

- AUDIT (before, 844x390 MED noon, true 3 m / 15 m, frames scratchpad w135/before/; sheets copied to docs/sprint/review_w135/):
  A  em:sentinel/striker/heavy (Blender drones, baked atlas), merc_rifle/rocket/shotgun/sniper/medic/officer, auth_rifle/riot/heavy/breacher/ghost/drone/engineer (FoeHuman kit)
  B  em:operative (blue Vael trooper, plain), em:shield/flanker/sniper/carrier/warden/hunter/hivemother (Vael variants), em bosses overseer/smelter/bulwark/hound/skimmer
     (all ONE model, only scale/tint differ), vael_* and grid_walker/grid_heavy (creaturekit: smooth but flat vertex colour), wolf/coyote/boar/shark (Quaternius CC0)
  C  RosterKit procedural (low-poly boxes/cylinders, "lego"): hiveling shield_bearer jet_elite veil_stalker plate_brute beam_sniper strider crawler wasp_drone auto_turret,
     titans mountain_titan mech_colossus sea_leviathan air_gunship; AlienKit procedural: dune_maw sand_leviathan (tube worm), spore_sentry, hive_heart, relay_pod (cones), deep_kraken;
     cartoon toy bodies (Quaternius monster pack: googly eyes, halo + pitchfork devil): em:brute(bluedemon) em:walker/mender(demon) em:stalker/pouncer/phasewright(alien),
     skitter popper swarmer drift_ray hive_grunt acid_spitter crag_brute broodmother storm_drake hive_warden.

- REBUILD 1 (roster-2 procedural C's): tools/blender/creaturekit/pbr135.py (CreatureW135: surface kind per piece -> UV1 metallic/rough, UV0 box projection; rbox/plate/ring/piston),
  creaturekit/species_w135.py (10 bodies), tools/blender/model_foes_w135.py -> assets/models/foes/r135_*.glb (2-7k tris, generate_lods), tools/blender/make_w135_detail.py ->
  assets/textures/foe_w135_detail_hard/skin.png (own-made normal maps, normal-map import), assets/shaders/foe_creature_w135.gdshader (copy of foe_creature + PBR + normal map, no shader leg swing),
  scripts/roster/roster_look_w135.gd (RosterLookW135: BODY map, on = W135_OLD!=1, material()). Hooks "w135-enemies": roster_kit.setup_body (gid), roster_human.attach_creature (material), roster_foe far_k.
  First look after: big step up; guns hang at the side (biped rest pose) -> fix with an aim pose; plate brute's RosterKit plates still boxes.

- aim pose (species_w135.Held + aim(): arm x+40 fore x+24, gear built in the posed frame) for shield_bearer, jet_elite, beam_sniper; side view checked: rifle forward.
- plate brute plates = skinned extra nodes Plate_front/left/right* in the glb (pbr135.sub_of/build_extra); RosterLookW135.plate_node, hook in roster_foe._build_plates.
- titans rebuilt too: mountain_titan, mech_colossus, sea_leviathan, air_gunship (BODY map); RosterHuman.attach_creature now takes AlienCreature (bosses).
- TEST tests/test_enemy_look_w135.gd: new PASS (exit 0, 101 checks), W135_OLD=1 FAIL 86.

- after frames looked at (scratchpad w135/after): the ten + colossus + gunship A-/B+ (real silhouettes, joints, pistons, plates, glow details, PBR + detail normals);
  mountain_titan only B (a rock golem now, still blobby; crystals read white); sea_leviathan not visible on a street (water body), not judged in frames.
- contact sheets: docs/sprint/review_w135/before_after_1.jpg, _2.jpg (before/after 3 m and 15 m), audit_before_1..4.jpg (all 82 ids before).
- related tests PASS: test_enemy_roster2, test_enemy_look_v3, test_alien_world, test_fauna, test_director_round2_b. Credits: docs/THIRD_PARTY.md (own work).

## NEXT
1. perf gate (running, scratchpad w135/perf1.log); HANDOFF section; final report
2. OPEN for a later wave: EM cartoon bodies (brute, stalker, walker, pouncer, mender, phasewright: Quaternius monster pack, CharacterRig bone contract),
   AlienKit procedurals (dune_maw, reef_lurker, spore_sentry, hive_heart, relay_pod, sand_leviathan, deep_kraken, kraken_arm), Quaternius alien wildlife (skitter ... hive_warden),
   bosses overseer/smelter/bulwark/hound/skimmer share one model; mountain_titan second pass.

## DECISIONS
- body ids r135_<species>; RosterLookW135.BODY maps species -> body; switch W135_OLD=1. Same sizes, weak points, muzzles as RosterKit (no gameplay change). RosterKit procs kept as the fallback.
## TESTS AND PERF
## OPEN PROBLEMS
