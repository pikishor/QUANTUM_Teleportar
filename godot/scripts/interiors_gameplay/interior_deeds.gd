class_name InteriorDeeds
extends Node
## w149-freedom (owner orders 24 December: "inner buildings much better ... open roam and do anything"): the things to DO in a room, found from the room's own furniture, all by the USE
## button: sit, watch, dance, buy a drink, heal, rest, change clothes, hack, rob the till, crack the vault, break a lock, pick a fight, play a cabinet, take a lift between floors,
## take the car. It also seats and stands the room's patrons (InteriorPeople). Crimes raise heat, the people react (duck, film, hands up) and the Authority comes through the door.
## W149R_OLD=1: nothing here (the wave 148 rooms).

const REACH := 1.5
const ROB_CREDITS: Array[int] = [120, 260]
const VAULT_CREDITS: Array[int] = [900, 1500]
const HACK_CREDITS: Array[int] = [60, 160]
const DRINK_PRICE := 15
const HEAL_PRICE := 40
const PLAY_PRICE := 10
const PLAY_WIN := 30
const HOT_SECS := 30.0
const CRACK_SECS := 6.0             ## the vault takes this long, the hero beside it, with the alarm already ringing
const CRACK_REACH := 2.4
const ALARM_SECS := 5.0             ## seconds from a robbery to the first hunter at the door
const SEATS: Array[String] = ["chair", "stool", "couch", "armchair"]
const DRINK_ROOMS: Array[StringName] = [&"bar", &"club", &"penthouse", &"tavern", &"cafe", &"lodge_hall"]
const HOME_ROOMS: Array[StringName] = [&"apartment", &"penthouse", &"cottage", &"farmhouse", &"suburb_home", &"fisher_home", &"cabin_home", &"villa", &"outpost_home"]
const PRIVATE_ROOMS: Array[StringName] = [&"checkpoint"]        ## nobody idles in a Vael post
const NEWS: Array[String] = [
	"NEWS  QUANTUM STORM OVER THE HARBOUR. STAY OFF THE BRIDGES.",
	"NEWS  THE AUTHORITY DENIES THE RIFTS. THE RIFTS DISAGREE.",
	"NEWS  STREET RACES BLOCK THE OUTER RING AGAIN.",
	"NEWS  A SNAKE MADE OF LIGHT SEEN ABOVE THE CORE. EXPERTS PUZZLED.",
	"NEWS  BANK OFFERS A REWARD AFTER A VAULT DOOR WALKED OFF.",
]
const LABELS := {
	&"sit": "SIT", &"watch": "WATCH THE SCREEN", &"dance": "DANCE", &"drink": "BUY A DRINK  15 CR", &"heal": "HEAL  40 CR", &"wash": "FRESHEN UP", &"rest": "REST",
	&"clothes": "CHANGE CLOTHES", &"hack": "HACK", &"records": "WIPE YOUR RECORD", &"rob": "ROB THE TILL", &"vault": "CRACK THE VAULT", &"cell": "BREAK THE LOCK",
	&"fight": "PICK A FIGHT", &"play": "PLAY  10 CR", &"lift_up": "LIFT TO THE PENTHOUSE", &"lift_down": "LIFT DOWN", &"car": "TAKE THE CAR", &"stand": "STAND UP", &"stop": "STOP DANCING",
}

const RESTOCK_MS := 600000               ## a till, a vault, a lock or a data port stays emptied this long (leaving and coming back pays nothing)
const ONCE: Array[StringName] = [&"hack", &"records", &"rob", &"vault", &"cell"]
static var instance: InteriorDeeds
static var emptied := {}                  ## "door:deed" -> Time.get_ticks_msec() when it was done

var gameplay: InteriorGameplay
var spots: Array[Dictionary] = []          ## {id, deed, pos (world), yaw, seat_y, used}
var people: InteriorPeople
var busy_with: StringName = &""            ## &"sit" / &"dance" while the hero is at it
var busy_t := 0.0
var crack := {}                            ## {spot, t, tick} while the vault is being cracked ({} none)
var alarm_t := -1.0
var hot_t := 0.0                           ## w149: after a crime the room is no hiding place for this long (Wanted)
var done_log: Array[StringName] = []       ## deeds done this visit (tests)
var _room: Node3D
var _spot := {}
var _back := Vector3.INF                   ## where the hero stood before he sat down
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "InteriorDeeds"
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func begin(room: Node3D, type: StringName, seed_value: int) -> void:
	end()
	if InteriorPeople.off:
		return
	_room = room
	_rng.seed = seed_value * 71 + 9
	var plan: InteriorPlan = room.get(&"plan")
	if plan == null:
		return
	_find_spots(plan, type)
	for s in spots:
		var key := _key(s["deed"])
		if emptied.has(key) and Time.get_ticks_msec() - int(emptied[key]) < RESTOCK_MS:
			s["used"] = true
	if InteriorPeople.available():
		people = InteriorPeople.new()
		people.name = "People"
		room.add_child(people)
		people.setup(Game.quality, plan.pal["key"])
		var a: InteriorActors = gameplay.actors
		for c: InteriorCivilian in a.civilians:
			people.add_actor(c)
		if a.vendor != null:
			people.add_actor(a.vendor)
		_place_patrons(plan, type, seed_value)
		people.tick(0.0)


func end() -> void:
	_release_hero()
	spots.clear()
	done_log.clear()
	alarm_t = -1.0
	hot_t = 0.0
	crack = {}
	_spot = {}
	if is_instance_valid(people):
		people.queue_free()
	people = null
	_room = null


func _key(deed: StringName) -> String:
	return "%d:%s" % [int(gameplay.door.get("id", -1)) if gameplay != null else -1, deed]


func _origin() -> Vector3:
	return (_room as Node3D).position if _room != null else InteriorGameplay.ORIGIN


func _add(deed: StringName, at: Vector3, yaw := 0.0, seat_y := 0.0) -> void:
	spots.append({"id": StringName("deed_%d" % spots.size()), "deed": deed, "pos": _origin() + at, "yaw": yaw, "seat_y": seat_y, "used": false})


## The front of a prop (where the hero stands to use it): furniture faces its local -Z.
static func front_of(p: Dictionary, gap := 0.55) -> Vector3:
	var size: Vector3 = p["size"]
	var at: Vector3 = p["pos"] + Basis(Vector3.UP, float(p["yaw"])) * Vector3(0.0, 0.0, -(size.z * 0.5 + gap))
	return Vector3(at.x, 0.0, at.z)


func _find_spots(plan: InteriorPlan, type: StringName) -> void:
	var has_vendor := InteriorData.has_vendor(type)
	var job: bool = gameplay != null and gameplay.missions.is_active()      # a room with a running job offers no crime beside it: USE near a guard or a desk must not blow a quiet job
	var once := {}
	var seats := 0
	for p: Dictionary in plan.props:
		var k: String = p["kind"]
		var at: Vector3 = p["pos"]
		var flat := Vector3(at.x, 0.0, at.z)
		var yaw := float(p["yaw"])
		if SEATS.has(k):
			if seats < 8:
				seats += 1
				_add(&"sit", flat, yaw, maxf((p["size"] as Vector3).y - 0.22, 0.45) if k == "stool" else 0.5)
			continue
		var deed: StringName = &""
		match k:
			"screen", "tv_unit", "tv_old": deed = &"watch"
			"vending", "fridge", "fridge_home", "water_cooler": deed = &"drink"
			"bar", "bar_cart": deed = &"drink" if not has_vendor else &""
			"medbed", "cot": deed = &"heal"
			"wash_station": deed = &"wash"
			"bed": deed = &"rest" if HOME_ROOMS.has(type) else &""
			"locker", "coat_rack", "wardrobe": deed = &"clothes"
			"terminal", "kit_console", "atm", "desk": deed = &"records" if type == &"police" else &"hack"
			"dj", "jukebox": deed = &"dance"
			"arcade_cab": deed = &"play"
			"vault_door": deed = &"vault"
			"cell_bars": deed = &"cell"
			"car_lift": deed = &"car"
			"elevator": deed = &"lift_up" if type in [&"lobby", &"office"] else (&"lift_down" if type == &"penthouse" else &"")
		if deed == &"" or once.has(deed) or (job and (deed == &"hack" or deed == &"records")):
			continue
		once[deed] = true
		var f := front_of(p)
		if deed == &"watch" or deed == &"dance":
			f = front_of(p, 1.0)
		_add(deed, f, yaw)
	for i in plan.rooms.size():
		var d: Rect2 = plan.rooms[i]["dance"]
		if d.size != Vector2.ZERO and not once.has(&"dance"):
			once[&"dance"] = true
			_add(&"dance", Vector3(d.get_center().x, 0.0, d.get_center().y))
	if has_vendor:
		for p: Dictionary in plan.props:
			if p["kind"] in ["counter", "bar", "reception"]:
				# the till: the end of the counter on the customer's side
				var size: Vector3 = p["size"]
				var b := Basis(Vector3.UP, float(p["yaw"]))
				var at: Vector3 = p["pos"] + b * Vector3(size.x * 0.5 - 0.35, 0.0, -(size.z * 0.5 + 0.55))
				_add(&"rob", Vector3(at.x, 0.0, at.z), float(p["yaw"]))
				break
	# the room's one big thing keeps its own place: no screen or chair on top of it takes its USE press
	var big: Array = spots.filter(func(s: Dictionary) -> bool: return s["deed"] in [&"lift_up", &"lift_down", &"vault", &"car"])
	spots = spots.filter(func(s: Dictionary) -> bool: return s in big or big.all(func(b: Dictionary) -> bool: return (b["pos"] as Vector3).distance_to(s["pos"]) > 1.4))
	if gameplay != null and not gameplay.actors.guards.is_empty() and not once.has(&"fight"):
		_add(&"fight", Vector3.ZERO)


const PATRON_MODES := {
	&"club": [&"dance", &"dance", &"dance", &"sit_drink", &"dance", &"sit_drink", &"talk", &"talk", &"dance", &"dance", &"sit_drink", &"phone"],
	&"bar": [&"sit_drink", &"sit_drink", &"sit_drink", &"talk", &"talk", &"sit_drink", &"sit_drink", &"phone", &"sit_drink"],
}


func _place_patrons(plan: InteriorPlan, type: StringName, seed_value: int) -> void:
	if PRIVATE_ROOMS.has(type) or (type == &"apartment" and gameplay.missions.is_active()):      # nobody lounges beside a hostage
		return
	var cap: int = InteriorPeople.PATRONS_BY_TIER[clampi(Game.quality, 0, 2)]
	var placed := 0
	var drink := DRINK_ROOMS.has(type)
	var o := _origin()
	var seed_i := seed_value * 37
	# dancers first: they are what a club is
	for i in plan.rooms.size():
		var d: Rect2 = plan.rooms[i]["dance"]
		if d.size == Vector2.ZERO:
			continue
		var n := mini(5 if Game.quality > 0 else 3, cap)
		for k in n:
			var at := Vector2(d.position.x + d.size.x * (0.2 + 0.6 * fposmod(float(k) * 0.618, 1.0)), d.position.y + d.size.y * (0.2 + 0.6 * fposmod(float(k) * 0.414 + 0.3, 1.0)))
			people.add_patron(o + Vector3(at.x, 0.0, at.y), float(k) * 2.2, &"dance", seed_i + k)
			placed += 1
	# the seats: every other one first, so neighbours do not look like a row of copies
	var seats: Array = []
	for p: Dictionary in plan.props:
		if SEATS.has(String(p["kind"])):
			seats.append(p)
	var order: Array = []
	for start in [0, 1]:
		for i in range(start, seats.size(), 2):
			order.append(seats[i])
	var sit_cap := cap - (1 if cap > 4 else 0)
	for p: Dictionary in order:
		if placed >= sit_cap:
			break
		var size: Vector3 = p["size"]
		var b := Basis(Vector3.UP, float(p["yaw"]))
		var k: String = p["kind"]
		var h := maxf(size.y - 0.55, 0.0) if k == "stool" else (-0.05 if k in ["couch", "armchair"] else 0.0)
		var mode: StringName = &"sit_drink" if drink else (&"watch" if HOME_ROOMS.has(type) else &"sit")
		var places: Array = [-0.45, 0.45] if k == "couch" and size.x > 1.7 else [0.0]
		for sx: float in places:
			if placed >= sit_cap:
				break
			var at: Vector3 = p["pos"] + b * Vector3(sx, 0.0, -0.05 if k in ["couch", "armchair"] else 0.0)
			people.add_patron(o + Vector3(at.x, h, at.z), float(p["yaw"]), mode, seed_i + placed)
			placed += 1
	# the rest stand: in front of what the room is for, then talking in pairs
	for p: Dictionary in plan.props:
		if placed >= cap:
			break
		if String(p["kind"]) in ["arcade_cab", "vending", "terminal", "kit_console", "rack", "shelf", "atm"] and (placed % 3 != 2):
			var f := front_of(p, 0.45)
			people.add_patron(o + f, float(p["yaw"]) + PI, &"stand" if p["kind"] != "arcade_cab" else &"talk", seed_i + placed)
			placed += 1
	var spots_c := InteriorGameplay.anchor_points(_room, &"civilian", 6, seed_value + 5)
	var j := 0
	while placed < cap and j < spots_c.size():
		var at: Vector3 = spots_c[j]["pos"]
		var yaw := float(spots_c[j]["yaw"])
		var side := Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -0.45)
		people.add_patron(Vector3(at.x, o.y, at.z) + side, yaw + PI, &"talk", seed_i + placed)
		placed += 1
		if placed < cap:
			people.add_patron(Vector3(at.x, o.y, at.z) - side, yaw, &"talk", seed_i + placed + 50)
			placed += 1
		j += 2


# --- per tick ------------------------------------------------------------------------------------------------------------

func tick(delta: float, pp: Vector3) -> void:
	if is_instance_valid(people):
		people.tick(delta)
	# the fight spot follows the nearest guard who is not yet hostile
	for s in spots:
		if s["deed"] == &"fight":
			var g := _quiet_guard(pp)
			s["used"] = g == null
			if g != null:
				s["pos"] = g.global_position
	hot_t = maxf(hot_t - delta, 0.0)
	if alarm_t > 0.0:
		alarm_t -= delta
		if alarm_t <= 0.0:
			_authority_arrives()
	if not crack.is_empty():
		_crack(delta, pp)
	if busy_with != &"":
		busy_t += delta
		_hold_hero(delta)


## The vault: drill sparks and a growing whine while he stays by the door; walking off or a heavy wound breaks it off (the vault stays shut, the alarm does not), the end pays.
func _crack(delta: float, pp: Vector3) -> void:
	var spot: Dictionary = crack["spot"]
	var at: Vector3 = spot["pos"]
	if Vector2(at.x - pp.x, at.z - pp.z).length() > CRACK_REACH:
		crack = {}
		Game.say("YOU LEFT THE VAULT  START AGAIN", 2.0)
		return
	crack["t"] = float(crack["t"]) + delta
	crack["tick"] = float(crack["tick"]) - delta
	if float(crack["tick"]) <= 0.0:
		crack["tick"] = 0.4
		var door := at + Basis(Vector3.UP, float(spot["yaw"])) * Vector3(0.0, 1.1, 0.45)          # (a prop faces its local -Z, the hero stands there)
		FX.burst(door, Color(1.0, 0.75, 0.3), 7, 3.5, 0.35, 9.0, 0.5)
		Sfx.play_at(&"impact_metal", door, -6.0, 0.8 + 0.7 * float(crack["t"]) / CRACK_SECS)
	if float(crack["t"]) < CRACK_SECS:
		return
	crack = {}
	var cr := _rng.randi_range(VAULT_CREDITS[0], VAULT_CREDITS[1])
	_earn(cr)
	Sfx.play(&"door_open", 0.0)
	FX.burst(at + Vector3(0, 1.2, 0), Color(1.0, 0.85, 0.35), 26, 5.0, 0.9, 6.0, 0.9)
	Game.say("VAULT OPEN  +%d CR" % cr, 2.4)
	spot["used"] = true
	emptied[_key(&"vault")] = Time.get_ticks_msec()


func _quiet_guard(pp: Vector3) -> Drone:
	var best: Drone = null
	var bd := INF
	for g in gameplay.actors.guards:
		if is_instance_valid(g) and g.active and not g.dead and not g.aware and g.friendly and g != gameplay.actors.officer:      # a bouncer, not a mission guard
			var d := g.global_position.distance_to(pp)
			if d < bd:
				bd = d
				best = g
	return best


## The spot USE would act on: {spot, prompt, near (distance / reach)} or {}.
func best(pp: Vector3) -> Dictionary:
	if busy_with != &"":
		return {"spot": _spot, "prompt": Tr.t(LABELS[&"stand" if busy_with == &"sit" else &"stop"]), "near": 0.0}
	if not crack.is_empty():
		return {"spot": {"deed": &"cracking"}, "prompt": Tr.t("CRACKING  %d%%" % int(100.0 * float(crack["t"]) / CRACK_SECS)), "near": 0.0}
	var found := {}
	var bd := 1.0
	var raw := 1.0
	for s in spots:
		if s["used"]:
			continue
		var p: Vector3 = s["pos"]
		var d := Vector2(p.x - pp.x, p.z - pp.z).length() / REACH
		var w := d
		if d < 1.0 and s["deed"] in [&"lift_up", &"lift_down", &"vault", &"car", &"rob"]:
			w = d * 0.3                                         # among the things to do, the room's one big thing wins over a screen or a chair beside it
		if d < 1.0 and w < bd:
			bd = w
			raw = d
			found = s
	if found.is_empty():
		return {}
	return {"spot": found, "prompt": Tr.t(LABELS[found["deed"]]), "near": raw}          # against the door and the vendor the true distance counts


func count(deed: StringName) -> int:
	var n := 0
	for s in spots:
		if s["deed"] == deed:
			n += 1
	return n


## Do the deed of `spot` (the USE button). True when something happened.
func perform(spot: Dictionary) -> bool:
	var p := Game.player as Player
	if p == null or spot.is_empty():
		return false
	if busy_with != &"":
		_release_hero()
		return true
	var deed: StringName = spot["deed"]
	var prog := Game.progress as Progress
	var ok := true
	match deed:
		&"sit", &"dance":
			_take_hero(spot, deed)
		&"watch":
			Game.say(NEWS[_rng.randi() % NEWS.size()], 3.5)
			Sfx.play(&"radio_static", -18.0)
		&"drink":
			if _pay(DRINK_PRICE):
				p.heal(25.0)
				Game.say("DRINK  +25 HP", 1.6)
			else:
				ok = false
		&"heal":
			if p.hp >= p.max_hp:
				Game.say("YOU ARE NOT HURT", 1.4)
				ok = false
			elif _pay(HEAL_PRICE):
				p.heal(p.max_hp)
				Game.say("PATCHED UP", 1.6)
			else:
				ok = false
		&"wash":
			p.heal(10.0)
			Game.say("FRESHENED UP  +10 HP", 1.6)
		&"rest":
			p.heal(p.max_hp)
			p.add_energy(p.max_energy)
			Game.quiet = maxf(Game.quiet, 30.0)
			Game.heat = maxf(Game.heat - 1.0, 0.0)
			Game.say("YOU RESTED  FULL HEALTH, THE TRAIL COOLS", 2.4)
		&"clothes":
			ok = _change_clothes()
		&"hack":
			var cr := _rng.randi_range(HACK_CREDITS[0], HACK_CREDITS[1])
			_earn(cr)
			Sfx.play(&"ui_confirm")
			if _rng.randf() < 0.3:
				_crime(0.6, "TRACE  THE AUTHORITY HAS YOUR SIGNAL", false)
			else:
				Game.say("HACKED  +%d CR" % cr, 1.8)
			spot["used"] = true
		&"records":
			if Game.heat <= 0.0:
				Game.say("YOUR RECORD IS CLEAN", 1.6)
				ok = false
			else:
				Game.heat = maxf(Game.heat - 2.0, 0.0)
				Game.say("RECORD WIPED  WANTED DOWN", 2.0)
				_provoke_guards()
				spot["used"] = true
		&"rob":
			var cr := _rng.randi_range(ROB_CREDITS[0], ROB_CREDITS[1])
			_earn(cr)
			var v := gameplay.actors.vendor
			if v != null:
				v.hands_up = true
			Game.say("HANDS UP  +%d CR" % cr, 2.0)
			_crime(1.2, "THE CLERK HIT THE ALARM", true)
			spot["used"] = true
		&"cracking":
			ok = false                                         # the drill is running: stay beside it
		&"vault":
			crack = {"spot": spot, "t": 0.0, "tick": 0.0}
			if not done_log.has(&"vault"):                      # a second start in the same visit rings no second alarm
				_crime(2.2, "BANK ALARM  HOLD THE VAULT UNTIL IT OPENS", true)
				_provoke_guards()
		&"cell":
			_earn(80)
			Game.say("LOCK BROKEN  THE PRISONER OWES YOU  +80 CR", 2.4)
			_crime(1.0, "JAILBREAK", true)
			_provoke_guards()
			spot["used"] = true
		&"fight":
			_provoke_guards()
			_scare(12.0)
			Game.add_heat(0.6)
			Game.say("FIGHT!", 1.4)
		&"play":
			if _pay(PLAY_PRICE):
				var score := _rng.randi_range(10, 99) * 100
				if score >= 6500:
					_earn(PLAY_WIN)
					Game.say("SCORE %d  HIGH SCORE! +%d CR" % [score, PLAY_WIN], 2.4)
				else:
					Game.say("SCORE %d  SO CLOSE" % score, 2.0)
			else:
				ok = false
		&"lift_up":
			_ride(&"penthouse")
		&"lift_down":
			_ride(&"lobby")
		&"car":
			ok = _take_car()
			spot["used"] = ok
	if ok:
		done_log.append(deed)
		if ONCE.has(deed) and deed != &"vault":              # (the vault counts when it opens)
			emptied[_key(deed)] = Time.get_ticks_msec()
	return ok


func _pay(price: int) -> bool:
	var prog := Game.progress as Progress
	if prog == null or prog.spend(price):
		return true
	Game.say("NOT ENOUGH CREDITS", 1.4)
	Sfx.play(&"ui_back")
	return false


func _earn(n: int) -> void:
	if Game.progress is Progress:
		(Game.progress as Progress).add_credits(n)


func _scare(seconds: float) -> void:
	if is_instance_valid(people):
		people.scare(seconds)
	var p := (Game.player as Node3D).global_position
	for c in gameplay.actors.civilians:
		if c.active:
			c.flee_from(p)


func _provoke_guards() -> void:
	gameplay.actors.alert_all()


## A crime in a room: heat, the people react, and after ALARM_SECS the Authority comes in at the door.
func _crime(heat: float, line: String, loud: bool) -> void:
	Game.add_heat(heat)
	Game.say(line, 2.4)
	hot_t = HOT_SECS
	if loud:
		Sfx.play(&"radio_glitch", -6.0)
		_scare(14.0)
		alarm_t = ALARM_SECS


func _authority_arrives() -> void:
	var a := gameplay.actors
	var n := clampi(int(ceil(Game.heat)), 1, 3)
	for i in n:
		a.call_in(&"operative" if i < 2 else &"striker")
	Game.say("THE AUTHORITY IS AT THE DOOR", 2.2)


func _change_clothes() -> bool:
	var prog := Game.progress as Progress
	if prog == null:
		return false
	var cos: Array = prog.achievements.cosmetics if prog.achievements != null else []
	var hero: HeroLook = prog.hero
	var looks: Array = []
	for sid: StringName in HeroLook.SUIT_ORDER:
		if hero.is_unlocked("suit:%s" % sid, cos):
			for i in HeroLook.scheme_count():
				if hero.is_unlocked("scheme:%d" % i, cos):
					looks.append([sid, i])
	if looks.size() < 2:
		Game.say("NOTHING ELSE TO WEAR  BUY A SUIT IN A CLOTHES SHOP", 2.4)
		return false
	var at := 0
	for k in looks.size():
		if looks[k][0] == hero.suit and looks[k][1] == hero.scheme:
			at = k
	var next: Array = looks[(at + 1) % looks.size()]
	hero.equip_suit(next[0], cos)
	hero.equip_scheme(next[1], cos)
	Sfx.play(&"ui_confirm")
	Game.say("WEARING %s  %s" % [HeroLook.SUITS[next[0]]["name"], HeroLook.SCHEMES[next[1]][0]], 2.0)
	return true


func _ride(to: StringName) -> void:
	var d: Dictionary = gameplay.door.duplicate()
	d["type"] = to
	Sfx.play(&"door_close", -4.0)
	Game.say("LIFT  %s" % InteriorData.title(to), 1.8)
	gameplay.ride_to(d)


func _take_car() -> bool:
	var vm: Object = Game.vehicles if is_instance_valid(Game.vehicles) else null
	if vm == null:
		return false
	gameplay.car_waiting = &"muscle"
	Game.say("THE CAR IS YOURS  IT WAITS AT THE DOOR", 2.6)
	return true


# --- the hero sits / dances ------------------------------------------------------------------------------------------------

func _take_hero(spot: Dictionary, deed: StringName) -> void:
	var p := Game.player as Player
	_spot = spot
	busy_with = deed
	busy_t = 0.0
	p.control_hold = true
	p.velocity = Vector3.ZERO
	var at: Vector3 = spot["pos"]
	var yaw := float(spot["yaw"]) if deed == &"sit" else p.yaw + PI
	_back = p.global_position
	var floor_at := Vector3(at.x, p.global_position.y, at.z)
	if deed == &"sit":                                      # the camera goes with him to the chair (it followed the spot he stood on, and the seated hero was out of the picture)
		p.teleport_to(floor_at)
		if is_instance_valid(people):
			people.make_room(floor_at, true)                  # whoever sat there gives up the chair
		p.yaw = yaw
		p.camera_rig.reset_view(yaw + 0.5, -0.3)
		p.camera_rig.snap()
	if p.body != null:
		p.body.set(&"room_pose", {"mode": deed, "at": floor_at, "yaw": yaw, "seat_y": float(spot["seat_y"])})
	Game.say("SITTING  USE TO STAND" if deed == &"sit" else "DANCING  USE TO STOP", 2.0)


func _hold_hero(delta: float) -> void:
	var p := Game.player as Player
	if p == null:
		return
	p.control_hold = true
	var moved := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.3).length() > 0.3
	var hit := p.hp < p.max_hp * 0.3
	if (moved and busy_t > 0.5) or hit:
		_release_hero()
		return
	if busy_with == &"sit":
		p.heal(3.0 * delta)
	elif busy_with == &"dance" and busy_t > 6.0:
		busy_t = 0.0
		p.add_energy(25.0)
		Game.say("THE ROOM LOVES IT  +25 COHERENCE", 1.8)


func _release_hero() -> void:
	if busy_with == &"":
		return
	var was := busy_with
	busy_with = &""
	var p := Game.player as Player
	if p != null:
		p.control_hold = false
		if is_instance_valid(people):
			people.make_room(Vector3.ZERO, false)
		if was == &"sit" and _back != Vector3.INF and InteriorGameplay.active and p.global_position.distance_to(_back) < 6.0:
			p.teleport_to(_back)
		_back = Vector3.INF
		if p.body != null:
			p.body.set(&"room_pose", {})
