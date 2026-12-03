class_name DemoMode
extends RefCounted
## DEMO MODE: a sandbox profile started from the DEMO button on the title screen (hud.gd). Everything is accessible at once (all chapters, side missions, weapons, attachments,
## upgrades at max, suits / schemes, a maxed garage car, the whole map, large credits) and every activity, set piece, boss, event, contract and interior is launchable from the
## DEMO menu (scripts/ui/demo_menu.gd). The profile lives in its own files (user://demo_*.cfg): Progress, the map, the interiors and the activities are pointed at them while the
## demo runs, so the real save is never read for writing or touched. Leaving the demo (QUIT DEMO, ABORT TO MENU, or state `menu`) puts the real paths, the real state, the difficulty
## and the toggles back. God mode and infinite ammo reuse TestMode. Headless-testable (tests/test_demo_mode.gd).

const SAVE := "user://demo_save.cfg"
const MAP := "user://demo_map.cfg"
const INTERIORS := "user://demo_interiors.cfg"
const ACTIVITIES := "user://demo_activities.cfg"
const FILES: Array[String] = [SAVE, SAVE + ".tmp", MAP, INTERIORS, ACTIVITIES]
const CREDITS := 999999
const CityEventsScript := preload("res://scripts/world/city_events.gd")

static var active := false
## w128-open (owner: "god mode" in demo): the demo starts with GOD MODE and INFINITE AMMO on and keeps them on (TOOLS can still switch them off). W128O_OLD=1: the old start (both off).
static var god_on_enter := OS.get_environment("W128O_OLD") != "1"

static var _hooked := false
static var _stash := {}


## Whether the DEMO button can start a demo now (title screen, a profile loaded, none running).
static func can_enter() -> bool:
	return not active and Game.state == &"menu" and Game.progress is Progress


## Starts the sandbox: fresh demo files, everything granted, a run begun without a new campaign. Returns false when it cannot start.
static func enter() -> bool:
	if not can_enter():
		return false
	var prog := Game.progress as Progress
	_stash_real(prog)
	if ProfileFiles.on:
		ProfileFiles.save_live()                            # w137-stability: the real module state on disk before the paths turn to the demo_ files
	active = true
	TestMode.reset_toggles()
	if god_on_enter:
		TestMode.god = true
		TestMode.infinite_ammo = true
	for f in FILES:
		_remove(f)
	if ProfileFiles.on:
		ProfileFiles.remove(ProfileFiles.demo_files())      # a fresh demo profile: alien sites, parts, finds, jobs, outskirts and snake flags start empty
		ProfileFiles.reload_all()
	_point_files(true, prog)
	_grant_all(prog)
	var m := Game.missions as Missions
	if m != null and m.campaign != null:
		m.campaign.enabled = false                      # a sandbox: no scripted step starts by itself (the DEMO menu starts chapters on request)
	if not _hooked:
		_hooked = true
		Game.state_changed.connect(_on_state)
	prog.autosave_enabled = true                       # saves go to the demo file only (prog.path)
	prog.begin_sandbox_run()
	prog.save_file()
	Game.say("DEMO MODE", 2.0)
	return true


## Leaves the demo (idempotent): stops whatever runs, restores the real paths and state, returns to the title.
static func quit() -> void:
	if not active:
		return
	_stop_everything()
	_finish()
	Game.state = &"menu"


static func _on_state(s: StringName) -> void:
	if active and s == &"menu":                        # ABORT TO MENU from the pause screen ends the demo too
		_stop_everything()
		_finish()


static func _finish() -> void:
	var prog := Game.progress as Progress
	active = false
	if ProfileFiles.on:
		ProfileFiles.reload_all()                           # w137-stability: the real module files again (nothing of the demo is kept)
	Upgrades.show_all = false
	TestMode.reset_toggles()
	Difficulty.set_mode(int(_stash.get("difficulty", Difficulty.NORMAL)))
	if not W137M.old:
		ProfileFiles.reload_side()                    # w137-missions #14: the side systems forget the demo's finds and read the real profile again
	if prog != null:
		_point_files(false, prog)
		prog.autosave_enabled = bool(_stash.get("autosave", false))
		prog.path = String(_stash.get("path", Progress.DEFAULT_PATH))
		if FileAccess.file_exists(prog.path) and prog.load_file():
			pass
		else:
			prog.new_campaign()
			prog.unlocked = int(_stash.get("unlocked", 1))
			prog.best = int(_stash.get("best", 0))
			prog.tutorial_done = bool(_stash.get("tutorial_done", false))
			prog.cine_seen = _stash.get("cine_seen", [] as Array[StringName])
	var m := Game.missions as Missions
	if m != null and m.campaign != null:
		m.campaign.enabled = bool(_stash.get("campaign", true))


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _stash_real(prog: Progress) -> void:
	var ig := InteriorGameplay.instance
	var acts := _activities()
	_stash = {
		"path": prog.path, "autosave": prog.autosave_enabled, "difficulty": Difficulty.current, "unlocked": prog.unlocked, "best": prog.best,
		"tutorial_done": prog.tutorial_done, "cine_seen": prog.cine_seen.duplicate(),
		"campaign": (Game.missions as Missions).campaign.enabled if Game.missions is Missions and (Game.missions as Missions).campaign != null else true,
		"map_path": MapScreen.path_override,
		"ig_path": ig.save_path if ig != null else "", "ig_done": ig.done.duplicate() if ig != null else {}, "ig_hinted": ig.hinted.duplicate() if ig != null else {},
		"ig_rumour": ig.rumour_index if ig != null else 0,
		"act_path": acts.save_path if acts != null else "", "act_best": acts.best.duplicate() if acts != null else {}, "act_board": acts.board.duplicate() if acts != null else [],
	}


## Points Progress, the map, the interiors and the activities at the demo files (on) or back at the real ones (off).
static func _point_files(on: bool, prog: Progress) -> void:
	var ig := InteriorGameplay.instance
	var acts := _activities()
	if on:
		prog.path = SAVE
		MapScreen.path_override = MAP
		if ig != null:
			ig.save_path = INTERIORS
			ig.done = {}
			ig.hinted = {}
			ig.rumour_index = 0
		if acts != null:
			acts.save_path = ACTIVITIES
			acts.best = {Activities.RANGE: 0.0, Activities.PARKOUR: 0.0, Activities.DRIFT: 0.0, Activities.ARENA: 0.0}
			acts.board = []
	else:
		MapScreen.path_override = String(_stash.get("map_path", ""))
		if ig != null:
			ig.save_path = String(_stash.get("ig_path", InteriorGameplay.SAVE_PATH))
			ig.done = _stash.get("ig_done", {})
			ig.hinted = _stash.get("ig_hinted", {})
			ig.rumour_index = int(_stash.get("ig_rumour", 0))
		if acts != null:
			acts.save_path = String(_stash.get("act_path", "user://activities.cfg"))
			acts.best = _stash.get("act_best", acts.best)
			acts.board = _stash.get("act_board", acts.board)
		for map: MapScreen in _maps():                  # the live map screen goes back to the real discovery file
			map.reload()


static func _activities() -> Activities:
	return Game.get_tree().get_first_node_in_group(&"activities") as Activities if Game.is_inside_tree() else null


static func _maps() -> Array[MapScreen]:
	var out: Array[MapScreen] = []
	for n in Game.get_tree().root.find_children("MapScreen", "MapScreen", true, false):
		out.append(n as MapScreen)
	return out


## Everything unlocked, owned and maxed (the profile in memory; the caller saves it to the demo file).
static func _grant_all(prog: Progress) -> void:
	prog.credits = CREDITS
	Upgrades.show_all = true                            # the demo shows every upgrade row and the skill / workbench tabs
	prog.reputation = Progress.REP_MAX
	prog.unlock(CampaignRunner.chapter_count() - 1)
	prog.unlock(11)
	var was := CrateReveal.enabled                      # 229 unlocks must not queue 229 reward cards (owner round 7: cards for 13 minutes over every screen)
	CrateReveal.enabled = false
	for id: StringName in WeaponDefs.IDS:
		prog.grant_weapon(id)
	CrateReveal.enabled = was
	CrateReveal.clear()
	for part: StringName in Attachments.IDS:
		Attachments.give(part)
	Gear.give_all()
	SkillTree.max_all()
	for id: StringName in Upgrades.IDS:
		var guard := 0
		while prog.level(id) < Upgrades.MAX_LEVEL and guard < 12:
			prog.grant_upgrade(id)
			guard += 1
	var keys: Array[String] = ["accent"]
	for s: StringName in HeroLook.SUIT_ORDER:
		keys.append("suit:%s" % s)
	for i in HeroLook.scheme_count():
		keys.append("scheme:%d" % i)
	for k in keys:
		prog.hero.grant(k)
		var need := HeroLook.item_need(k)
		if need.begins_with("ach:"):
			prog.achievements.done[StringName(need.substr(4))] = true                 # an achievement reward itself (the flight suit): the demo grants the achievement
		elif need != "" and not prog.achievements.cosmetics.has(StringName(need)):
			prog.achievements.cosmetics.append(StringName(need))
	Safehouses.grant_all(prog)
	Crafting.grant_all(prog)
	prog.garage.kind = &"sport"
	prog.garage.levels = {}
	for st: StringName in Garage.STATS:
		prog.garage.levels[st] = Garage.MAX_LEVEL
	for b in CampaignRunner.chapter_count():
		if not prog.bosses_cleared.has(b):
			prog.bosses_cleared.append(b)
	for map: MapScreen in _maps():
		map.reveal_all()
	prog.changed.emit()


# --- the DEMO menu's catalogue and actions ---------------------------------------------------------------------------------------------

## Launch groups, in tab order: [{kind, title, items: [{id, label}]}].
static func catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ch: Array[Dictionary] = []
	for i in CampaignRunner.chapter_count():
		ch.append({"id": i, "label": "%d  %s" % [i + 1, CampaignRunner.chapter_title(i)]})
	out.append({"kind": &"chapter", "title": "CHAPTERS", "items": ch})
	var side: Array[Dictionary] = []
	for id: StringName in SideMissions.ORDER:
		side.append({"id": id, "label": String(SideMissions.def(id).get("title", String(id))).to_upper()})
	out.append({"kind": &"side", "title": "SIDE MISSIONS", "items": side})
	var acts: Array[Dictionary] = []
	for id: StringName in Activities.IDS:
		acts.append({"id": id, "label": String(Activities.NAMES[id])})
	out.append({"kind": &"activity", "title": "ACTIVITIES", "items": acts})
	var sps: Array[Dictionary] = []
	for id: StringName in SetPieces.IDS:
		sps.append({"id": id, "label": String(SetPieces.DEFS[id]["title"])})
	out.append({"kind": &"setpiece", "title": "SET PIECES", "items": sps})
	var bosses: Array[Dictionary] = [{"id": &"contract", "label": "BOSS CONTRACT"}]
	for t: StringName in EnemyTypes.TYPES:
		if bool(EnemyTypes.TYPES[t].get("boss", false)):
			bosses.append({"id": t, "label": String(t).to_upper()})
	out.append({"kind": &"boss", "title": "BOSSES", "items": bosses})
	var ev: Array[Dictionary] = []
	for k: StringName in CityEventsScript.KINDS:
		ev.append({"id": k, "label": String(CityEventsScript.DEF[k]["label"])})
	out.append({"kind": &"event", "title": "EVENTS", "items": ev})
	var cons: Array[Dictionary] = []
	for k: StringName in TestMode.CONTRACTS:
		cons.append({"id": k, "label": ContractTypes.title(k)})
	out.append({"kind": &"contract", "title": "CONTRACTS", "items": cons})
	var ints: Array[Dictionary] = []
	for t: StringName in InteriorData.TYPES:
		ints.append({"id": t, "label": InteriorData.title(t)})
	out.append({"kind": &"interior", "title": "INTERIORS", "items": ints})
	var seq: Array[Dictionary] = []
	for id: StringName in CampaignSteps.DEMO_IDS:
		seq.append({"id": id, "label": String(CampaignSteps.DEMO_TITLES[id])})
	out.append({"kind": &"sequel", "title": "SEQUEL MECHANICS", "items": seq})
	var chs: Array[Dictionary] = []
	for id: StringName in ChaseScripts.IDS:
		chs.append({"id": id, "label": ChaseScripts.title(id)})
	out.append({"kind": &"chase", "title": "VEHICLE CHASES", "items": chs})
	out.append({"kind": &"companion", "title": "COMPANION", "items": [{"id": &"recruit", "label": "RECRUIT VAEL DEFECTOR"}, {"id": &"dismiss", "label": "DISMISS ALLY"}]})
	var sts: Array[Dictionary] = []
	for id: StringName in StealthScripts.IDS:
		sts.append({"id": id, "label": StealthScripts.title(id)})
	out.append({"kind": &"stealth", "title": "STEALTH MISSIONS", "items": sts})
	var hts: Array[Dictionary] = []
	for id: StringName in HeistScripts.IDS:
		for ap: StringName in HeistScripts.APPROACHES:
			hts.append({"id": "%s:%s" % [id, ap], "label": "%s  %s" % [HeistScripts.title(id), HeistScripts.approach_title(ap)]})
	out.append({"kind": &"heist", "title": "HEIST MISSIONS", "items": hts})
	var ars: Array[Dictionary] = []
	for d: StringName in ArenaScripts.DIFFS:
		ars.append({"id": "rush:%s" % d, "label": "BOSS RUSH  %s" % ArenaScripts.diff_title(d)})
	ars.append({"id": "endless:", "label": "ENDLESS ARENA"})
	ars.append({"id": "endless:armoured,swarm,brutal", "label": "ENDLESS ARENA  ALL MODIFIERS"})
	out.append({"kind": &"arena", "title": "BOSS RUSH AND ARENA", "items": ars})
	var shs: Array[Dictionary] = []
	for id: StringName in Safehouses.IDS:
		shs.append({"id": id, "label": "SAFEHOUSE  %s" % Safehouses.title(id)})
	out.append({"kind": &"safehouse", "title": "SAFEHOUSES", "items": shs})
	out.append({"kind": &"crafting", "title": "WORKBENCH", "items": [{"id": &"bench", "label": "OPEN THE WORKBENCH"}, {"id": &"parts", "label": "ADD PARTS AND BLUEPRINTS"},
		{"id": &"kit", "label": "CRAFT AND EQUIP A LEGENDARY KIT"}, {"id": &"drop", "label": "ROLL A MISSION DROP"}]})
	var wps: Array[Dictionary] = []                     # wave 124 (owner: "select all weapons ... like a god mode"): every weapon of the roster, class by class
	for cls: StringName in WeaponDefs.CLASS_NAMES:
		for id: StringName in WeaponDefs.ids_in_class(cls):
			wps.append({"id": id, "label": WeaponDefs.title(id), "cls": WeaponDefs.CLASS_NAMES[cls]})
	var seen := {}
	for w: Dictionary in wps:
		seen[w["id"]] = true
	for id: StringName in WeaponDefs.IDS:
		if not seen.has(id):
			wps.append({"id": id, "label": WeaponDefs.title(id), "cls": "OTHER"})
	out.append({"kind": &"weapon", "title": "WEAPONS  EVERY GUN, TAP TO EQUIP (FULL AMMO)", "items": wps})
	return out


## w128-open: the demo VEHICLES and AIRCRAFT tabs: every ground vehicle kind (cars, bikes, hover craft, boats, tanks) and every aircraft kind (helicopters, planes), by class.
const GROUND_CLASSES: Array[String] = ["car", "bike", "quad", "hover", "boat", "tank"]
const GROUND_TITLES := {"car": "CARS", "bike": "BIKES", "quad": "QUAD", "hover": "HOVER CRAFT", "boat": "BOATS", "tank": "TANKS AND MILITARY"}
const AIR_CLASSES: Array[String] = ["heli", "plane"]
const AIR_TITLES := {"heli": "HELICOPTERS", "plane": "PLANES"}


## [{cls, title, kinds}] for the ground (air = false) or the air (air = true) tab.
static func vehicle_groups(air: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cls: String in (AIR_CLASSES if air else GROUND_CLASSES):
		var kinds: Array[StringName] = []
		for k: Variant in VehicleSpecs.SPECS:
			var sp: Dictionary = VehicleSpecs.SPECS[k]
			if String(sp.get("cls", "car")) == cls and not bool(sp.get("patrol", false)):
				kinds.append(k as StringName)
		if not kinds.is_empty():
			out.append({"cls": cls, "title": (AIR_TITLES if air else GROUND_TITLES)[cls], "kinds": kinds})
	return out


## A demo vehicle of any kind for the hero: ground vehicles and helicopters on free ground next to him (ArmourSites.spawn_beside); a plane (or a helicopter with no room here) waits on the
## runway of EASTFIELD AIRPORT at the south threshold, nose up the runway, and the hero is put beside it. Returns a status line ("" = could not).
static func spawn_any(kind: StringName) -> String:
	if not VehicleSpecs.SPECS.has(kind) or not (Game.player is Player) or not (Game.vehicles is VehicleManager):
		return ""
	var p := Game.player as Player
	if p.vehicle != null:
		(Game.vehicles as VehicleManager).exit_vehicle()      # out of the one he drives first
	var vm0 := Game.vehicles as VehicleManager
	for old: Vehicle in vm0.list.duplicate():                # one demo vehicle at a time: the last one goes (it would fill the live car cap)
		if is_instance_valid(old) and old.has_meta(&"demo_v") and old != p.vehicle:
			old.remove_meta(&"hold")
			old.remove_meta(&"demo_v")
			vm0._release(old)
	vm0._count_fixed()
	var cls := String(VehicleSpecs.SPECS[kind].get("cls", "car"))
	var st := ""
	if cls != "plane":
		st = ArmourSites.spawn_beside(kind)
		if st.begins_with("SPAWNED"):
			_mark_last(kind)
			return st
		if cls != "heli":
			return st
	var vm := Game.vehicles as VehicleManager
	var sp: Dictionary = VehicleSpecs.SPECS[kind]
	var half_len := float(sp["len"]) * 0.5
	var span := float(sp.get("span", sp["wid"]))
	var at := Airport.to_world(Vector3(Airport.RUNWAY_X, 0.0, Airport.RUNWAY_S - half_len - 30.0))
	at.y = TerrainHeight.height_at(at.x, at.z)
	var yaw := Airport.heading_world(0.0)
	for v: Vehicle in vm.list.duplicate():                # the runway threshold is cleared for it (another demo aircraft, a car)
		if is_instance_valid(v) and v.active and Vector2(v.global_position.x - at.x, v.global_position.z - at.z).length() < half_len + 30.0 and v != p.vehicle:
			v.remove_meta(&"hold")
			vm._release(v)
	vm._fixed_n += 1
	var nv := vm.spawn_parked(kind, at, yaw)
	if nv == null:
		vm._count_fixed()
		return ""
	nv.set_meta(&"called", true)
	nv.set_meta(&"hold", true)
	nv.set_meta(&"spawned", true)
	nv.set_meta(&"demo_v", true)
	vm._count_fixed()
	nv.update_lod(0.0)
	var side := Vector3(cos(yaw), 0.0, -sin(yaw)) * (span * 0.5 + 5.0) - nv.forward() * (half_len * 0.3)
	var hp := at + side
	p.teleport_to(Vector3(hp.x, TerrainHeight.height_at(hp.x, hp.z) + 0.4, hp.z))
	var d := at - hp
	p.yaw = atan2(-d.x, -d.z)
	if p.camera_rig != null:
		p.camera_rig.reset_view(p.yaw, -0.1)
	Game.say("%s ON THE RUNWAY" % VehicleSpecs.name_of(kind), 1.8)
	return "SPAWNED  %s  ON THE RUNWAY" % VehicleSpecs.name_of(kind)


static func _mark_last(kind: StringName) -> void:
	var vm := Game.vehicles as VehicleManager
	for i in range(vm.list.size() - 1, -1, -1):
		var v: Vehicle = vm.list[i]
		if is_instance_valid(v) and v.kind == kind and v.has_meta(&"called"):
			v.set_meta(&"spawned", true)                  # ENTER prefers it over traffic in reach (VehicleManager.reach_car)
			v.set_meta(&"demo_v", true)
			return


## Equips any weapon of the roster at once (unlocked first, ammo filled).
static func equip_weapon(id: StringName) -> String:
	var p := Game.player as Player
	if p == null or p.weapon == null or not WeaponDefs.DEFS.has(id):
		return ""
	var prog := Game.progress as Progress
	if not WeaponDefs.is_unlocked(id):
		var was := CrateReveal.enabled
		CrateReveal.enabled = false
		if prog != null:
			prog.grant_weapon(id)
		else:
			WeaponDefs.unlock(id)
		CrateReveal.enabled = was
		CrateReveal.clear()
	if p.weapon.current != id:
		p.weapon.switch_to(id, true)
	TestMode.fill_ammo()
	return "EQUIPPED  %s" % WeaponDefs.title(id) if p.weapon.current == id else ""


static func max_money() -> String:
	var prog := Game.progress as Progress
	if prog == null:
		return ""
	prog.credits = CREDITS
	prog.changed.emit()
	return "CREDITS  %d" % CREDITS


static func money_full() -> bool:
	var prog := Game.progress as Progress
	return prog != null and prog.credits >= CREDITS


static func unlock_all() -> String:
	var prog := Game.progress as Progress
	if prog == null:
		return ""
	_grant_all(prog)
	return "EVERYTHING UNLOCKED"


static func all_unlocked() -> bool:
	for id: StringName in WeaponDefs.IDS:
		if not WeaponDefs.is_unlocked(id):
			return false
	return true


## Runs one catalogue entry; returns a status line ("" when it could not run). The game must be in play (the menu closes first).
static func launch(kind: StringName, id: Variant) -> String:
	if not active or not is_instance_valid(Game.player):
		return ""
	match kind:
		&"chapter": return start_chapter(int(id))
		&"side": return start_side(StringName(id))
		&"activity": return start_activity(StringName(id))
		&"setpiece": return start_set_piece(StringName(id))
		&"sequel": return start_sequel(StringName(id))
		&"chase": return start_chase(StringName(id))
		&"companion": return start_companion(StringName(id))
		&"stealth": return start_stealth(StringName(id))
		&"heist": return start_heist(str(id))
		&"arena": return start_arena(str(id))
		&"safehouse": return start_safehouse(StringName(id))
		&"crafting": return start_crafting(StringName(id))
		&"weapon": return equip_weapon(StringName(id))
		&"boss":
			_prepare()
			return TestMode.start_contract(&"boss") if StringName(id) == &"contract" else TestMode.spawn_enemy(StringName(id))
		&"event": return start_event(StringName(id))
		&"contract":
			_prepare()
			return TestMode.start_contract(StringName(id))
		&"interior":
			_prepare(false)
			return InteriorTestActions.enter(StringName(id))
	return ""


## Stops what runs so a new launch starts clean: the interior (optional), the activity, the side mission, the contract and the campaign step.
static func _prepare(leave_interior := true, leave_car := false) -> void:
	var ig := InteriorGameplay.instance
	if leave_interior and ig != null and ig.active:
		ig.leave(true)
	var p := Game.player as Player
	if leave_car and p != null and is_instance_valid(p.vehicle):          # wave 124: a chase leaves the hero at the wheel and the next stealth entry refused to start (only stealth asks: leaving the car in every prepare broke the escort/duel chase starts, test_chase_set_pieces)
		var vm := p.vehicle.get(&"manager") as VehicleManager
		if vm != null:
			vm.exit_vehicle()
	var acts := _activities()
	if acts != null and acts.active != &"":
		acts.stop()
	var m := Game.missions as Missions
	if m == null:
		return
	if m.sides != null and m.sides.active:
		m.sides.abort("DEMO")
	if m.contracts != null and bool(m.contracts.is_active()):
		m.contracts.abandon()
	if m.heists != null and m.heists.is_running():
		m.heists.abort("DEMO")
	if m.campaign != null and m.campaign.is_running():
		m.campaign.abort()
	if m.chases != null and m.chases.is_running():
		m.chases.abort("DEMO")
	if m.stealth != null and m.stealth.is_running():
		m.stealth.abort("DEMO")
	if m.arena != null and m.arena.is_running():
		m.arena.abort("DEMO")


static func _stop_everything() -> void:
	if Game.progress == null or not is_instance_valid(Game.world):
		return
	_prepare()
	if is_instance_valid(Game.enemies):
		(Game.enemies as EnemyManager).clear()
	Game.heat = 0.0


static func start_chapter(index: int) -> String:
	var m := Game.missions as Missions
	index = clampi(index, 0, CampaignRunner.chapter_count() - 1)
	if m == null or m.campaign == null:
		return ""
	_prepare()
	TestMode.jump_to_chapter(index)
	return "CHAPTER %d" % (index + 1) if m.campaign.start_chapter(index, 0, true) else ""


static func start_side(id: StringName) -> String:
	var m := Game.missions as Missions
	if m == null or m.sides == null:
		return ""
	_prepare()
	return "SIDE MISSION  %s" % String(SideMissions.def(id).get("title", String(id))) if m.sides.start(id) else ""


## One of the sequel mechanics (rift hold, heist, convoy intercept) as a one-step sandbox chapter.
static func start_sequel(id: StringName) -> String:
	var m := Game.missions as Missions
	if m == null or m.campaign == null or not CampaignSteps.DEMO_IDS.has(id):
		return ""
	_prepare()
	return "SEQUEL  %s" % String(CampaignSteps.DEMO_TITLES[id]) if m.campaign.start_demo(id) else ""


## One of the six vehicle chase set pieces (ChaseScripts.IDS), started where the player stands.
static func start_chase(id: StringName) -> String:
	var m := Game.missions as Missions
	if m == null or m.chases == null or not ChaseScripts.DEFS.has(id):
		return ""
	_prepare()
	return "CHASE  %s" % ChaseScripts.title(id) if m.chases.start(id) else ""


## One of the four stealth missions (StealthScripts.IDS): enters the nearest door of its interior (or a test room) and begins.
static func start_stealth(id: StringName) -> String:
	var m := Game.missions as Missions
	if m == null or m.stealth == null or not StealthScripts.DEFS.has(id):
		return ""
	_prepare(true, true)                                     # wave 124: out of the car first (a chase leaves him at the wheel)
	if is_instance_valid(Game.enemies):
		(Game.enemies as EnemyManager).clear()          # hunters from an earlier alarm would follow through the door and spoil the run
	Game.heat = 0.0
	return "STEALTH  %s" % StealthScripts.title(id) if m.stealth.start(id) else ""


## One heist and approach ("vault:quantum"; no colon = stealth), started where the player stands. The companion joins for the run.
static func start_heist(key: String) -> String:
	var m := Game.missions as Missions
	var parts := key.split(":")
	var hid := StringName(parts[0])
	var ap := StringName(parts[1]) if parts.size() > 1 else &"stealth"
	if m == null or m.heists == null or not HeistScripts.DEFS.has(hid):
		return ""
	_prepare()
	if is_instance_valid(Game.enemies):
		(Game.enemies as EnemyManager).clear()
	Game.heat = 0.0
	return "HEIST  %s  %s" % [HeistScripts.title(hid), HeistScripts.approach_title(ap)] if m.heists.start(hid, ap, true) else ""


## A boss rush ("rush:hard") or an endless arena ("endless:armoured,swarm"; empty = no modifiers), started where the player stands.
## A safehouse: moves the hero to its door and opens its screen (the house is owned in the demo already).
static func start_safehouse(id: StringName) -> String:
	var prog := Game.progress as Progress
	if prog == null or not Safehouses.DEFS.has(id) or not Safehouses.is_owned(prog, id):
		return ""
	_prepare()
	Safehouses.sel = id
	Safehouses.travel(prog, id)
	var hud := _hud()
	if hud == null:
		return ""
	Game.state = &"paused"
	return "SAFEHOUSE  %s" % Safehouses.title(id) if hud.press_button(&"sh_open") else ""


## The workbench entries: open the bench, refill parts and blueprints, craft and equip one legendary item per perk, or roll a contract drop.
static func start_crafting(what: StringName) -> String:
	var prog := Game.progress as Progress
	if prog == null:
		return ""
	match what:
		&"bench":
			_prepare()
			var hud := _hud()
			if hud == null:
				return ""
			Game.state = &"paused"
			return "WORKBENCH" if hud.press_button(&"cr_open") else ""
		&"parts":
			Crafting.grant_all(prog)
			return "PARTS AND BLUEPRINTS  ADDED"
		&"kit":
			var w := WeaponDefs.last_used
			var made := 0
			for bp: StringName in [&"mod_singularity", StringName("var_%s" % w)]:
				if Crafting.knows(bp):
					var it := Crafting.make_item(bp, 3, int(Time.get_ticks_usec()) & 0x7fffffff)
					Crafting.add_item(it)
					Crafting.equip(prog, int(it["uid"]), w)
					made += 1
			return "LEGENDARY KIT  %d EQUIPPED" % made if made > 0 else ""
		&"drop":
			var d := Crafting.award(&"contract")
			return Crafting.drop_text(d) if not Crafting.drop_text(d).is_empty() else "NO DROP THIS TIME"
	return ""


static func _hud() -> Hud:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var n := tree.root.find_children("*", "Hud", true, false)
	return n[0] as Hud if not n.is_empty() else null


static func start_arena(key: String) -> String:
	var m := Game.missions as Missions
	var parts := key.split(":")
	var mode := StringName(parts[0])
	if m == null or m.arena == null or not (mode == &"rush" or mode == &"endless"):
		return ""
	var diff: StringName = StringName(parts[1]) if mode == &"rush" and parts.size() > 1 else &"normal"
	var mods: Array = []
	if mode == &"endless" and parts.size() > 1 and parts[1] != "":
		for md in parts[1].split(","):
			mods.append(StringName(md))
	_prepare()
	Game.heat = 0.0
	return "ARENA  %s" % String(mode).to_upper() if m.arena.start(mode, diff, mods) else ""


## Index of a set piece's first step inside its chapter's spliced step list (-1 when it has none).
static func set_piece_step(id: StringName) -> int:
	var m := Game.missions as Missions
	if m == null or m.campaign == null or not SetPieces.DEFS.has(id):
		return -1
	var ch := int(SetPieces.DEFS[id]["chapter"])
	var steps := SetPieces.splice(CampaignSteps.normalize_chapter(m.campaign.chapter_data(ch), ch), ch)
	for i in steps.size():
		if StringName(str(steps[i].get("set_piece", ""))) == id:
			return i
	return -1


static func start_set_piece(id: StringName) -> String:
	var m := Game.missions as Missions
	var at := set_piece_step(id)
	if m == null or at < 0:
		return ""
	var ch := int(SetPieces.DEFS[id]["chapter"])
	_prepare()
	TestMode.jump_to_chapter(ch)
	return "SET PIECE  %s" % String(SetPieces.DEFS[id]["title"]) if m.campaign.start_chapter(ch, at, true) else ""


## Teleports to the activity's entry marker and starts it (the drift course without a car too).
static func start_activity(id: StringName) -> String:
	var acts := _activities()
	var p := Game.player as Player
	if acts == null or p == null or not Activities.entries().has(id):
		return ""
	_prepare()
	var e: Vector3 = Activities.entries()[id]
	p.teleport_to(PlayerUtil.safe_spot(Vector3(e.x, 0.0, e.z), Game.world if is_instance_valid(Game.world) else null, p.get_world_3d().direct_space_state) + Vector3(0.0, 0.1, 0.0))
	return "ACTIVITY  %s" % String(Activities.NAMES[id]) if acts.start(id, true) else ""


## Spawns a city event of `kind` near the player (running events are cleared first so the cap and the cooldown never refuse).
static func start_event(kind: StringName) -> String:
	var ev := Game.get_tree().get_first_node_in_group(&"city_events")
	var p := Game.player as Player
	if ev == null or p == null:
		return ""
	ev.call(&"reset")
	var e: Dictionary = ev.call(&"spawn_near", p.global_position, kind)
	return "EVENT  %s" % String(kind).to_upper() if not e.is_empty() else ""


## RECRUIT puts the Vael defector next to the hero (it stays until DISMISS, a new run or the title); DISMISS sends it away.
static func start_companion(id: StringName) -> String:
	var c := Companion.current
	if c == null:
		return ""
	if id == &"dismiss":
		c.dismiss()
		return "ALLY DISMISSED"
	if c.active:
		c.manual = true
		return "ALLY  ALREADY HERE"
	return "ALLY  VAEL DEFECTOR" if c.recruit("demo") else ""


static func set_difficulty(mode: int) -> String:
	Difficulty.set_mode(mode)
	return "DIFFICULTY  %s" % Difficulty.mode_name()


static func reveal_map() -> String:
	var maps := _maps()
	for map in maps:
		map.reveal_all()
	return "MAP REVEALED" if not maps.is_empty() else ""
