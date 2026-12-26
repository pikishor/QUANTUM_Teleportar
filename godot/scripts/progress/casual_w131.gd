class_name CasualW131
extends RefCounted
## CASUAL PLAY AND HERO MODE (wave 131, agent w131-casual; docs/PLAN_116_150.md line 131). Pure static rules plus small hooks:
##   HERO MODE   one switch the player sets from the title and from the pause menu (the first cards of their EXTRAS pages, Hud press id `hero_mode`), saved in the settings (UiSettings.hero_mode).
##               On: every weapon and look is open (WeaponDefs.hero_mode, HeroLook.hero_mode), the hero is strong (HERO row over HeroPower: takes a quarter of the damage, hits twice as hard,
##               near-free energy and short cooldowns), the blast ultimate is unlocked (BlastOps reads WeaponDefs.hero_mode) and his own blasts never hurt him (BlastTable).
##               Off: everything as before. A test that sets WeaponDefs.hero_mode directly keeps its old numbers: only the switch (`hero`) changes HeroPower.
##   SAVE ANYWHERE  Progress.roam_pos: where the hero stood on foot in the open world when the game paused (a phone call, the home key, PAUSE) is saved with the game; CONTINUE puts him
##               back there when no chapter checkpoint owns the start (place_after_continue).
## W131_OLD=1: the old behaviour of every part (no hero card, no roam position).

const OLD_ENV := "W131_OLD"
## HeroPower keys that HERO MODE overrides (min / max against the difficulty row: never weaker than the row).
const HERO_MIN := {"taken": 0.25, "energy_cost": 0.05, "cooldown": 0.25, "snake_cost": 0.1}
const HERO_MAX := {"dmg": 2.0, "regen": 4.0, "energy_regen": 4.0, "sprint": 1.35, "jump": 1.4, "tp_range": 2.5, "tp_hops": 4.0, "snake_regen": 45.0, "air_jumps": 2.0, "fly_free": 1.0}

static var old := OS.get_environment(OLD_ENV) == "1"
static var hero := false                 ## the player's HERO MODE switch (published from the settings)


static func hero_on() -> bool:
	return hero and not old


## Turns HERO MODE on or off for the running game: the weapon / look flags follow. `say` shows a line.
static func set_hero(on: bool, say := false) -> void:
	if old:
		return
	var was := hero
	hero = on
	if on or was:                        # only the switch's own changes move the shared flags (a test or a tool that set them itself keeps them)
		WeaponDefs.hero_mode = on
		HeroLook.hero_mode = on
	if say:
		Game.say("HERO MODE ON  ALL WEAPONS, STRONG HERO" if on else "HERO MODE OFF", 2.2)


## HeroPower.f's hook: the HERO row over the difficulty row while the switch is on.
static func power(key: String, v: float) -> float:
	if not hero_on():
		return v
	if HERO_MIN.has(key):
		return minf(v, float(HERO_MIN[key]))
	if HERO_MAX.has(key):
		return maxf(v, float(HERO_MAX[key]))
	return v


static func label() -> String:
	return "HERO MODE  ON" if hero_on() else "HERO MODE  OFF"


# --- save anywhere ------------------------------------------------------------------------------------------------------

## Where the hero stands now when that is a place to come back to: on foot, in the open world (not driving, not flying, not inside a building). Vector3.ZERO = nowhere to save.
static func roam_spot() -> Vector3:
	if old or not is_instance_valid(Game.player):
		return Vector3.ZERO
	var p := Game.player as Node3D
	if p.get("vehicle") != null or InteriorGameplay.active or p.get("_dead") == true:
		return Vector3.ZERO
	var sn: Variant = p.get("snake")
	if sn is SnakeTraversal and (sn as SnakeTraversal).mode != SnakeTraversal.Mode.NONE:          # swinging, zipping, climbing or flying: not a place to stand
		return Vector3.ZERO
	return p.global_position


## CONTINUE: put the hero back where the game was left (Progress.continue_game calls it once the chapter run is set up). Only when no checkpoint placed him.
static func place_after_continue(prog: Progress) -> void:
	if old or prog == null or prog.roam_pos == Vector3.ZERO or not prog.checkpoint.is_empty() or not is_instance_valid(Game.player):
		return
	var p := Game.player
	if p.has_method(&"teleport_to"):
		p.call(&"teleport_to", prog.roam_pos + Vector3(0.0, 0.3, 0.0))
		Game.say("BACK WHERE YOU LEFT OFF", 2.0)


# --- ACTIVITIES from anywhere ----------------------------------------------------------------------------------------
## The pause menu's EXTRAS > ACTIVITIES page (Hud.more_items shows these cards while `acts_page` is on): a tap takes the hero to the activity, in a car where it needs one, and starts it.
## Each pays as it always did (Activities: range per hit, rooftop run and drift on finish, arena per wave plus the clear bonus; RoamRuns: race pay, stunt landing).
## Ids are the HUD button ids. Rows: [id, label, icon, caption].
const ACTS: Array = [
	[&"act_range", "TARGET RANGE", &"weapon", "Shoot pop-ups  3 per hit"],
	[&"act_arena", "RAMPAGE ARENA", &"hero", "Waves  40 each + 100"],
	[&"act_parkour", "ROOFTOP RUN", &"missions", "Roof rings  pays 150"],
	[&"act_drift", "DRIFT COURSE", &"play", "Car gates  pays 200"],
	[&"act_race", "STREET RACE", &"map", "Nearest race  pays 360+"],
	[&"act_stunt", "STUNT JUMP", &"plus", "Ramp in a car  bonus"],
]
const RACE_CAR := &"sport"
static var acts_page := false             ## the EXTRAS page shows the activity cards
static var last_started: StringName = &""  ## the last activity a card started (tests)


static func act_items() -> Array:
	var out: Array = []
	for r: Array in ACTS:
		out.append([r[0], r[1]])
	if grounds_card():
		out.append([GROUNDS_ROW[0], GROUNDS_ROW[1]])
	return out


## w131-critic: the TEST GROUNDS card (the grounds were reachable only from the DEMO menu or by a QUANTUM PAD 2.6 km out at sea that an ordinary game never finds). W131C_OLD=1: no card.
const GROUNDS_ROW: Array = [&"act_testarea", "TEST GROUNDS", &"demo", "Range, track, air, spawn"]
static var critic_old := OS.get_environment("W131C_OLD") == "1"


static func grounds_card() -> bool:
	return not critic_old and TestAreaData.on and is_instance_valid(TestArea.instance)


static func act_meta(id: StringName) -> Array:
	if id == &"acts_open":
		return [&"missions", "Races, stunts, rampage"]
	if id == &"hero_mode":
		return [&"hero", "All weapons, strong hero"]
	for r: Array in ACTS:
		if r[0] == id:
			return [r[2], r[3]]
	if id == GROUNDS_ROW[0]:
		return [GROUNDS_ROW[2], GROUNDS_ROW[3]]
	return [&"more", ""]


## A card of the page was tapped (the game is already back in play). True when the activity started (or, for a race / stunt, the hero sits in a car at its start).
static func start_activity(id: StringName) -> bool:
	var p := Game.player as Node3D
	if old or not is_instance_valid(p):
		return false
	var tree := p.get_tree()
	var acts := tree.get_first_node_in_group(&"activities") as Activities
	var vm := Game.vehicles as VehicleManager
	_leave_vehicle()
	if acts != null and acts.active != &"":
		acts.stop()
	var ok := false
	match id:
		&"act_range", &"act_arena", &"act_parkour":
			var aid: StringName = {&"act_range": Activities.RANGE, &"act_arena": Activities.ARENA, &"act_parkour": Activities.PARKOUR}[id]
			if acts != null:
				var at: Vector3 = Activities.entries()[aid]
				p.call(&"teleport_to", at + Vector3(0.0, 0.5, 0.0))
				ok = acts.start(aid)
				if ok and id == &"act_range" and not critic_old:            # w131-critic: face the pop-up targets (they float north of the marker; he kept his old heading, often with them behind him)
					var lo := INF
					var hi := -INF
					for k in Activities.TARGETS:                            # the middle of the fan of targets as he sees it
						var d := Activities.target_pos(k) - p.global_position
						var b := atan2(d.x, -d.z)
						lo = minf(lo, b)
						hi = maxf(hi, b)
					var mid := (lo + hi) * 0.5
					_face(p, p.global_position + Vector3(sin(mid), 0.0, -cos(mid)) * 10.0)
		&"act_drift":
			if acts != null and vm != null:
				var at: Vector3 = Activities.entries()[Activities.DRIFT]
				var g: Array[Vector3] = Activities.drift_gates()
				var yaw := _yaw_to(at, g[0] if not g.is_empty() else at + Vector3.FORWARD)
				ok = _seat(vm, at, yaw) and acts.start(Activities.DRIFT)
		&"act_race":
			var r := _nearest(RoamData.races(), "start", p.global_position)
			if not r.is_empty() and vm != null:
				ok = _seat(vm, r["start"], float(r["heading"]))
				if ok:
					Game.say("%s  DRIVE OFF TO START" % String(r["name"]), 2.4)
		&"act_testarea":                                               # w131-critic: the TEST GROUNDS from an ordinary game
			ok = grounds_card() and TestArea.go_there() != ""
		&"act_stunt":
			var st := _nearest(RoamData.stunts(), "pos", p.global_position)
			if not st.is_empty() and vm != null:
				var dir: Vector3 = st["dir"]
				ok = _seat(vm, (st["pos"] as Vector3) - dir * 90.0, float(st["yaw"]))
				if ok:
					Game.say("%s  FLOOR IT AT THE RAMP" % String(st["name"]), 2.4)
	if ok:
		last_started = id
	else:
		Game.say("CANNOT START THAT HERE", 1.6)
	return ok


static func _leave_vehicle() -> void:
	var p := Game.player
	var vm := Game.vehicles as VehicleManager
	if is_instance_valid(p) and p.get(&"vehicle") != null and vm != null:
		vm.exit_vehicle()


## A fresh sports car at `pos` facing `yaw` with the hero at the wheel.
static func _seat(vm: VehicleManager, pos: Vector3, yaw: float) -> bool:
	var p := Game.player as Node3D
	if vm.list.size() >= vm.cap():
		vm._release_farthest(pos)                                      # the car farthest from the start goes back to the pool
	p.call(&"teleport_to", pos + Vector3(0.0, 0.5, 0.0))
	var car := vm.spawn_parked(RACE_CAR, pos, yaw)
	if car == null:
		return false
	vm.enter(car)
	return p.get(&"vehicle") == car


## w131-critic: turns the hero and his camera to look at `at`.
static func _face(p: Node3D, at: Vector3) -> void:
	var yaw := _yaw_to(p.global_position, at)
	p.set(&"yaw", yaw)
	var rig: Variant = p.get(&"camera_rig")
	if rig is Object and (rig as Object).has_method(&"reset_view"):
		(rig as Object).call(&"reset_view", yaw, -0.02)


static func _yaw_to(a: Vector3, b: Vector3) -> float:
	var d := b - a
	return atan2(-d.x, -d.z)


static func _nearest(rows: Array[Dictionary], key: String, from: Vector3) -> Dictionary:
	var best := {}
	var bd := INF
	for r in rows:
		var d := (r[key] as Vector3).distance_to(from)
		if d < bd:
			bd = d
			best = r
	return best
