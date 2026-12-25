class_name SnakeWebs
extends Node3D
## w149-freedom: THE WEBS OF THE SNAKE TYPES. A web is a disc of living thread that sticks to a wall, the street, a car or an enemy and does what its type does to whatever touches it
## (SnakeSpecies.touch): a foe who walks into it (or comes near a web on a wall) is caught and bitten, a car that drives in is grabbed, and a shot of the hero into a web bursts it over everyone near.
##   add(pos, normal, radius, id, {life, ground, host, src})   a web on a surface; `ground` lays it on the street under `pos`; `host` (a car) carries it along
##   stick(en, id, secs)      WEB SHOT on an enemy: held, disarmed and bitten; stick_mark() is only the picture of a bite on a body
##   shot_at(hit)             the hero's round landed in a web: it bursts
## ONE MultiMesh of a 60 triangle disc for all of them (assets/shaders/snake_web.gdshader draws the eight thread patterns), hidden while no web is out: an idle street pays nothing.
## Caps LOW 8 / MED 12 / HIGH 16 discs; the oldest gives way. Counters: laid, caught, cars, bursts, torn; by_id[id].

const SHADER := preload("res://assets/shaders/snake_web.gdshader")
const CAPS: Array[int] = [8, 12, 16]
const HOLD := 1.6
const GAP := 1.4                                      ## seconds before one web bites the same foe again
const HITS := 7                                       ## bites before a web tears

var sp: SnakeSpecies
var list: Array[Dictionary] = []
var laid := 0
var caught := 0
var cars := 0
var bursts := 0
var torn := 0
var by_id: Dictionary = {}
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _t := 0.0
var _rq := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rq.collision_mask = Game.L_WORLD
	process_priority = 112


func clear() -> void:
	list.clear()
	_sync()


static func disc() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	v.append(Vector3(0.0, 0.0, 0.14))
	uv.append(Vector2.ZERO)
	for ring in 3:
		var r := float(ring + 1) / 3.0
		for s in 12:
			var a := TAU * float(s) / 12.0
			v.append(Vector3(cos(a) * r, sin(a) * r, 0.14 * (1.0 - r * r)))
			uv.append(Vector2(cos(a), sin(a)) * r)
	for s in 12:
		var n := (s + 1) % 12
		ix.append_array([0, 1 + s, 1 + n])
		for ring in 2:
			var a0 := 1 + ring * 12
			var b0 := a0 + 12
			ix.append_array([a0 + s, b0 + s, b0 + n, a0 + s, b0 + n, a0 + n])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _build() -> void:
	if _mmi != null:
		return
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = disc()
	_mm.instance_count = CAPS[2]
	_mm.visible_instance_count = 0
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "Draw"
	_mmi.multimesh = _mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.custom_aabb = SnakeSwarm.FAR_AABB
	var m := ShaderMaterial.new()
	m.shader = SHADER
	_mmi.material_override = m
	add_child(_mmi)


func cap() -> int:
	return CAPS[clampi(Game.quality, 0, 2)]


func _sync() -> void:
	if _mmi != null:
		_mmi.visible = not list.is_empty()
	set_process(not list.is_empty())


func add(pos: Vector3, normal: Vector3, radius: float, id: StringName, o: Dictionary = {}) -> Dictionary:
	_build()
	var n := normal.normalized() if normal.length() > 0.1 else Vector3.UP
	if bool(o.get("ground", false)):
		_rq.from = pos + Vector3.UP * 1.2
		_rq.to = pos + Vector3.DOWN * 8.0
		var r := get_world_3d().direct_space_state.intersect_ray(_rq)
		if not r.is_empty():
			pos = r["position"]
			n = r["normal"]
	while list.size() >= cap():
		var at := 0
		for i in list.size():                                     # the picture on a body gives way first, a standing trap last
			if bool(list[i]["mark"]):
				at = i
				break
			if not bool(list[i].get("keep", false)) and bool(list[at].get("keep", false)):
				at = i
		list.remove_at(at)
	var host := o.get("host") as Node3D
	var w := {"id": id, "pos": pos, "n": n, "radius": radius, "life": float(o.get("life", 12.0)), "age": 0.0, "host": host, "mark": bool(o.get("mark", false)), "keep": bool(o.get("keep", false)), "still": bool(o.get("still", false)), "had_host": host != null,
		"seen": {}, "hits": 0, "seed": randf() * 10.0, "flash": 1.0, "src": StringName(o.get("src", &"web")), "local": host.global_transform.affine_inverse() * pos if host != null else Vector3.ZERO,
		"local_n": host.global_basis.inverse() * n if host != null else n}
	list.append(w)
	if not bool(w["mark"]):
		laid += 1
		by_id[id] = int(by_id.get(id, 0)) + 1
	_sync()
	return w


## A web where a line bites: it lies on the wall behind the point (a short ray along the line), or faces the line.
func add_facing(pos: Vector3, back: Vector3, radius: float, id: StringName, o: Dictionary = {}) -> Dictionary:
	_rq.from = pos + back * 0.6
	_rq.to = pos - back * 0.8
	var r := get_world_3d().direct_space_state.intersect_ray(_rq)
	if not r.is_empty():
		return add(r["position"], r["normal"], radius, id, o)
	return add(pos, back, radius, id, o)


func stick(en: Node3D, id: StringName, secs: float) -> void:
	add(SnakeAim.center_of(en), Vector3.UP, 1.05, id, {"life": secs + 0.4, "mark": true, "host": en, "src": &"web"})
	caught += 1
	by_id[id] = int(by_id.get(id, 0)) + 1
	laid += 1
	sp.war.holds.hold(en, secs, {"kind": &"net", "coils": 1, "color": SnakeBlasts.color_of(id), "pattern": SnakeSpecies.pattern_of(id), "disarm": true})
	sp.touch(en, 1.0, &"web_enemy", id)


func stick_mark(en: Node3D, id: StringName, secs: float) -> void:
	for w in list:
		if bool(w["mark"]) and w["host"] == en:
			w["life"] = maxf(float(w["life"]), float(w["age"]) + secs)
			if w["id"] != id:                                          # bitten by another type: the body wears the web of the last one
				w["id"] = id
				w["flash"] = 1.0
			return
	add(SnakeAim.center_of(en), Vector3.UP, 0.75, id, {"life": secs, "mark": true, "host": en})


func shot_at(hit: Vector3) -> bool:
	for w in list:
		if not bool(w["mark"]) and not bool(w["still"]) and float(w["age"]) > 0.4 and (w["pos"] as Vector3).distance_to(hit) < float(w["radius"]) + 0.2:
			burst(w)
			return true
	return false


## A web bursts: everyone within twice its radius is bitten, the threads fly.
func burst(w: Dictionary) -> void:
	list.erase(w)
	_sync()
	bursts += 1
	var pos: Vector3 = w["pos"]
	var id: StringName = w["id"]
	SnakeSpecies.motes(id, pos + (w["n"] as Vector3) * 0.4, 18, 1.8)
	Sfx.play_at(StringName("sn_%s_burst" % SnakeBlasts.VOICE[id]), pos, -4.0)
	for e: Node3D in Gear.living_enemies(get_tree()):
		if e.get(&"friendly") != true and SnakeAim.center_of(e).distance_to(pos) < float(w["radius"]) * 2.0 + 1.0:
			sp.touch(e, 1.0, &"web", id)


func _process(dt: float) -> void:
	if Game.state == &"paused":
		return
	var i := list.size() - 1
	while i >= 0:
		var w := list[i]
		w["age"] = float(w["age"]) + dt
		w["flash"] = maxf(0.0, float(w["flash"]) - dt * 2.5)
		var gone := float(w["age"]) >= float(w["life"])
		if bool(w["had_host"]):
			var raw: Variant = w["host"]
			if not is_instance_valid(raw) or not (raw as Node).is_inside_tree() or bool((raw as Node).get(&"dead")):
				gone = true
			else:
				var h := raw as Node3D
				w["pos"] = SnakeAim.center_of(h) if bool(w["mark"]) else h.global_transform * (w["local"] as Vector3)
				w["n"] = h.global_basis * (w["local_n"] as Vector3)
		if gone:
			list.remove_at(i)
		i -= 1
	_t -= dt
	if _t <= 0.0 and Game.is_playing():
		_t = 0.15
		_react()
	_sync()
	_draw_all()


## Who touches a web: in its plane within the radius, and near its surface (a web on a wall reaches 1.7 m into the street: the threads whip out).
func _react() -> void:
	if list.is_empty():
		return
	var foes := Gear.living_enemies(get_tree())
	var vehs: Array = get_tree().get_nodes_in_group(&"vehicle")
	var now := float(Time.get_ticks_msec()) * 0.001
	for w: Dictionary in list.duplicate():
		if bool(w["mark"]) or bool(w["still"]) or float(w["age"]) < 0.25:
			continue
		var n: Vector3 = w["n"]
		var pos: Vector3 = w["pos"]
		var rad := float(w["radius"])
		var seen: Dictionary = w["seen"]
		for e: Node3D in foes:
			if not is_instance_valid(e) or e.get(&"friendly") == true or w["host"] == e:
				continue
			var key := e.get_instance_id()
			if now < float(seen.get(key, 0.0)):
				continue
			var d := SnakeAim.center_of(e) - pos
			var up := d.dot(n)
			if absf(up) > 1.7 or (d - n * up).length() > rad + 0.4:
				continue
			seen[key] = now + GAP
			caught += 1
			w["hits"] = int(w["hits"]) + 1
			w["flash"] = 1.0
			sp.war.holds.hold(e, HOLD, {"kind": &"snare", "coils": 1, "color": SnakeBlasts.color_of(w["id"]), "pattern": SnakeSpecies.pattern_of(w["id"])})
			sp.touch(e, 1.0, &"web", w["id"])
			Sfx.play_at(StringName("sn_%s_web" % SnakeBlasts.VOICE[w["id"]]), pos, -5.0)
		for v: Node in vehs:
			var vn := v as Node3D
			if vn == null or not is_instance_valid(vn) or w["host"] == vn or vn == sp.p.vehicle or absf(float(vn.get(&"speed")) if vn.get(&"speed") != null else 0.0) < 1.0:
				continue
			var vk := vn.get_instance_id()
			if now < float(seen.get(vk, 0.0)):
				continue
			var vd := vn.global_position + Vector3(0.0, 0.7, 0.0) - pos
			var vu := vd.dot(n)
			if absf(vu) > 2.0 or (vd - n * vu).length() > rad + 1.6:
				continue
			seen[vk] = now + GAP * 2.0
			cars += 1
			w["hits"] = int(w["hits"]) + 2
			w["flash"] = 1.0
			sp.touch_car(vn, 1.0, w["id"])
		if int(w["hits"]) >= HITS:
			torn += 1
			w["life"] = minf(float(w["life"]), float(w["age"]) + 0.3)


func _draw_all() -> void:
	if _mm == null:
		return
	var n := mini(list.size(), _mm.instance_count)
	var cam := Game.camera
	var cp: Vector3 = cam.global_position if is_instance_valid(cam) else Vector3.UP * 100.0
	for i in n:
		var w := list[i]
		var pos: Vector3 = w["pos"]
		var nn: Vector3 = w["n"]
		if bool(w["mark"]):                                        # on a body the web wraps the side the camera sees
			nn = (cp - pos).normalized()
			pos += nn * 0.45
		nn = nn.normalized() if nn.length() > 0.1 else Vector3.UP
		var x := nn.cross(Vector3.UP)
		x = x.normalized() if x.length() > 0.1 else Vector3.RIGHT
		var y := nn.cross(x)
		var age := float(w["age"])
		var grow := 1.0 - pow(1.0 - clampf(age / 0.22, 0.0, 1.0), 3.0)
		var fade := clampf((float(w["life"]) - age) / 0.35, 0.0, 1.0)
		var r := float(w["radius"]) * maxf(grow, 0.05)
		_mm.set_instance_transform(i, Transform3D(Basis(x * r, y * r, nn), pos + nn * 0.05))
		var c := SnakeBlasts.color_of(w["id"])
		_mm.set_instance_color(i, Color(c.r, c.g, c.b, fade))
		_mm.set_instance_custom_data(i, Color(float(SnakeSpecies.pattern_of(w["id"])), float(w["seed"]), float(w["flash"]), float(w["radius"])))
	_mm.visible_instance_count = n
