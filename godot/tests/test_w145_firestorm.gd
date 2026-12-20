extends RefCounted
## WAVE 145 A NEW KIND OF JOB: FIRESTORM (QuantumJobs, FirestormSteps; score_w144 gap 2 "same job types for 9 waves ... one more kind of job"). The RULES of the job in the real main
## scene. The hero is moved by teleport here (set-up); the job PLAYED BY FINGER is tests/test_w145_mission_touch.gd and tests/test_w145_first_hour.gd.
##   F1 the job is data on top of the old ones: the sixteen city types, the eighteen step kinds and the board's own tables are untouched; FIRESTORM has a card (title, hook, brief,
##      glyph, pay by route), three steps (reach, smash + burn, reach + detonate) that validate, and a tint and an icon on the board screen
##   F2 the live board offers it: for sure in the first offers after a finished job, in place of the last ordinary card, never in place of a world / air / tank / snake card;
##      not at all with QuantumJobs.on = false
##   F3 the burn step: the fuel trucks stand ahead on the street, the guards around them, the HUD line counts 0/n, the waypoint is a truck; FREE_FIRST street cars were pooled first
##   F4 a truck counts the moment it burns (not only as a wreck), the toast says so, the waypoint moves on; a truck the manager FREED still counts (no script error: the first probe
##      run stopped the step there); the wrecks add no wanted heat
##   F5 all torched: the step is done by itself and GET CLEAR is placed back down the street, far from the dump
##   F6 GET CLEAR: the dump blows ONCE, when the hero is SAFE metres away (not before), as the quantum bomb of the blast table, credited to the hero, with a burning field; the hero
##      is not hurt
##   F7 the ring ends the job: the board pays the offer, the outcome line is FIRESTORM's, the streak counts it
##   F8 a dropped job leaves nothing: no truck held, no dump waiting to blow on a later job
##   F9 the phone HUD's GRAB poll before the Player's first tick is not a script error (HeroVerbs.find_target; it was one on every boot of the probe)
##   F10 the stealth alert pip ('?' / '!' above an enemy, fx_threat mode 4) is not swallowed by the health bar branch (it drew a filled white plate over every suspicious guard:
##      seen in the first rendered frames of the burn step)
## Fail-first: on origin/main (e28a7645) QuantumJobs and FirestormSteps do not exist: the test does not compile.
## Run: tools/test.sh tests/test_w145_firestorm.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
var L: Lib
var said: Array[String] = []


## w145 checker: counts the engine errors (script errors included) logged while it is added (OS.add_logger, as tests/test_w144_stability.gd does).
class ErrCount extends Logger:
	var n := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		n += 1
	func _log_message(_message: String, _error: bool) -> void:
		pass


func _tp(at: Vector3, yaw := 0.0) -> void:
	await L.tp(Vector3(at.x, 0.5, at.z), yaw)


func run(h: Node) -> void:
	# F9 first: a HeroVerbs nobody has set up
	var hv := HeroVerbs.new()
	var lg := ErrCount.new()                                # w145 checker: a script error inside find_target still RETURNS {} (the typed default), so the old code passed the answer check;
	OS.add_logger(lg)                                       # the error itself is what this check is about: count it through the engine's logger
	var res: Variant = hv.call(&"find_target")
	OS.remove_logger(lg)
	TestLib.check(res is Dictionary and (res as Dictionary).is_empty() and lg.n == 0, "F9 HeroVerbs.find_target before its set-up answers {} with no script error (%d engine errors) [old fails]" % lg.n)
	# F10: the alert pip is not drawn by the health bar branch
	var code := (load("res://assets/shaders/fx_threat.gdshader") as Shader).code
	var bar_at := code.find("if (v_data.w > 2.5")
	var bar_line := code.substr(bar_at, code.find("\n", bar_at) - bar_at) if bar_at >= 0 else ""
	TestLib.check(bar_at >= 0 and bar_line.contains("v_data.w < 3.5") and code.find("mode > 3.5") > bar_at,
		"F10 fx_threat: the health bar branch takes mode 3 only, so the alert pip (mode 4) reaches its own '?' / '!' branch ('%s') [old fails]" % bar_line.strip_edges())
	L = Lib.new()
	await L.start(h)
	var ms := Game.missions as Missions
	var board := ms.board
	var k := ms.campaign
	var vm := Game.vehicles as VehicleManager
	var prog := Game.progress as Progress
	var was_card := ResultCard.enabled
	ResultCard.enabled = false
	Game.message.connect(func(t: String, _s: float) -> void: said.append(t))
	board.set_take_over(true)
	board.auto_open = false
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	await L.f(10)
	board.first_pending = false
	k.guide_enabled = false
	await _tp(Vector3(14.0, 0.0, 120.0))
	# ---- F1 data
	TestLib.check(MissionBoard.TYPES.size() == 16 and MissionBoard.DEFS.size() == 16 and MissionBoard.OUTCOMES.size() == 16 and CampaignRunner.StepKinds.size() == 18,
		"F1 the sixteen city types, their outcomes and the eighteen step kinds are untouched")
	TestLib.check(QuantumJobs.TYPES == [&"firestorm"] and not MissionBoard.DEFS.has(&"firestorm"), "F1 FIRESTORM is a job of its own table (QuantumJobs)")
	var o := board.build(&"firestorm", L.p.global_position)
	var steps: Array = o.get("steps", [])
	var kinds: Array = steps.map(func(s: Dictionary) -> String: return str(s["kind"]))
	TestLib.check(not o.is_empty() and str(o["title"]) == "FIRESTORM" and str(o["hook"]) != "" and str(o["brief"]).contains(str(o["hook"])) and str(o["outcome"]).contains("FUEL DUMP") and o["glyph"] == &"blast",
		"F1 its card: '%s', hook '%s', outcome '%s'" % [o.get("title", ""), o.get("hook", ""), o.get("outcome", "")])
	TestLib.check(kinds == ["reach", "smash", "reach"] and bool(steps[1].get("burn", false)) and bool(steps[2].get("detonate", false)) and int(steps[1]["n"]) == 3,
		"F1 three steps: reach, smash + burn (3 trucks), reach + detonate (%s)" % str(kinds))
	var texts_ok := true
	for s: Dictionary in steps:
		texts_ok = texts_ok and str(s["text"]).length() <= 40
	TestLib.check(CampaignSteps.validate_chapter(o["chapter"]).is_empty() and texts_ok, "F1 the chapter validates and its objective lines are short (%s)" % str(CampaignSteps.validate_chapter(o["chapter"])))
	var d0: float = board.distance_to(o)
	TestLib.check(int(o["reward"]) == MissionBoard.pay_for(float(QuantumJobs.DEFS[&"firestorm"]["base"]), float(o["route_m"]), board.tier()) and int(o["reward"]) >= 300 and d0 >= 40.0 and d0 <= 90.0,
		"F1 it pays by its route like a city job (%d credits for %.0f m) and starts %.0f m away" % [int(o["reward"]), float(o["route_m"]), d0])
	TestLib.check(MissionBoardScreen.ICON_OF.has(&"firestorm") and MissionBoardScreen.tint_of(&"firestorm") == UiUtil.RED, "F1 the board screen has its icon and its red tint")
	# ---- F2 the live board offers it
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var base: Array[StringName] = [&"patrol", &"courier", &"hack"]
	var fresh := QuantumJobs.inject(base, rng, true)
	TestLib.check(fresh == [&"patrol", &"courier", &"firestorm"] and base == [&"patrol", &"courier", &"hack"], "F2 fresh (a job finished, FIRESTORM not played yet): it takes the last ordinary card for sure (%s)" % str(fresh))
	var worldy: Array[StringName] = [&"patrol", &"air_dogfight", &"tank_battle"]
	TestLib.check(QuantumJobs.inject(worldy, rng, true) == [&"firestorm", &"air_dogfight", &"tank_battle"], "F2 an air or tank card is never replaced (%s)" % str(QuantumJobs.inject(worldy, rng, true)))
	var all_world: Array[StringName] = [&"air_dogfight", &"tank_battle"]
	TestLib.check(QuantumJobs.inject(all_world, rng, true) == all_world, "F2 a board with no ordinary card is left alone")
	var hits := 0
	for i in 200:
		if QuantumJobs.inject(base, rng, false).has(&"firestorm"):
			hits += 1
	TestLib.check(hits >= 30 and hits <= 95, "F2 later it comes now and then (%d of 200, chance %.2f)" % [hits, QuantumJobs.INJECT_CHANCE])
	var again := 0
	for i in 60:
		if QuantumJobs.inject(base, rng, false, [&"firestorm"]).has(&"firestorm"):
			again += 1
	TestLib.check(again == 0, "F2 a FIRESTORM among the last offers is not offered again at once (%d of 60)" % again)
	QuantumJobs.on = false
	TestLib.check(QuantumJobs.inject(base, rng, true) == base and board.build(&"firestorm", L.p.global_position).is_empty(), "F2 QuantumJobs.on = false: the wave 144 board")
	QuantumJobs.on = true
	board.world_offers = true
	board.done_count = 1
	board.types_done.clear()
	var offered := 0
	for i in 4:
		board.generate(L.p.global_position)
		print("w145 live offers: ", board.offers.map(func(x: Dictionary) -> String: return str(x["type"])))
		if board.offers.any(func(x: Dictionary) -> bool: return x["type"] == &"firestorm"):
			offered += 1
	TestLib.check(offered == 4, "F2 the live board (world offers on) after the first finished job: FIRESTORM is on it every time until it was played (%d of 4)" % offered)
	board.types_done[&"firestorm"] = 1
	board.world_offers = false
	board.done_count = 0
	board.types_done.clear()
	# ---- F3 the burn step
	board.streak = 0
	var c0 := prog.credits
	var list0 := vm.list.size()
	var held0 := 0
	for v in vm.list:
		if v.has_meta(&"hold"):
			held0 += 1
	o = board.build(&"firestorm", L.p.global_position)
	var accepted := board.accept_offer(o)
	for i in 240:
		await L.f(1)
		if k.state == &"active":
			break
	TestLib.check(accepted and board.is_running() and k.kind == &"reach", "F3 the job starts: %s" % k.hud_line())
	var dump_goal: Vector3 = o["pos"]
	var from := L.p.global_position
	var dir := (Vector3(dump_goal.x, 0.0, dump_goal.z) - Vector3(from.x, 0.0, from.z)).normalized()
	await _tp(dump_goal - dir * 12.0, Lib.yaw_to(from, dump_goal))
	for i in 240:
		await L.f(1)
		if k.state == &"active" and k.kind == &"smash":
			break
	var fire: FirestormSteps = k.fire
	var heat0 := Game.heat
	var trucks: Array = fire.trucks.duplicate()
	var ahead := true
	var spread := 0.0
	for tv: Variant in trucks:
		var t := tv as Vehicle
		ahead = ahead and t.kind == &"truck" and t.has_meta(&"hold") and VehicleManager.outside_cap(t) and t.global_position.distance_to(L.p.global_position) >= 18.0 and t.global_position.distance_to(L.p.global_position) <= 70.0
		spread = maxf(spread, t.global_position.distance_to((trucks[0] as Vehicle).global_position))
	TestLib.check(k.kind == &"smash" and trucks.size() == 3 and ahead and spread >= 20.0 and k.foes_alive() == 3,
		"F3 the burn step: %d fuel trucks held outside the street cap, 18 to 70 m ahead in a %.0f m line, %d guards" % [trucks.size(), spread, k.foes_alive()])
	TestLib.check(k.hud_line().contains("TORCH THE FUEL TRUCKS") and k.hud_line().contains("0/3") and (k.waypoint().get("pos", Vector3.INF) as Vector3).distance_to((trucks[0] as Vehicle).global_position) < 3.0,
		"F3 the objective line counts the trucks ('%s') and the waypoint is the nearest truck" % k.hud_line())
	TestLib.check((trucks[0] as Vehicle).max_hp >= 600.0, "F3 a fuel truck is big: %.0f hp (amped guns need something to chew on)" % (trucks[0] as Vehicle).max_hp)
	# ---- F4 a burning truck counts; a freed one too
	said.clear()
	var t0 := trucks[0] as Vehicle
	t0.damage(t0.max_hp * 0.9)                               # shot down to under 15 %: it burns (Vehicle.dmg_state 2) and will blow by itself
	await L.f(6)
	var burning := t0.dmg_state >= 2 and not t0.dead
	TestLib.check(fire.torched_count() >= 1 and k.hud_line().contains("1/3") and said.any(func(x: String) -> bool: return x.contains("FUEL TRUCK BURNING  1/3")),
		"F4 a truck counts the moment it BURNS (burning and not yet a wreck: %s): '%s'" % [burning, k.hud_line()])
	TestLib.check((k.waypoint().get("pos", Vector3.INF) as Vector3).distance_to(t0.global_position) > 6.0, "F4 the waypoint moved on to a truck still sound")
	var t1 := trucks[1] as Vehicle
	vm._release(t1)                                        # the manager took a wreck away ...
	(vm._pool[&"truck"] as Array).erase(t1)
	t1.free()                                              # ... and its pool freed it (VehicleManager._acquire does when the node bound is reached)
	await L.f(6)
	TestLib.check(fire.torched_count() >= 2 and k.state == &"active" and k.kind == &"smash", "F4 a truck that was FREED counts as torched and the step ticks on (no script error) (%d)" % fire.torched_count())
	# ---- F5 the last one
	var t2 := trucks[2] as Vehicle
	t2.ignite(0.5)                                         # the fire of the wreck beside it
	for i in 600:
		await L.f(1)
		if k.kind == &"reach" and k.state == &"active" and k.step_index == 2:
			break
	var dump := fire.dump
	var clear_at := k.pos
	TestLib.check(k.step_index == 2 and bool(k.step.get("detonate", false)) and dump.is_finite(), "F5 every truck torched: the step is done by itself and GET CLEAR begins ('%s')" % k.hud_line())
	TestLib.check(Vector2(clear_at.x - dump.x, clear_at.z - dump.z).length() >= FirestormSteps.SAFE + 10.0 and absf(Vector2(clear_at.x - dump_goal.x, clear_at.z - dump_goal.z).length() - FirestormSteps.CLEAR_BACK) < 1.0,
		"F5 the GET CLEAR ring is back down the street, %.0f m from the dump (the blast needs %.0f)" % [Vector2(clear_at.x - dump.x, clear_at.z - dump.z).length(), FirestormSteps.SAFE])
	for i in 200:                                          # the burning trucks blow (their fuses)
		await L.f(1)
		if t0.dead and (not is_instance_valid(t2) or t2.dead):
			break
	TestLib.check(Game.heat <= heat0 + FirestormSteps.HEAT_KEEP + 0.01, "F4 the job's wrecks and guards do not escalate the wanted level (%.2f -> %.2f, at most +%.1f)" % [heat0, Game.heat, FirestormSteps.HEAT_KEEP])
	# ---- F6 the dump
	var toward := (Vector3(clear_at.x, 0.0, clear_at.z) - Vector3(dump.x, 0.0, dump.z)).normalized()
	await _tp(dump + toward * (FirestormSteps.SAFE - 8.0))
	await L.f(20)
	TestLib.check(fire.detonations == 0 and fire.dump.is_finite(), "F6 %.0f m from the dump: it does not blow yet" % (FirestormSteps.SAFE - 8.0))
	(Game.enemies as EnemyManager).clear()                 # set-up: nobody else shoots at him while the blast is measured
	TestMode.god = false
	L.p.hp = L.p.max_hp
	var hp0 := L.p.hp
	var b0 := BlastTable.blasts
	var ops := BlastOps.shared(h.get_tree())
	await _tp(dump + toward * (FirestormSteps.SAFE + 3.0))
	for i in 60:
		await L.f(1)
		if fire.detonations > 0:
			break
	var e := BlastTable.entry(FirestormSteps.BLAST_ID)
	var fields := 0
	for z: Dictionary in ops._zones:
		if StringName(z["kind"]) == &"fire" and (z["pos"] as Vector3).distance_to(dump) < 30.0 and BlastTable._is_hero(z.get("src"), {}):
			fields += 1
	TestLib.check(fire.detonations == 1 and BlastTable.blasts > b0 and not e.is_empty() and str(e.get("element", "")) == "quantum" and fire.hero_at_blast >= FirestormSteps.SAFE,
		"F6 clear of it (%.0f m): the dump blows ONCE as the %s (%s, r %.0f m)" % [fire.hero_at_blast, str(e.get("name", "")), str(e.get("element", "")), float(e.get("radius", 0.0)) * BlastTable.radius_amp(e) if not e.is_empty() else 0.0])
	TestLib.check(fields >= 1 and said.any(func(x: String) -> bool: return x.contains("THE DUMP IS GONE")), "F6 it leaves the hero's own burning field at the dump (%d) and the toast" % fields)
	await L.f(30)
	await L.f(40)
	TestLib.check(L.p.hp >= hp0 - 0.5 and fire.detonations == 1 and fire.chain_blasts == 2, "F6 the hero is not hurt by it, it does not blow twice, and the two ends of the line cook off after it (hp %.0f -> %.0f, chain %d)" % [hp0, L.p.hp, fire.chain_blasts])
	TestMode.god = true
	# ---- F7 the ring ends the job
	await _tp(clear_at)
	for i in 240:
		await L.f(1)
		if not board.is_running():
			break
	TestLib.check(not board.is_running() and bool(board.last_result.get("ok", false)) and int(board.last_result.get("reward", 0)) == int(o["reward"]) and prog.credits - c0 >= int(o["reward"]),
		"F7 the ring ends the job: paid %d (the offer %d), credits %d -> %d" % [int(board.last_result.get("reward", 0)), int(o["reward"]), c0, prog.credits])
	TestLib.check(str(board.last_result.get("outcome", "")) == str(QuantumJobs.OUTCOMES[&"firestorm"]) and board.streak == 1 and int(board.types_done.get(&"firestorm", 0)) == 1 and fire.detonations == 1,
		"F7 the outcome is FIRESTORM's ('%s'), the streak counts it (%d)" % [str(board.last_result.get("outcome", "")), board.streak])
	# ---- F8 a dropped job leaves nothing
	await _tp(Vector3(14.0, 0.0, 120.0))
	o = board.build(&"firestorm", L.p.global_position)
	board.accept_offer(o)
	dump_goal = o["pos"]
	from = L.p.global_position
	dir = (Vector3(dump_goal.x, 0.0, dump_goal.z) - Vector3(from.x, 0.0, from.z)).normalized()
	await _tp(dump_goal - dir * 12.0, Lib.yaw_to(from, dump_goal))
	for i in 240:
		await L.f(1)
		if k.state == &"active" and k.kind == &"smash":
			break
	var n_tr := fire.trucks.size()
	board.abandon()
	await L.f(4)
	var held := 0
	for v in vm.list:
		if v.has_meta(&"fuel_truck"):
			held += 1
	TestLib.check(n_tr == 3 and fire.trucks.is_empty() and held == 0 and board.streak == 0, "F8 a dropped FIRESTORM: its %d trucks went back to the pool (%d left), the streak is reset" % [n_tr, held])
	var det := fire.detonations
	o = board.build(&"courier", L.p.global_position)
	board.accept_offer(o)
	await L.f(10)
	k.chapter_completed.emit(k.chapter())
	await L.f(10)
	TestLib.check(fire.detonations == det, "F8 no dump is left waiting to blow on a later job (%d)" % (fire.detonations - det))
	if board.is_running():
		board.abandon()
	ResultCard.enabled = was_card
	k.guide_enabled = true
	await L.finish()
