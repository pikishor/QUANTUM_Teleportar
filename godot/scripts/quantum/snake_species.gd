class_name SnakeSpecies
extends Node
## w149-freedom (owner: "different types for different kind of weapons and web just based on snakes and types"): THE CHOSEN SNAKE TYPE DRIVES EVERYTHING THE SNAKES DO.
## SnakeBlasts.species (the eight types, SnakeBlasts.ROWS) is the one choice; this node gives it its BITE (what a type does to whoever it touches) and its ROUNDS, and SnakeWebs its web.
##   touch(en, power, src)   the bite, used by SNAKE NET, TRAP, WEB SHOT, LASH, SHIELD, GUARD, PULL, the swing and zip lines and the snake rounds:
##     BLAZE burns            FROST freezes in place        SHOCK stuns and chains to two more        ACID breaks shields, eats armour (the foe takes 35 % more) and corrodes
##     SWARM hatches biters   GRAVITY drags foes together   VENOM poisons in stacks, spreads on death  VOID takes the gun, erases the weak (under 30 % health), tears the strong
##   touch_car(v, power)     the same on a vehicle
##   SNAKE ROUNDS            the bullets of the gun in hand carry the type once the player has CHOSEN one: own trail and hit colour, and a bite whose form follows the kind of gun:
##     STITCH (fast guns: small bites, often), FANG (heavy single shots: one big bite), SPRAY (shotguns: a bite and its splash), WEB (launchers: a web where it lands), CLAW (melee)
##     Balance: a bite costs SNAKE ENERGY and has its own gap (FORMS), and rounds go plain under RESERVE energy so a fight never eats the swing.
## Counters (tests wait on these): touches[id], by_src[src], rounds, round_bites, erased, hatched, dragged, chained, spread, softened. OFF switch for fail-first runs: W149S_OLD=1.

const FORMS := {                                      ## form of the rounds: [power of the bite, seconds between bites, base energy]
	&"stitch": [0.55, 0.55, 1.5], &"fang": [1.6, 0.9, 5.0], &"spray": [1.0, 0.8, 3.0], &"web": [1.0, 1.4, 6.0], &"claw": [1.0, 0.7, 2.0]}
const RESERVE := 30.0
const SOFT_K := 1.35                                  ## a foe with eaten armour takes this much more from the hero's guns
const SOFT_TIME := 6.0
const VENOM_MAX := 5
const HATCH_MAX := 6
const SAVE := "user://snake_type.cfg"
## How the motes of a type move (trail, web, bite): [speed, life, gravity, size]: embers rise, frost hangs, sparks snap, acid drips, void falls inward (still).
const MOTES := {&"sp_fire": [2.0, 0.55, -4.0, 1.2], &"sp_frost": [0.8, 0.9, 0.6, 1.5], &"sp_shock": [9.0, 0.16, 0.0, 0.7], &"sp_acid": [1.6, 0.6, 11.0, 1.3],
	&"sp_swarm": [4.0, 0.45, 3.0, 0.8], &"sp_gravity": [1.0, 0.7, -1.0, 1.6], &"sp_venom": [1.4, 0.8, 5.0, 1.0], &"sp_void": [0.3, 0.8, 0.0, 2.0]}

static var instance: SnakeSpecies
static var on := OS.get_environment("W149S_OLD") != "1"
static var forced_rounds := -1                        ## demo CAPABILITIES: 0 off, 1 on, -1 = on once a type was chosen

var war: SnakeWar
var p: Player
var webs: SnakeWebs
var chosen := false                                   ## the player picked a type (loads the rounds; saved with the profile)
var touches: Dictionary = {}
var by_src: Dictionary = {}
var rounds := 0
var round_bites := 0
var erased := 0
var hatched := 0
var dragged := 0
var chained := 0
var spread := 0
var softened := 0
var last_touch: Dictionary = {}
var last_round: Dictionary = {}
var _dots: Dictionary = {}                            ## "kind:instance id" -> {node, kind, dps, left, acc, stacks, pos}
var _soft: Dictionary = {}                            ## instance id -> {node, left}
var _biters := 0
var _round_t := 0.0
var _trail_t := 0.0
var _world_t := 0.0
var _line_t := 0.0
var _line_cd: Dictionary = {}
var _anchor_seen: Variant = null


static func attach(w: SnakeWar) -> SnakeSpecies:
	if not on:
		return null
	var s := SnakeSpecies.new()
	s.name = "SnakeSpecies"
	s.war = w
	w.add_child(s)
	return s


func _ready() -> void:
	instance = self
	p = war.p
	process_physics_priority = 8
	webs = SnakeWebs.new()
	webs.name = "SnakeWebs"
	webs.sp = self
	add_child(webs)
	Game.new_game.connect(reset)
	Game.respawn.connect(reset)
	load_choice()


func _exit_tree() -> void:
	if instance == self:
		instance = null


func reset() -> void:
	_dots.clear()
	_soft.clear()
	_line_cd.clear()
	_biters = 0
	_round_t = 0.0
	if webs != null:
		webs.clear()


# --- which type -------------------------------------------------------------------------------------------------------------------------

static func live() -> bool:
	return on and is_instance_valid(instance) and is_instance_valid(SnakeBlasts.instance)


static func current() -> StringName:
	return SnakeBlasts.instance.species if is_instance_valid(SnakeBlasts.instance) else &"sp_fire"


static func color() -> Color:
	return SnakeBlasts.color_of(current())


static func pattern_of(id: StringName) -> int:
	return int(SnakeBlasts.row(id).get("pattern", 0))


static func pattern() -> int:
	return pattern_of(current())


static func short_name(id: StringName = &"") -> String:
	return String(SnakeBlasts.row(id if id != &"" else current()).get("short", ""))


## The colour / skin of a snake body of a verb: the type's, or `old` without the system.
static func tint(old: Color) -> Color:
	return color() if live() else old


static func skin() -> int:
	return pattern() if live() else 0


## The player chose a type (a swipe, the ring, the demo page): it loads the rounds and is kept with the profile.
func choose(id: StringName) -> void:
	var first := not chosen
	chosen = true
	var cf := ConfigFile.new()
	cf.set_value("snake", "type", String(id))
	if ProfileFiles.writable():
		cf.save(ProfileFiles.path(SAVE))
	if first and Game.is_playing():
		Game.say("%s ROUNDS LOADED  WEBS, LASH AND SHIELD TURN %s TOO" % [short_name(id), short_name(id)], 2.4)


func load_choice() -> void:
	chosen = false
	var cf := ConfigFile.new()
	if cf.load(ProfileFiles.path(SAVE)) != OK:
		return
	var id := StringName(str(cf.get_value("snake", "type", "")))
	if SnakeBlasts.ROWS.has(id) and is_instance_valid(SnakeBlasts.instance):
		SnakeBlasts.instance.species = id
		chosen = true


## ProfileFiles.reload_all / wipe_side: the type of the profile that is live now (the demo has its own).
static func reload_profile() -> void:
	if not is_instance_valid(instance):
		return
	if is_instance_valid(SnakeBlasts.instance):
		SnakeBlasts.instance.species = &"sp_fire"
	instance.load_choice()


# --- the bite -----------------------------------------------------------------------------------------------------------------------------

func _count(id: StringName, src: StringName) -> void:
	touches[id] = int(touches.get(id, 0)) + 1
	by_src[src] = int(by_src.get(src, 0)) + 1


func _hurt(en: Node3D, amount: float, marker := false) -> void:
	if not is_instance_valid(en) or bool(en.get(&"dead")) or amount <= 0.0:
		return
	var d := TestMode.damage(amount * war.dmg_mult())
	en.call(&"damage", d)
	BlastCredit.dealt(en, d, Vector3.INF, marker)


## The type's motes at a point (pooled FX bursts: no node, no material of its own).
static func motes(id: StringName, at: Vector3, n := 6, k := 1.0) -> void:
	var m: Array = MOTES.get(id, MOTES[&"sp_fire"])
	FX.burst(at, SnakeBlasts.color_of(id), n, float(m[0]) * k, float(m[1]), float(m[2]), float(m[3]) * k)


## What the type does to an enemy. `power` 0.3 (a round) .. 1.6 (a heavy bite). False when nothing was there to bite.
func touch(en: Node3D, power := 1.0, src: StringName = &"web", id: StringName = &"") -> bool:
	if not SnakeAim.is_live_enemy(en):
		return false
	if id == &"":
		id = current()
	_count(id, src)
	last_touch = {"id": id, "src": src, "power": power, "node": en}
	var c := SnakeAim.center_of(en)
	var boss := SnakeAim.is_boss(en)
	var big := boss or SnakeAim.heavy(en)
	motes(id, c, 4 + int(4.0 * power))
	if power >= 0.8 and webs != null and src != &"web_enemy":
		webs.stick_mark(en, id, 1.1 + power)
	match id:
		&"sp_fire":
			var ops := BlastOps.shared(p.get_tree())
			if ops != null:
				ops.burn(en, 16.0 * power * war.dmg_mult(), 2.5 + 1.5 * power, true)
		&"sp_frost":
			if not boss and en.has_method(&"disable"):
				en.call(&"disable", (0.5 + 1.7 * power) * (0.5 if big else 1.0))
			_hurt(en, 8.0 * power)
		&"sp_shock":
			if not boss and en.has_method(&"disable"):
				en.call(&"disable", 0.5 * power)
			_hurt(en, 14.0 * power)
			_arc_from(en, c, power)
		&"sp_acid":
			if en.has_method(&"break_shield"):
				en.call(&"break_shield")
			_soften(en)
			_dot(en, &"acid", 14.0 * power, 4.0, id)
		&"sp_swarm":
			_hurt(en, 6.0 * power)
			hatch(c, 1 + (1 if power >= 1.0 else 0), en)
		&"sp_gravity":
			_hurt(en, 12.0 * power)
			drag_in(c, 4.0 + 3.0 * power, 2 + (1 if power >= 1.0 else 0), en)
		&"sp_venom":
			_dot(en, &"venom", 6.0, 6.0, id, 1 if power < 1.5 else 2)
			if en.has_method(&"stagger"):
				en.call(&"stagger", 0.8 * power)
		&"sp_void":
			var mx := maxf(float(en.get(&"max_hp")) if en.get(&"max_hp") != null else 100.0, 1.0)
			var hp := float(en.get(&"hp")) if en.get(&"hp") != null else mx
			if not big and hp / mx < 0.3 and power >= 0.5:
				erased += 1
				_hurt(en, hp + 5.0, true)
				FX.burst(c, Color(0.6, 0.7, 1.0), 16, -6.0, 0.4, 0.0, 1.4)
				Sfx.play_at(&"sn_void_burst", c, -5.0)
			else:
				_hurt(en, minf(mx * 0.07, 45.0) * power)
				war.holds.disarm(en, 1.2 + 1.2 * power)
	return true


func touch_car(v: Node3D, power := 1.0, id: StringName = &"", src: StringName = &"web") -> bool:
	if v == null or not is_instance_valid(v) or PlayerWeapon._is_dead(v) or v == p.vehicle or not v.has_method(&"damage"):
		return false
	if id == &"":
		id = current()
	_count(id, src)
	last_touch = {"id": id, "src": src, "power": power, "node": v}
	var ops := BlastOps.shared(p.get_tree())
	var hit := 20.0
	match id:
		&"sp_fire": hit = 55.0
		&"sp_acid": hit = 130.0
		&"sp_void": hit = 80.0
		&"sp_shock":
			hit = 35.0
			if ops != null:
				ops.status_vehicle(v, {"status": {"kind": &"emp", "time": 2.0 * power}}, 0.0)
	if ops != null and id in [&"sp_frost", &"sp_gravity", &"sp_swarm", &"sp_venom"]:
		ops.status_vehicle(v, {"status": {"kind": &"freeze" if id == &"sp_frost" else &"emp", "time": 2.6 * power}}, 0.0)
	v.call(&"damage", hit * power * war.dmg_mult())
	motes(id, v.global_position + Vector3(0.0, 1.0, 0.0), 8)
	if id == &"sp_swarm":
		hatch(v.global_position + Vector3(0.0, 0.8, 0.0), 1, null)
	elif id == &"sp_gravity":
		drag_in(v.global_position + Vector3(0.0, 0.9, 0.0), 6.0, 3, null)
	return true


func _arc_from(en: Node3D, c: Vector3, power: float) -> void:
	var n := 0
	for o: Node3D in Gear.living_enemies(p.get_tree()):
		if n >= 2:
			break
		if o == en or o.get(&"friendly") == true:
			continue
		var oc := SnakeAim.center_of(o)
		if oc.distance_to(c) > 7.0:
			continue
		n += 1
		chained += 1
		_hurt(o, 16.0 * power)
		if o.has_method(&"stagger"):
			o.call(&"stagger", 0.8)
		if FX.qvfx != null:
			FX.qvfx.bolt(c, oc, SnakeBlasts.color_of(&"sp_shock"))


func _soften(en: Node3D) -> void:
	var key := en.get_instance_id()
	if not _soft.has(key):
		softened += 1
	_soft[key] = {"node": en, "left": SOFT_TIME}


## The damage factor of the hero's guns on `target` (PlayerWeapon._hit_target): the acid ate its armour.
static func soft(target: Node) -> float:
	if not is_instance_valid(instance) or instance._soft.is_empty() or target == null:
		return 1.0
	return SOFT_K if instance._soft.has(target.get_instance_id()) else 1.0


func _dot(en: Node3D, kind: StringName, dps: float, secs: float, id: StringName, stacks := 1) -> void:
	var key := "%s:%d" % [kind, en.get_instance_id()]
	var d: Dictionary = _dots.get(key, {"node": en, "kind": kind, "dps": 0.0, "left": 0.0, "acc": 0.0, "stacks": 0, "id": id, "pos": en.global_position})
	d["dps"] = maxf(float(d["dps"]), dps)
	d["left"] = maxf(float(d["left"]), secs)
	d["stacks"] = mini(int(d["stacks"]) + stacks, VENOM_MAX if kind == &"venom" else 1)
	_dots[key] = d


func venom_stacks(en: Node) -> int:
	return int((_dots.get("venom:%d" % en.get_instance_id(), {}) as Dictionary).get("stacks", 0))


## SWARM: `n` biters leave `at` and hunt the foes near it (`skip` = the one already bitten). At most HATCH_MAX alive.
func hatch(at: Vector3, n: int, skip: Node3D) -> int:
	var sw := war.swarm
	if sw == null:
		return 0
	var foes: Array[Node3D] = []
	for e: Node3D in Gear.living_enemies(p.get_tree()):
		if e.get(&"friendly") != true and SnakeAim.center_of(e).distance_to(at) < 14.0:
			foes.append(e)
	if foes.size() > 1 and skip != null:
		foes.erase(skip)
	var made := 0
	for k in n:
		if _biters >= HATCH_MAX or foes.is_empty():
			break
		var foe: Node3D = foes[k % foes.size()]
		var a := randf() * TAU
		var r: Dictionary = SnakeBlasts.ROWS[&"sp_swarm"]
		var b := sw.spawn(&"crawl", Vector3(at.x, at.y - 0.5, at.z), {"color": r["color"], "pattern": r["pattern"], "thick": 0.07, "len": 1.4, "head": 0.9, "life": 4.0, "prio": 2, "heading": Vector3(cos(a), 0.0, sin(a)),
			"speed": 12.0, "steer": 7.0, "reach": 1.0, "target": foe, "mode": &"hunt",
			"on_done": func(_b: SnakeSwarm.Body) -> void: _biters = maxi(_biters - 1, 0),
			"on_arrive": func(b2: SnakeSwarm.Body) -> bool:
				if is_instance_valid(b2.target):
					_hurt(b2.target, 20.0)
					if b2.target.has_method(&"stagger"):
						b2.target.call(&"stagger", 0.8)
					motes(&"sp_swarm", SnakeAim.center_of(b2.target), 5)
				return false})
		if b == null:
			break
		_biters += 1
		hatched += 1
		made += 1
	if made > 0:
		Sfx.play_at(&"sn_swarm_throw", at, -9.0)
	return made


## GRAVITY: up to `n` foes within `reach` of `at` are dragged together round it.
func drag_in(at: Vector3, reach: float, n: int, keep: Node3D) -> int:
	var k := 0
	for e: Node3D in Gear.living_enemies(p.get_tree()):
		if k >= n:
			break
		if e == keep or e.get(&"friendly") == true or SnakeAim.is_boss(e) or war.holds.kind_of(e) in [&"drag", &"lift"]:
			continue
		var d := Vector3(e.global_position.x - at.x, 0.0, e.global_position.z - at.z)
		if d.length() > reach or d.length() < 1.3 or absf(SnakeAim.center_of(e).y - at.y) > 5.0:
			continue
		var to := Vector3(at.x, e.global_position.y, at.z) + d.normalized() * 1.1
		if war.holds.drag(e, to, 0.4, 0.5):
			k += 1
			dragged += 1
			_hurt(e, 8.0)
	return k


# --- the rounds of the gun in hand ---------------------------------------------------------------------------------------------------------

static func rounds_on() -> bool:
	if not live() or forced_rounds == 0:
		return false
	return forced_rounds == 1 or instance.chosen


static func loaded() -> bool:
	return rounds_on() and (SnakePower.unlimited() or instance.war.energy() >= RESERVE)


## The colour of a tracer: the type's while its rounds are loaded.
static func tracer(plain: Variant) -> Color:
	var c: Color = plain
	return color() if loaded() else c


## The form of the rounds in a weapon, by its kind.
static func form_of(def: Dictionary) -> StringName:
	match String(def.get("kind", "hit")):
		"melee": return &"claw"
		"throw": return &"web"
	if int(def.get("pellets", 1)) > 1 or def.has("cone") or bool(def.get("flame", false)) or def.has("mist"):
		return &"spray"
	if String(def.get("kind", "")) == "charge" or float(def.get("interval", 0.2)) >= 0.45 or float(def.get("damage", 10.0)) >= 60.0:
		return &"fang"
	return &"stitch"


## One pellet landed (PlayerWeapon). The trail, and when its gap is over and there is energy, the bite.
static func shot(w: PlayerWeapon, from: Vector3, hit: Vector3, normal: Vector3, target: Node, hit_world: bool) -> void:
	if loaded():
		instance._shot(form_of(w.def), from, hit, normal, target, hit_world)


func _shot(form: StringName, from: Vector3, hit: Vector3, normal: Vector3, target: Node, hit_world: bool) -> void:
	var id := current()
	if form != &"claw" and _trail_t <= 0.0:                      # the trail: the type's own motes along the line, a handful, ten times a second at most
		_trail_t = 0.12
		rounds += 1
		var d := hit - from
		var n := 1 if Game.quality == 0 else 2
		for k in n:
			motes(id, from + d.normalized() * minf(d.length(), 3.0 + 9.0 * float(k) + 5.0 * randf()), 3)
		motes(id, hit, 4)
	webs.shot_at(hit)
	if _round_t > 0.0:
		return
	var f: Array = FORMS[form]
	var power := float(f[0])
	var t3 := target as Node3D
	var enemy := t3 != null and t3.is_in_group(&"enemy") and SnakeAim.is_live_enemy(t3)
	var car := t3 != null and not enemy and t3.is_in_group(&"vehicle")
	if not enemy and not car and form == &"stitch":
		return
	if not enemy and not car and not hit_world:
		return
	_round_t = float(f[1])
	if not SnakePower.unlimited():
		p.snake.energy = maxf(0.0, p.snake.energy - SnakePower.cost(float(f[2])))
	round_bites += 1
	last_round = {"id": id, "form": form, "at": hit}
	Sfx.play_at(StringName("sn_%s_web" % SnakeBlasts.VOICE[id]), hit, -10.0, 1.25)
	if enemy:
		touch(t3, power, &"round", id)
		if form == &"spray":
			for o: Node3D in Gear.living_enemies(p.get_tree()):
				if o != t3 and o.get(&"friendly") != true and SnakeAim.center_of(o).distance_to(hit) < 2.8:
					touch(o, 0.5, &"round", id)
	elif car:
		touch_car(t3, power, id, &"round")
	elif _world_t <= 0.0:                                        # a heavy round or a pellet cloud in a wall or the street leaves a small web of the type
		_world_t = 1.5
		webs.add(hit, normal, 1.1 if form != &"web" else 2.4, id, {"life": 6.0, "src": &"round"})
	if form == &"web" and (enemy or car):
		webs.add(hit, Vector3.UP, 2.4, id, {"life": 6.0, "src": &"round", "ground": true})


## A launcher round of the hero went off (BlastOps, the grenade weapons): the WEB form.
static func launched(at: Vector3, radius: float) -> void:
	if not loaded() or instance._world_t > 0.0:
		return
	var s := instance
	var id := current()
	s._world_t = float((FORMS[&"web"] as Array)[1])
	if not SnakePower.unlimited():
		s.p.snake.energy = maxf(0.0, s.p.snake.energy - SnakePower.cost(float((FORMS[&"web"] as Array)[2])))
	s.round_bites += 1
	s.last_round = {"id": id, "form": &"web", "at": at}
	s.webs.add(at, Vector3.UP, clampf(radius * 0.6, 1.8, 4.0), id, {"life": 7.0, "src": &"round", "ground": true})


# --- the shield answers -------------------------------------------------------------------------------------------------------------------------

## SNAKE SHIELD ate a hit that came from `from_pos`: the snakes answer in kind (the nearest foe to where it came from is bitten).
func answer(from_pos: Vector3) -> void:
	if from_pos == Vector3.ZERO:
		return
	var best: Node3D = null
	var bd := 3.5
	for e: Node3D in Gear.living_enemies(p.get_tree()):
		var d := SnakeAim.center_of(e).distance_to(from_pos)
		if d < bd:
			bd = d
			best = e
	if best != null and float(_line_cd.get(best.get_instance_id(), 0.0)) <= 0.0:
		_line_cd[best.get_instance_id()] = 1.0
		if FX.qvfx != null:
			FX.qvfx.bolt(p.global_position + Vector3(0.0, 1.2, 0.0), SnakeAim.center_of(best), color())
		touch(best, 0.5, &"shield")


# --- the tick --------------------------------------------------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if p == null or not is_instance_valid(p) or not Game.is_playing():
		return
	_round_t = maxf(0.0, _round_t - dt)
	_trail_t = maxf(0.0, _trail_t - dt)
	_world_t = maxf(0.0, _world_t - dt)
	for k: Variant in _line_cd.keys():
		_line_cd[k] = float(_line_cd[k]) - dt
		if float(_line_cd[k]) <= 0.0:
			_line_cd.erase(k)
	for k: Variant in _soft.keys():
		var s: Dictionary = _soft[k]
		s["left"] = float(s["left"]) - dt
		if float(s["left"]) <= 0.0 or not is_instance_valid(s["node"]) or bool((s["node"] as Node).get(&"dead")):
			_soft.erase(k)
	_tick_dots(dt)
	_tick_line(dt)


func _tick_dots(dt: float) -> void:
	for k: Variant in _dots.keys():
		var d: Dictionary = _dots[k]
		var n: Variant = d["node"]
		var alive := is_instance_valid(n) and SnakeAim.is_live_enemy(n as Node)
		if alive:
			d["pos"] = (n as Node3D).global_position
			d["left"] = float(d["left"]) - dt
			d["acc"] = float(d["acc"]) + dt
			if float(d["acc"]) >= 0.5:
				d["acc"] = 0.0
				motes(d["id"], SnakeAim.center_of(n as Node3D), 3)
				_hurt(n as Node3D, float(d["dps"]) * 0.5 * float(maxi(int(d["stacks"]), 1)))
				alive = SnakeAim.is_live_enemy(n as Node)
		if not alive:
			_dots.erase(k)
			if d["kind"] == &"venom":                                # the poisoned foe is dead: the venom jumps to the two nearest
				var at: Vector3 = d["pos"]
				var hits := 0
				for e: Node3D in Gear.living_enemies(p.get_tree()):
					if hits < 2 and e.get(&"friendly") != true and e.global_position.distance_to(at) < 8.0:
						hits += 1
						spread += 1
						_dot(e, &"venom", float(d["dps"]), 6.0, d["id"], maxi(1, int(d["stacks"]) - 1))
						motes(&"sp_venom", SnakeAim.center_of(e), 6)
		elif float(d["left"]) <= 0.0:
			_dots.erase(k)


## The swing and the zip line are snakes too: where a rope bites it leaves a small web of the type, and a foe that the rope (or the hero on it) passes is bitten once a second.
func _tick_line(dt: float) -> void:
	_line_t -= dt
	if _line_t > 0.0:
		return
	_line_t = 0.1
	var tn: SnakeTendril = null
	if p.snake.swing.active:
		tn = p.snake.swing.tendril
	elif p.snake.zip.active:
		tn = p.snake.zip.tendril
	if tn == null or not tn.is_attached():
		return
	if _anchor_seen != tn:
		_anchor_seen = tn
		var away := (tn.origin_pos - tn.head_pos).normalized()
		webs.add_facing(tn.head_pos, away, 1.0, current(), {"life": 4.0, "src": &"line"})
	for e: Node3D in Gear.living_enemies(p.get_tree()):
		var key := e.get_instance_id()
		if e.get(&"friendly") == true or _line_cd.has(key):
			continue
		var c := SnakeAim.center_of(e)
		if Geometry3D.get_closest_point_to_segment(c, tn.origin_pos, tn.head_pos).distance_to(c) < 2.2:
			_line_cd[key] = 1.0
			touch(e, 0.8, &"line")
