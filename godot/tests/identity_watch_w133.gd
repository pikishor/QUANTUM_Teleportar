extends RefCounted
## w133-identity (owner round 8: "cars keep on changing in between the colors and type and models ... suddenly a car should not become something else", "same with plane etc").
## An OBSERVER of what is drawn, frame by frame: every car-like thing on screen (the near-car MultiMeshes as drawn = near, road and parked cars, LO and HI mesh; the real
## VehicleManager vehicles that are visible), every air-traffic model, every crowd person and every skinned citizen actor. Each one becomes a TRACK; a track carries its
## identity (kind, colour, look) and is followed from frame to frame (cars by position with a velocity guess, so a hand-over from the MultiMesh to a real Vehicle or from the
## LO to the HI mesh is the same track; flights by flight id; people by crowd slot, actor = the same person). When a track that is IN VIEW (in the camera frustum and within
## VIEW_R metres) changes kind or colour or look, that is an identity change: logged with both identities and both representations. It reads the game, it changes nothing.
## Representation switches that keep the identity (LO -> HI mesh, MultiMesh -> real car of the same kind and paint) are counted as `swaps` only.

const VIEW_R := 400.0
const COL_TOL := 0.06                   ## max channel difference of two paints that are "the same colour"
const LOST_KEEP := 0.45                 ## s a car track that is not seen is kept (culling flicker, a frame of hand-over)
const NEAR_KINDS: Array[StringName] = [&"sedan", &"compact", &"suv", &"van", &"taxi", &"sport", &"pickup", &"truck", &"bus", &"interceptor", &"ambulance", &"delivery"]
const PAINT8: Array[Color] = [Color(0.56, 0.20, 0.24), Color(0.30, 0.42, 0.56), Color(0.78, 0.66, 0.44), Color(0.30, 0.52, 0.48),
		Color(0.42, 0.38, 0.60), Color(0.66, 0.67, 0.71), Color(0.68, 0.40, 0.26), Color(0.15, 0.18, 0.30)]

var tree: SceneTree
var changes: Array[Dictionary] = []     ## {t, cls, what, from, to, at, d}
var swaps := {}                         ## "near->real" -> n
var vanish := 0                         ## tracks that ended in view with no successor (pop-out: w133-popin's subject, counted for the log)
var appear := 0                         ## tracks that started in view with no predecessor
var samples := 0
var frames := 0
var tracked := {}                       ## cls -> distinct tracks seen in view
var clock := 0.0
var _cars: Array[Dictionary] = []       ## {pos, vel, kind, col, look, rep, seen_t, inview, id}
var _next_id := 0
var _flights := {}                      ## flight id -> {kind, col, rep}
var _node_paint := {}                   ## aircraft model instance id -> the paint of the flight it was first seen with (its built livery)
var _people := {}                       ## crowd slot -> {look, rep}
var _real_seen := {}                    ## Vehicle instance id -> true while in the manager's list (a re-activation is a new car)
var cam: Camera3D


func _init(t: SceneTree) -> void:
	tree = t


## The paint the near-car shader draws for kind index `k`, paint index `pi` (assets/shaders/prop_nearcar_common.gdshaderinc near_paint, mirrored here so the observer works on old code).
static func near_colour(k: int, pi: int) -> Color:
	var p := PAINT8[pi & 7]
	match k:
		4: p = Color(0.86, 0.62, 0.08)
		7: p = Color(0.56, 0.58, 0.6) if (pi & 1) == 0 else Color(0.68, 0.7, 0.72)
		8: p = Color(0.78, 0.5, 0.18) if (pi & 1) == 0 else Color(0.28, 0.5, 0.62)
		9: p = Color(0.14, 0.19, 0.34)
		10: p = Color(0.74, 0.75, 0.78)
		11: p = Color(0.3, 0.42, 0.56) if pi % 3 == 0 else Color(0.7, 0.72, 0.75)
		6: p = PAINT8[(pi + 2) & 7] * 0.9
	return Color(p.r, p.g, p.b, 1.0)


static func same_col(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= COL_TOL and absf(a.g - b.g) <= COL_TOL and absf(a.b - b.b) <= COL_TOL


func in_view(p: Vector3) -> bool:
	if cam == null or not is_instance_valid(cam):
		return false
	if cam.global_position.distance_to(p) > VIEW_R:
		return false
	return cam.is_position_in_frustum(p + Vector3(0.0, 0.8, 0.0))


func _note(cls: String, what: String, a: String, b: String, at: Vector3) -> void:
	var d := cam.global_position.distance_to(at) if cam != null else -1.0
	changes.append({"t": snappedf(clock, 0.01), "cls": cls, "what": what, "from": a, "to": b, "at": at.snapped(Vector3(0.1, 0.1, 0.1)), "d": snappedf(d, 0.1)})


func _swap(key: String) -> void:
	swaps[key] = int(swaps.get(key, 0)) + 1


func _seen(cls: String) -> void:
	tracked[cls] = int(tracked.get(cls, 0)) + 1


# --- sampling -----------------------------------------------------------------------------------------------------------------

## Every car-like thing drawn now: [{pos, kind, col, look, rep}]
func _car_samples() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var nt := NearTraffic.instance
	if nt != null and nt.mm != null:
		for pass_i in 2:
			var mm: MultiMesh = nt.mm if pass_i == 0 else nt.mm_hi
			if mm == null:
				continue
			if pass_i == 1 and (nt.hi_node == null or not nt.hi_node.visible):
				continue
			var n := mm.visible_instance_count
			if n <= 0:
				continue
			var buf := mm.buffer
			for k in n:
				var o := k * 16
				if o + 15 >= buf.size():
					break
				var sc := Vector2(buf[o], buf[o + 2]).length()
				if sc < 0.5:
					continue                                           # a car still growing in (spawn fade): not a settled identity yet
				var kind := int(buf[o + 13] + 0.5)
				var pi := int(buf[o + 12] + 0.5)
				out.append({"pos": Vector3(buf[o + 3], buf[o + 7], buf[o + 11]), "kind": String(NEAR_KINDS[clampi(kind, 0, 11)]), "col": near_colour(kind, pi),
						"look": "plain", "rep": "mm_hi" if pass_i == 1 else "mm"})
	var vm := Game.vehicles as VehicleManager
	if vm != null:
		var now := {}
		for v in vm.list:
			if not is_instance_valid(v) or not v.active or v.visual == null:
				continue
			var id := v.get_instance_id()
			now[id] = true
			if not v.is_visible_in_tree():
				continue
			var col := _vehicle_colour(v)
			out.append({"pos": v.global_position, "kind": String(v.kind), "col": col, "look": _vehicle_look(v), "rep": "real", "vid": id,
					"fresh": not _real_seen.has(id)})
		_real_seen = now
	return out


static func _vehicle_colour(v: Vehicle) -> Color:
	var vis := v.visual
	if vis.v2 != null:
		var c := vis.v2.base_color
		return Color(c.r, c.g, c.b, 1.0)
	var b: Color = vis.get(&"_base_col")
	return Color(b.r / maxf(VehicleSpecs.PAINT_GAIN, 0.001), b.g / maxf(VehicleSpecs.PAINT_GAIN, 0.001), b.b / maxf(VehicleSpecs.PAINT_GAIN, 0.001), 1.0)


static func _vehicle_look(v: Vehicle) -> String:
	if v.wreck:
		return "wreck"
	if v.visual.v2 != null and int(v.visual.v2.get(&"_livery")) != 0 and int(v.visual.v2.get(&"_livery")) != int(v.spec.get("livery", 0)):
		return "livery%d" % int(v.visual.v2.get(&"_livery"))                  # a random livery (racing stripes), not the kind's own (the taxi's)
	return "plain"


func _car_ident(s: Dictionary) -> String:
	var c: Color = s["col"]
	return "%s (%.2f %.2f %.2f) %s [%s]" % [s["kind"], c.r, c.g, c.b, s["look"], s["rep"]]


func _same_car(a: Dictionary, b: Dictionary) -> String:
	if a["kind"] != b["kind"]:
		return "kind"
	if not same_col(a["col"], b["col"]):
		return "colour"
	if a["look"] != b["look"] and not (a["look"] == "wreck" or b["look"] == "wreck"):
		return "look"
	return ""


func _step_cars(dt: float) -> void:
	var cur := _car_samples()
	samples += cur.size()
	# grid of the current samples
	var grid := {}
	for i in cur.size():
		var p: Vector3 = cur[i]["pos"]
		var key := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
		if not grid.has(key):
			grid[key] = []
		(grid[key] as Array).append(i)
	var pairs: Array = []
	for ti in _cars.size():
		var t: Dictionary = _cars[ti]
		var age := clock - float(t["seen_t"])
		var pred: Vector3 = (t["pos"] as Vector3) + (t["vel"] as Vector3) * age
		var gate := 1.0 + (t["vel"] as Vector3).length() * maxf(dt, age) * 0.6
		gate = minf(gate, 3.2)
		var key := Vector2i(floori(pred.x / 8.0), floori(pred.z / 8.0))
		for gx in range(-1, 2):
			for gz in range(-1, 2):
				var cell: Array = grid.get(key + Vector2i(gx, gz), [])
				for si: int in cell:
					var s: Dictionary = cur[si]
					var sp: Vector3 = s["pos"]
					var d := Vector2(sp.x - pred.x, sp.z - pred.z).length() + absf(sp.y - pred.y) * 0.5
					if d > gate:
						continue
					if s.has("vid") and t.has("vid") and int(s["vid"]) == int(t["vid"]) and not bool(s.get("fresh", false)):
						d -= 10.0                                        # the same live Vehicle: always itself
					elif s.has("vid") and t.has("vid") and int(s["vid"]) != int(t["vid"]):
						continue                                         # two different real cars are never one track
					pairs.append([d, ti, si])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var t_used := {}
	var s_used := {}
	for pr: Array in pairs:
		var ti: int = pr[1]
		var si: int = pr[2]
		if t_used.has(ti) or s_used.has(si):
			continue
		t_used[ti] = true
		s_used[si] = true
		var t: Dictionary = _cars[ti]
		var s: Dictionary = cur[si]
		var vis := in_view(s["pos"]) or bool(t["inview"])
		var why := _same_car(t, s)
		if why != "" and vis:
			_note("car", why, _car_ident(t), _car_ident(s), s["pos"])
		elif t["rep"] != s["rep"] and vis:
			_swap("%s->%s" % [t["rep"], s["rep"]])
		var age := maxf(clock - float(t["seen_t"]), 0.001)
		var nv := ((s["pos"] as Vector3) - (t["pos"] as Vector3)) / age
		nv.y = 0.0
		if nv.length() > 40.0:
			nv = Vector3.ZERO
		t["vel"] = (t["vel"] as Vector3).lerp(nv, 0.5)
		t["pos"] = s["pos"]
		t["kind"] = s["kind"]
		t["col"] = s["col"]
		t["look"] = s["look"]
		t["rep"] = s["rep"]
		t["seen_t"] = clock
		t["inview"] = in_view(s["pos"])
		if s.has("vid"):
			t["vid"] = s["vid"]
		else:
			t.erase("vid")
	# lost tracks
	var keep: Array[Dictionary] = []
	for ti in _cars.size():
		var t: Dictionary = _cars[ti]
		if t_used.has(ti) or clock - float(t["seen_t"]) <= LOST_KEEP:
			keep.append(t)
		elif bool(t["inview"]):
			vanish += 1
	_cars = keep
	for si in cur.size():
		if s_used.has(si):
			continue
		var s: Dictionary = cur[si]
		var nt := {"pos": s["pos"], "vel": Vector3.ZERO, "kind": s["kind"], "col": s["col"], "look": s["look"], "rep": s["rep"], "seen_t": clock, "inview": in_view(s["pos"]), "id": _next_id}
		if s.has("vid"):
			nt["vid"] = s["vid"]
		_next_id += 1
		if bool(nt["inview"]):
			appear += 1
			_seen("car")
		_cars.append(nt)


func _step_flights() -> void:
	var at := AirTraffic.instance
	if at == null or not is_instance_valid(at):
		return
	for f: AirTraffic.Flight in at.flights:
		var rep := ""
		var kind := String(f.kind)
		var col := -1
		var pos := Vector3.INF
		if f.vehicle != null and is_instance_valid(f.vehicle) and f.vehicle.is_visible_in_tree():
			rep = "real"
			kind = String(f.vehicle.kind)
			var c := _vehicle_colour(f.vehicle)
			col = -2
			pos = f.vehicle.global_position
			var key := "%s %.2f %.2f %.2f" % [kind, c.r, c.g, c.b]
			_flight_seen(f, rep, kind, key, pos)
			continue
		if f.node != null and is_instance_valid(f.node) and f.node.is_visible_in_tree():
			rep = "model"
			kind = String(f.node_kind())
			var nid := f.node.get_instance_id()
			if not _node_paint.has(nid):
				_node_paint[nid] = f.paint
			col = int(_node_paint[nid])
			pos = f.node.global_position
			var pal: Array = VehicleSpecs.PALETTES.get(StringName(kind), [Color(0.86, 0.87, 0.9)])
			var c2: Color = pal[col % pal.size()]
			_flight_seen(f, rep, kind, "%s %.2f %.2f %.2f" % [kind, c2.r, c2.g, c2.b], pos)
		else:
			var prev: Dictionary = _flights.get(f.id, {})
			if not prev.is_empty():
				prev["inview"] = false


func _flight_seen(f: AirTraffic.Flight, rep: String, kind: String, ident: String, pos: Vector3) -> void:
	var prev: Dictionary = _flights.get(f.id, {})
	var vis := in_view(pos)
	if not prev.is_empty() and bool(prev.get("inview", false)) and vis and bool(prev.get("live", false)):    # (a flight that changed while nobody saw it is a new aircraft: its next lap)
		if prev["ident"] != ident:
			_note("air", "kind" if not String(prev["ident"]).begins_with(kind + " ") else "colour", "%s [%s]" % [prev["ident"], prev["rep"]], "%s [%s]" % [ident, rep], pos)
		elif prev["rep"] != rep:
			_swap("air %s->%s" % [prev["rep"], rep])
	if vis and (prev.is_empty() or not bool(prev.get("inview", false))):
		_seen("air")
	_flights[f.id] = {"ident": ident, "rep": rep, "inview": vis, "live": true}


func _step_people() -> void:
	var city := tree.root.find_child("Ambient", true, false)
	if city == null or city.get(&"crowd") == null:
		for n in tree.root.find_children("*", "Node3D", true, false):
			if n.get(&"crowd") != null and n.get(&"near_traffic") != null:
				city = n
				break
	if city == null:
		return
	var crowd: RefCounted = city.get(&"crowd")
	if crowd == null:
		return
	var actors := {}
	var ca := tree.root.find_child("CitizenActors", true, false)
	if ca != null:
		for s: Dictionary in ca.get(&"slots"):
			var root := s["root"] as Node3D
			if is_instance_valid(root) and root.is_visible_in_tree():
				actors[int(s["person"])] = "actor:%s:%d" % [str((s["variant"] as Dictionary).get("key", "?")) if s["variant"] is Dictionary else str(s["variant"]), root.get_instance_id()]
	var alive: PackedByteArray = crowd.get(&"_alive")
	var hide: PackedByteArray = crowd.get(&"_hide")
	var seeds: PackedFloat32Array = crowd.get(&"_seed")
	var r: float = crowd.get(&"radius")
	var c := cam.global_position if cam != null else Vector3.ZERO
	for i in int(crowd.get(&"count")):
		var p: Vector3 = crowd.person_position(i)
		var look := ""
		var rep := ""
		if actors.has(i):
			look = actors[i]
			rep = "actor"
		elif alive[i] != 0 and hide[i] == 0 and Vector2(p.x - c.x, p.z - c.z).length() < r:
			look = "crowd:%.3f" % seeds[i]
			rep = "crowd"
		var prev: Dictionary = _people.get(i, {})
		if look == "":
			if not prev.is_empty():
				if bool(prev["inview"]):
					vanish += 1
				_people.erase(i)
			continue
		var vis := in_view(p)
		if prev.is_empty():
			if vis:
				appear += 1
				_seen("person")
		elif (vis or bool(prev["inview"])):
			var jump := (prev["pos"] as Vector3).distance_to(p) > 4.0
			if jump:
				if bool(prev["inview"]):
					vanish += 1
				if vis:
					appear += 1
					_seen("person")
			elif prev["look"] != look:
				_note("person", "look", "%s" % prev["look"], "%s" % look, p)
		_people[i] = {"look": look, "rep": rep, "pos": p, "inview": vis}


## One observation (call once a frame, after the game's process step).
func step(dt: float) -> void:
	cam = Game.camera if is_instance_valid(Game.camera) else tree.root.get_viewport().get_camera_3d()
	if cam == null:
		return
	clock += dt
	frames += 1
	_step_cars(dt)
	_step_flights()
	_step_people()


func count(cls := "") -> int:
	var n := 0
	for c in changes:
		if cls == "" or c["cls"] == cls:
			n += 1
	return n


func report(tag: String, max_lines := 40) -> String:
	var by := {}
	for c in changes:
		var k := "%s/%s %s -> %s" % [c["cls"], c["what"], String(c["from"]).get_slice(" [", 1).trim_suffix("]"), String(c["to"]).get_slice(" [", 1).trim_suffix("]")]
		by[k] = int(by.get(k, 0)) + 1
	var s := "IDENTITY %s: frames %d, %.0f s, changes in view %d (car %d, air %d, person %d), tracks in view %s, swaps %s, vanish %d, appear %d\n" % [tag, frames, clock, changes.size(),
			count("car"), count("air"), count("person"), str(tracked), str(swaps), vanish, appear]
	s += "  by cause: %s\n" % str(by)
	var n := 0
	for c in changes:
		if n >= max_lines:
			break
		n += 1
		s += "  t=%.1f %s %s: %s  ->  %s at %s (%.0f m)\n" % [c["t"], c["cls"], c["what"], c["from"], c["to"], str(c["at"]), c["d"]]
	return s
