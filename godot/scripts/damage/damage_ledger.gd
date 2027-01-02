class_name DamageLedger
extends RefCounted
## w150-fire: THE RECORD OF DAMAGE THAT STAYS. Every scorch, crack, broken window, breach, crater, spall, bullet mark, broken prop and wreck is kept here, per 64 m city cell, bounded, and written to
## user://damage.cfg (the demo has its own copy through ProfileFiles). DamageKeeper draws the nearest of it. NEW GAME (ProfileFiles.wipe_side) and REPAIR CITY clear it.
## Bounds: MAX_CELL marks per cell, MAX_MARKS in all, MAX_WRECKS wrecks. A new mark on top of one of its kind is merged into it; when a list is full the smallest, oldest mark of the MOST
## NUMEROUS class goes, so a whole class is never dropped.

const SAVE := "user://damage.cfg"
const VERSION := 1
const CELL := 64.0
const MAX_CELL := 96
const MAX_MARKS := 3000
const MAX_WRECKS := 48
const STRIDE := 19                 ## floats of a saved mark: class, kind, seed, 12 of the transform, 4 of the colour
enum {C_SCORCH, C_CRACK, C_WINDOW, C_BREACH, C_CRATER, C_CHIP, C_BULLET}

## W150F_OLD=1: nothing is recorded (the wave 149 game, for the fail-first runs of tests/test_w150_damage_stays.gd).
static var on := OS.get_environment("W150F_OLD") != "1"
## A headless run (the test suite, one shared user://) writes nothing unless a test asks for it.
static var disk := DisplayServer.get_name() != "headless"

static var cells: Dictionary = {}          ## Vector2i -> Array of marks {c, k, s, x: Transform3D, col: Color, tw (not saved), n (serial)}
static var wrecks: Array[Dictionary] = []  ## {p: Vector3, h: float, k: StringName, tw}
static var props := PackedByteArray()      ## per Breakables prop: 0 standing, 1 broken, 2 burnt
static var down := {}                      ## w150-fire checker: street furniture and trees that were blown or driven over: Vector3i(x * 20, z * 20, class) -> the yaw they fell toward
const D_DETAIL := 0                        ## a street tree, a news box, a town's bin (StreetDetail)
const D_POLE := 1                          ## a lamp post, a signal (CityColliders)
const D_OTHER := 2                         ## a hydrant, a planter, a kiosk, a bench, a dumpster ...
const MAX_DOWN := 900
## w150 integration. Every USE room stands at the same spot of the world, so its marks carry the door they belong to: a hole shot in the bank is in the bank, not in every room of the city.
static var place := 0                      ## 0 the street and the walk-in buildings, else the door id + 1 of the USE room the hero is in (InteriorGameplay)
const ROOM_MAX := 400
static var rooms := {}                     ## smashed furniture and lamps of the walk-in towers: lot index -> {key: true} (TowerFloors.broken IS this dictionary: never assign a new one)
static var total := 0
static var revision := 0                   ## bumps on every change (the keeper redraws and saves)
static var _serial := 0
static var loaded_path := ""


static func forget() -> void:
	cells.clear()
	wrecks.clear()
	down.clear()
	props = PackedByteArray()
	rooms.clear()
	total = 0
	loaded_path = ""
	revision += 1


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


static func size_of(m: Dictionary) -> float:
	return (m["x"] as Transform3D).basis.x.length()


static func add(cls: int, kind: int, xf: Transform3D, col: Color, seed_v: float, twin: Array = []) -> void:
	if not on or not xf.origin.is_finite():
		return
	var key := cell_of(xf.origin)
	var list: Array = cells.get(key, [])
	var sz := xf.basis.x.length()
	var n := xf.basis.z.normalized()
	_serial += 1
	revision += 1
	for m: Dictionary in list:                       # the same place again: one mark, the bigger one
		if int(m["c"]) != cls or int(m.get("pl", 0)) != place:
			continue
		var mx: Transform3D = m["x"]
		if mx.origin.distance_to(xf.origin) < 0.45 * minf(sz, mx.basis.x.length()) and mx.basis.z.normalized().dot(n) > 0.9:
			if sz > mx.basis.x.length():
				m["x"] = xf
				m["k"] = kind
				m["col"] = col
			m["n"] = _serial
			m["tw"] = twin
			return
	list.append({"c": cls, "k": kind, "s": seed_v, "x": xf, "col": col, "tw": twin, "n": _serial, "pl": place})
	cells[key] = list
	total += 1
	if list.size() > MAX_CELL:
		_evict(list)
	if total > MAX_MARKS:
		var big: Array = list
		for l: Array in cells.values():
			if l.size() > big.size():
				big = l
		_evict(big)


static func _evict(list: Array) -> void:
	var count := {}
	for m: Dictionary in list:
		count[m["c"]] = int(count.get(m["c"], 0)) + 1
	var top := -1
	for c: int in count:
		if top < 0 or int(count[c]) > int(count[top]):
			top = c
	var best := -1
	var score := INF
	for i in list.size():
		var m: Dictionary = list[i]
		if int(m["c"]) != top:
			continue
		var s := size_of(m) + float(m["n"]) * 0.0005          # smallest first, among equals the oldest
		if s < score:
			score = s
			best = i
	if best >= 0:
		list.remove_at(best)
		total -= 1


static func add_wreck(p: Vector3, heading: float, kind: StringName, twin: Array = []) -> void:
	if not on or not p.is_finite():
		return
	revision += 1
	for i in range(wrecks.size() - 1, -1, -1):
		if (wrecks[i]["p"] as Vector3).distance_to(p) < 2.0:
			wrecks.remove_at(i)
	wrecks.append({"p": p, "h": heading, "k": kind, "tw": twin})
	while wrecks.size() > MAX_WRECKS:
		var count := {}
		for w: Dictionary in wrecks:
			count[w["k"]] = int(count.get(w["k"], 0)) + 1
		var top: StringName = wrecks[0]["k"]
		for k: StringName in count:
			if int(count[k]) > int(count[top]):
				top = k
		for i in wrecks.size():
			if wrecks[i]["k"] == top:
				wrecks.remove_at(i)
				break


static func down_key(at: Vector3, cls: int) -> Vector3i:
	return Vector3i(roundi(at.x * 20.0), roundi(at.z * 20.0), cls)


## Something that stood on the street at `at` lies there now, fallen toward `yaw`. Full: the oldest entry of the class that has the most makes room.
static func add_down(at: Vector3, cls: int, yaw: float) -> void:
	if not on:
		return
	down[down_key(at, cls)] = yaw
	revision += 1
	if down.size() > MAX_DOWN:
		var n := [0, 0, 0]
		for k: Vector3i in down:
			n[k.z] += 1
		var top := n.find(n.max())
		for k: Vector3i in down:
			if k.z == top:
				down.erase(k)
				break


static func set_prop(i: int, state: int, count: int) -> void:
	if not on or i < 0:
		return
	if props.size() < count:
		props.resize(count)
	if props[i] < state:
		props[i] = state
		revision += 1


## A thing smashed in a walk-in building: kept with the rest of the record (the buildings visited longest ago make room).
static func smash(lot: int, key: String) -> void:
	if not rooms.has(lot):
		if rooms.size() >= ROOM_MAX:
			rooms.erase(rooms.keys()[0])
		rooms[lot] = {}
	rooms[lot][key] = true
	revision += 1


## Marks within `range_m` of `p`, nearest first.
static func near(p: Vector3, range_m: float, small := 1.0e9) -> Array:          # `small`: how far bullet marks and chips count
	var out: Array = []
	var keys: Array = []
	var r := ceili(range_m / CELL)
	var c := cell_of(p)
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var l: Variant = cells.get(c + Vector2i(dx, dz))
			if l == null:
				continue
			for m: Dictionary in l:
				if int(m.get("pl", 0)) != place:
					continue
				var d := (m["x"] as Transform3D).origin.distance_squared_to(p)
				if d <= range_m * range_m and (d <= small * small or (int(m["c"]) != C_BULLET and int(m["c"]) != C_CHIP)):
					m["d"] = d
					keys.append([d, out.size()])
					out.append(m)
	keys.sort()                                # (the engine's own order on [distance, index]: a script callback per comparison cost 20 ms on a full record)
	var sorted: Array = []
	for k: Array in keys:
		sorted.append(out[k[1]])
	return sorted


static func count_class(cls: int) -> int:
	var n := 0
	for l: Array in cells.values():
		for m: Dictionary in l:
			if int(m["c"]) == cls:
				n += 1
	return n


static func wipe() -> void:
	var p := ProfileFiles.path(SAVE)
	forget()
	if disk:
		ProfileFiles.remove([p] as Array[String])


static func save_now() -> bool:
	if not on or not disk or not ProfileFiles.writable():
		return false
	var cf := ConfigFile.new()
	cf.set_value("damage", "version", VERSION)
	var data := PackedFloat32Array()
	var pls := PackedInt32Array()
	for l: Array in cells.values():
		for m: Dictionary in l:
			var x: Transform3D = m["x"]
			var col: Color = m["col"]
			data.append_array(PackedFloat32Array([m["c"], m["k"], m["s"], x.basis.x.x, x.basis.x.y, x.basis.x.z, x.basis.y.x, x.basis.y.y, x.basis.y.z,
				x.basis.z.x, x.basis.z.y, x.basis.z.z, x.origin.x, x.origin.y, x.origin.z, col.r, col.g, col.b, col.a]))
			pls.append(int(m.get("pl", 0)))
	cf.set_value("damage", "marks", data)
	cf.set_value("damage", "places", pls)
	cf.set_value("damage", "rooms", rooms)
	var w: Array = []
	for e: Dictionary in wrecks:
		var wp: Vector3 = e["p"]
		w.append([wp.x, wp.y, wp.z, e["h"], String(e["k"])])
	cf.set_value("damage", "wrecks", w)
	var dn := PackedFloat32Array()
	for k: Vector3i in down:
		dn.append_array(PackedFloat32Array([k.x, k.y, k.z, down[k]]))
	cf.set_value("damage", "down", dn)
	cf.set_value("damage", "props", props)
	return cf.save(ProfileFiles.path(SAVE)) == OK


## Reads the current profile's record (a missing or unreadable file, or an old save without one, is an undamaged city).
static func load_now() -> void:
	if not disk:
		return
	forget()
	loaded_path = ProfileFiles.path(SAVE)
	var cf := ConfigFile.new()
	if cf.load(loaded_path) != OK or int(cf.get_value("damage", "version", 0)) != VERSION:
		return
	var data: PackedFloat32Array = cf.get_value("damage", "marks", PackedFloat32Array())
	var pls: PackedInt32Array = cf.get_value("damage", "places", PackedInt32Array())
	for i in range(0, data.size() - STRIDE + 1, STRIDE):
		var x := Transform3D(Basis(Vector3(data[i + 3], data[i + 4], data[i + 5]), Vector3(data[i + 6], data[i + 7], data[i + 8]), Vector3(data[i + 9], data[i + 10], data[i + 11])),
			Vector3(data[i + 12], data[i + 13], data[i + 14]))
		var key := cell_of(x.origin)
		var list: Array = cells.get(key, [])
		_serial += 1
		list.append({"c": int(data[i]), "k": int(data[i + 1]), "s": data[i + 2], "x": x, "col": Color(data[i + 15], data[i + 16], data[i + 17], data[i + 18]), "tw": [], "n": _serial, "pl": pls[i / STRIDE] if i / STRIDE < pls.size() else 0})
		cells[key] = list
		total += 1
	for e: Array in cf.get_value("damage", "wrecks", []):
		wrecks.append({"p": Vector3(e[0], e[1], e[2]), "h": float(e[3]), "k": StringName(e[4]), "tw": []})
	var dn: PackedFloat32Array = cf.get_value("damage", "down", PackedFloat32Array())
	for i in range(0, dn.size() - 3, 4):
		down[Vector3i(roundi(dn[i]), roundi(dn[i + 1]), clampi(roundi(dn[i + 2]), 0, 2))] = dn[i + 3]
	props = cf.get_value("damage", "props", PackedByteArray())
	var rm: Variant = cf.get_value("damage", "rooms", {})
	if rm is Dictionary:
		rooms.merge(rm as Dictionary, true)
	revision += 1
