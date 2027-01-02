class_name DemoCaps
extends RefCounted
## w149-freedom (owner: "in demo mode everything should work also all access and weapons and capabilities etc can be set also unlimited ammo"): THE CAPABILITIES OF THE DEMO, one place for
## every setting of the CAPABILITIES page (scripts/ui/demo_panel.gd). Everything here is live only while DemoMode.active: outside the demo each hook is one static bool that is false.
##   ammo        TestMode.infinite_ammo, and here for everything it did not reach: throwables, charges, the guns, rockets, shells, missiles, flares and smoke of the vehicle he drives
##   energy      health of the powers: quantum energy, snake energy, snake BLAST charges, flight energy, the boost tank of the vehicle
##   no_cd       no cooldowns: quantum powers, verbs, gadgets, snake verbs and bombs, ultimates, PULSE and WARP, the wait between throws, reloads and overheating of mounted guns
##   damage / blast / speed / jump   factors (power(), blast_k(), Player)          flight   SNAKE FLIGHT is open
##   heat        -2 normal, -1 off, 1..5 fixed          foe   strength of the enemies (health, damage, rate of fire)          traffic / crowd   shares of what the tier allows
##   hour        -1 = the clock runs, else it stands at that hour
## Hooks: HeroPower.f -> power(), Difficulty.mult -> foe, BlastTable._run -> blast_k(), Player (top speed), AmbientCity.set_density, VehicleWeapons / AirArms / TankArms / AirRockets -> veh_k(),
## SnakePower.unlimited, BlastOps ultimates. tick() (DemoPanel, once a physics tick) fills what is unlimited.
## A loadout (save_loadout / load_loadout, LOADOUTS slots) = the carried weapons with their parts, the throwable, the gadget, the snake type and every setting here. It lives in
## user://demo_loadouts.cfg: it survives QUIT DEMO, and the real save is never touched.

const LOADOUTS := 3
const FILE := "user://demo_loadouts.cfg"
const KEYS: Array[String] = ["energy", "no_cd", "flight", "damage", "blast", "speed", "jump", "heat", "foe", "traffic", "crowd", "hour", "weather", "rounds"]
const DAMAGE: Array[float] = [0.5, 1.0, 2.0, 5.0, 10.0, 100.0]
const BLAST: Array[float] = [0.5, 1.0, 1.5, 2.0, 3.0]
const SPEED: Array[float] = [0.75, 1.0, 1.5, 2.0, 3.0]
const JUMP: Array[float] = [1.0, 1.5, 2.0, 3.0]
const FOE: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0]
const SHARE: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
const HEAT: Array[int] = [-2, -1, 1, 2, 3, 4, 5]
const HOURS: Array[float] = [-1.0, 6.0, 9.0, 12.0, 17.5, 19.0, 21.0, 0.0]
const HOUR_NAMES: Array[String] = ["CLOCK RUNS", "DAWN", "MORNING", "NOON", "GOLDEN HOUR", "DUSK", "NIGHT", "MIDNIGHT"]
const WEATHERS: Array[String] = ["CLEAR", "OVERCAST", "DRIZZLE", "RAIN", "STORM", "FOG"]

static var old := OS.get_environment("W149D_OLD") == "1"
static var live := false                       ## a demo runs and the settings count
static var energy := false
static var no_cd := false
static var flight := false
static var damage := 1.0
static var blast := 1.0
static var speed := 1.0
static var jump := 1.0
static var heat := -2
static var foe := 1.0
static var traffic := 1.0
static var crowd := 1.0
static var hour := -1.0
static var weather := ""                       ## "" = the weather runs by itself
static var rounds := true                      ## snake rounds in every gun


# --- begin and end ----------------------------------------------------------------------------------------------------------------------

static func _defaults(open: bool) -> void:
	energy = open
	no_cd = open
	flight = open
	damage = 1.0
	blast = 1.0
	speed = 1.0
	jump = 1.0
	heat = -2
	foe = 1.0
	traffic = 1.0
	crowd = 1.0
	hour = -1.0
	weather = ""
	rounds = true


## DemoMode.enter: everything is open and unlimited from the first second; the strength settings start at the normal game.
static func begin() -> void:
	if old:
		return
	live = true
	_defaults(DemoMode.god_on_enter)
	apply_all()


## DemoMode._finish: the normal game again.
static func end() -> void:
	if not live:
		return
	_defaults(false)
	apply_all()
	live = false
	SnakeSpecies.forced_rounds = -1
	Sfx.demo_track = &""
	Sfx.score.pinned = &""


## The factory setting of the page (RESET) and the button that opens everything (MAX).
static func reset_all() -> String:
	TestMode.god = true
	TestMode.infinite_ammo = true
	TestMode.no_heat = false
	_defaults(true)
	apply_all()
	return "SETTINGS  BACK TO THE START"


static func max_all() -> String:
	TestMode.god = true
	TestMode.infinite_ammo = true
	_defaults(true)
	damage = 10.0
	blast = 2.0
	speed = 2.0
	jump = 2.0
	apply_all()
	return "EVERYTHING AT FULL POWER"


## Puts the settings that live in other systems there.
static func apply_all() -> void:
	set_heat(heat)
	set_traffic(traffic)
	set_crowd(crowd)
	set_hour(hour)
	set_weather(weather)
	SnakeSpecies.forced_rounds = 1 if rounds else 0


# --- the hooks -----------------------------------------------------------------------------------------------------------------------------

## HeroPower.f: the live factor over the hero's row.
static func power(key: String, v: float) -> float:
	if not live:
		return v
	match key:
		"dmg":
			return v * damage
		"jump":
			return v * jump
		"energy_cost", "snake_cost", "fly_drain":
			return 0.0 if energy else v
		"cooldown":
			return 0.0 if no_cd else v
		"fly_free":
			return 1.0 if flight else 0.0
		"snake_speed", "fly_cruise", "fly_boost", "climb_speed":
			return v * speed
	return v


static func foe_k(key: String) -> float:
	return foe if live and (key == "hp" or key == "dmg" or key == "aggr") else 1.0


static func blast_k() -> float:
	return blast if live else 1.0


static func speed_k() -> float:
	return speed if live else 1.0


## Damage factor of the weapons of vehicle `v` (his own one only).
static func veh_k(v: Variant) -> float:
	return damage if live and is_instance_valid(v) and is_instance_valid(Game.player) and (Game.player as Player).vehicle == v else 1.0


static func free_energy() -> bool:
	return live and energy


static func free_cd() -> bool:
	return live and no_cd


# --- the settings --------------------------------------------------------------------------------------------------------------------------

static func set_heat(h: int) -> void:
	heat = h
	TestMode.no_heat = h == -1
	if h == -1:
		Game.heat = 0.0
	elif h > 0:
		Game.heat = float(h)


static func _city() -> Node3D:
	var c := Game.world as City if is_instance_valid(Game.world) else null
	return c.ambient if c != null else null


static func set_traffic(k: float) -> void:
	traffic = clampf(k, 0.0, 1.0)
	_push_density()


static func set_crowd(k: float) -> void:
	crowd = clampf(k, 0.0, 1.0)
	_push_density()


static func _push_density() -> void:
	var c := _city()
	if c != null:
		c.share_traffic = traffic
		c.share_crowd = crowd
		c.set_density(c.density)


static func set_hour(h: float) -> void:
	hour = h
	var d := DayNight.current
	if not is_instance_valid(d):
		return
	d.frozen = h >= 0.0
	if h >= 0.0:
		d.set_hour(h)


static func set_weather(w: String) -> void:
	weather = w
	if w != "":
		TestMode.set_weather(w)


## Enemies that already stand in the street take the new strength too.
static func set_foe(k: float) -> void:
	var r := k / maxf(foe, 0.01)
	foe = k
	if not live or not is_instance_valid(Game.enemies):
		return
	for e: Drone in (Game.enemies as EnemyManager).list:
		if is_instance_valid(e) and not e.dead:
			e.max_hp *= r
			e.hp *= r


## The next value of a list from `cur` (wraps).
static func next_of(list: Array, cur: Variant, dir: int) -> Variant:
	var at := 0
	var best := INF
	for i in list.size():
		if list[i] is String:
			if list[i] == cur:
				at = i
		elif absf(float(list[i]) - float(cur)) < best:
			best = absf(float(list[i]) - float(cur))
			at = i
	return list[posmod(at + dir, list.size())]


static func times(v: float) -> String:
	return "x%d" % int(v) if is_equal_approx(v, roundf(v)) else "x%s" % str(snappedf(v, 0.01))


# --- unlimited -----------------------------------------------------------------------------------------------------------------------------

## Once a physics tick while the demo plays (DemoPanel): what is unlimited is full again, what has no cooldown is ready again.
static func tick() -> void:
	if not live or not is_instance_valid(Game.player):
		return
	var p := Game.player as Player
	if p == null:
		return
	if heat > 0 and Game.heat != float(heat):
		Game.heat = float(heat)
	var v := p.vehicle as Vehicle if is_instance_valid(p.vehicle) else null
	if TestMode.infinite_ammo:
		if p.throwables != null:
			for id: StringName in Gear.THROW_IDS:
				p.throwables.stock[id] = int(Gear.THROWABLES[id]["max"])
		if is_instance_valid(Charges.current):
			Charges.current.stock = maxi(Charges.current.stock, 1)
		if v != null:
			fill_vehicle(v)
	if energy:
		p.energy = p.max_energy
		if p.snake != null and p.snake.energy < SnakePower.max_energy():
			p.snake.energy = SnakePower.max_energy()
		var sb := SnakeBlasts.instance
		if is_instance_valid(sb):
			sb.charges = SnakeBlasts.CHARGES
		if v != null:
			v.nitro = 1.0
	if no_cd:
		if p.throwables != null:
			p.throwables._cool = minf(p.throwables._cool, 0.12)
		if p.gadgets != null:
			p.gadgets._cd.clear()
		if p.qverbs != null:
			p.qverbs._cd.clear()
		if p.pulse != null:
			p.pulse.cool = minf(p.pulse.cool, 0.6 if p.pulse._warp_t > 0.0 else 0.25)
		var war := SnakeWar.of(p)
		if war != null and not war.cd.is_empty():
			war.cd.clear()
		var ops := BlastOps.instance
		if is_instance_valid(ops) and not ops.ult_ready_at.is_empty():
			var now := Time.get_ticks_msec() * 0.001
			for id: Variant in ops.ult_ready_at.keys():
				ops.ult_ready_at[id] = minf(float(ops.ult_ready_at[id]), now + 0.5)


## Every weapon of the vehicle he drives: the main gun, the second one, rockets, missiles, bombs, flares, shells, belts and smoke. Full, and cold.
static func fill_vehicle(v: Vehicle) -> void:
	var w := v.weapons
	if w == null:
		return
	w.ammo = int(w.def.get("ammo", 0))
	w.heat = minf(w.heat, 0.9)
	w.locked = false
	if w.arms != null:
		for k: Variant in w.arms.ammo.keys():
			w.arms.ammo[k] = int(AirArms.ARMS[k]["ammo"])
		w.alt_ammo = int(w.arms.ammo.get(w.arms.current(), w.alt_ammo))
	elif w.tarms != null:
		for k: Variant in w.tarms.ammo.keys():
			w.tarms.ammo[k] = int(TankArms.ARMS[k]["ammo"])
		w.alt_ammo = int(w.tarms.ammo.get(w.tarms.current(), w.alt_ammo))
	else:
		w.alt_ammo = int(w.alt_def.get("ammo", 0))


# --- loadouts ------------------------------------------------------------------------------------------------------------------------------

static func has_loadout(i: int) -> bool:
	var cf := ConfigFile.new()
	return cf.load(FILE) == OK and cf.has_section("slot%d" % i)


static func save_loadout(i: int) -> String:
	var p := Game.player as Player
	if p == null or i < 1 or i > LOADOUTS:
		return ""
	var cf := ConfigFile.new()
	cf.load(FILE)
	var s := "slot%d" % i
	if cf.has_section(s):
		cf.erase_section(s)
	cf.set_value(s, "weapon", String(p.weapon.current))
	cf.set_value(s, "carried", Array(LoadoutSlots.to_save()))
	cf.set_value(s, "parts", Attachments.to_save())
	cf.set_value(s, "throwable", String(Gear.throwable))
	cf.set_value(s, "gadget", String(Gear.gadget))
	cf.set_value(s, "snake", String(SnakeSpecies.current()))
	cf.set_value(s, "god", TestMode.god)
	cf.set_value(s, "ammo", TestMode.infinite_ammo)
	for k in KEYS:
		cf.set_value(s, k, _get_key(k))
	return "LOADOUT %d SAVED" % i if cf.save(FILE) == OK else ""


static func load_loadout(i: int) -> String:
	var p := Game.player as Player
	var cf := ConfigFile.new()
	var s := "slot%d" % i
	if p == null or cf.load(FILE) != OK or not cf.has_section(s):
		return "LOADOUT %d IS EMPTY  SAVE ONE FIRST" % i
	Attachments.from_save(cf.get_value(s, "parts", {}))
	for part: StringName in Attachments.IDS:
		Attachments.give(part)
	LoadoutSlots.from_save(cf.get_value(s, "carried", []))
	Gear.equip(StringName(str(cf.get_value(s, "throwable", ""))))
	Gear.equip(StringName(str(cf.get_value(s, "gadget", ""))))
	var sb := SnakeBlasts.instance
	if is_instance_valid(sb):
		sb.select(StringName(str(cf.get_value(s, "snake", "sp_fire"))))
	TestMode.god = bool(cf.get_value(s, "god", true))
	TestMode.infinite_ammo = bool(cf.get_value(s, "ammo", true))
	for k in KEYS:
		if cf.has_section_key(s, k):
			_set_key(k, cf.get_value(s, k))
	apply_all()
	DemoMode.equip_weapon(StringName(str(cf.get_value(s, "weapon", "carbine"))))
	return "LOADOUT %d IN HAND" % i


static func _get_key(k: String) -> Variant:
	match k:
		"energy": return energy
		"no_cd": return no_cd
		"flight": return flight
		"damage": return damage
		"blast": return blast
		"speed": return speed
		"jump": return jump
		"heat": return heat
		"foe": return foe
		"traffic": return traffic
		"crowd": return crowd
		"hour": return hour
		"weather": return weather
		"rounds": return rounds
	return null


static func _set_key(k: String, v: Variant) -> void:
	match k:
		"energy": energy = bool(v)
		"no_cd": no_cd = bool(v)
		"flight": flight = bool(v)
		"damage": damage = float(v)
		"blast": blast = float(v)
		"speed": speed = float(v)
		"jump": jump = float(v)
		"heat": heat = int(v)
		"foe": set_foe(float(v))
		"traffic": traffic = float(v)
		"crowd": crowd = float(v)
		"hour": hour = float(v)
		"weather": weather = str(v)
		"rounds": rounds = bool(v)


# --- the weapon in hand, its parts, the pouch ------------------------------------------------------------------------------------------------

static func all_weapons() -> Array[StringName]:
	var out: Array[StringName] = []
	for cls: StringName in WeaponDefs.CLASS_NAMES:
		out.append_array(WeaponDefs.ids_in_class(cls))
	for id: StringName in WeaponDefs.IDS:
		if not out.has(id):
			out.append(id)
	return out


static func step_weapon(dir: int) -> String:
	var p := Game.player as Player
	if p == null:
		return ""
	return DemoMode.equip_weapon(next_id(all_weapons(), p.weapon.current, dir))


static func next_id(list: Array[StringName], cur: StringName, dir: int) -> StringName:
	return list[posmod(maxi(list.find(cur), 0) + dir, list.size())]


## The next part in a slot of the weapon in hand (none is one of the choices).
static func step_part(slot: StringName, dir: int) -> String:
	var p := Game.player as Player
	if p == null:
		return ""
	var id := p.weapon.current
	var list: Array[StringName] = [&""]
	list.append_array(Attachments.parts_for_weapon(slot, id))
	var to := next_id(list, Attachments.part_in(id, slot), dir)
	if to == &"":
		Attachments.unequip(id, slot)
	else:
		Attachments.give(to)
		Attachments.equip(id, to)
	p.weapon.apply_upgrades(false)
	return "%s  %s" % [WeaponDefs.title(id), part_name(to)]


static func part_name(part: StringName) -> String:
	return "NONE" if part == &"" or not Attachments.PARTS.has(part) else String(Attachments.PARTS[part]["name"]).to_upper()
