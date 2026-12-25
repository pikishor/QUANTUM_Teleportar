extends "res://tests/bot_w146_world_hero.gd"
## w147-models-anim film bot (score_w146 gap 1: "show it in LOW and HIGH frames and a short video"): the real main scene at 844x390, HUD off, 30 fps game time, every frame of a take saved
## as W144_OUT/<tag>_<view>_NNN.png; tools/w147_film.sh turns the takes into one mp4 and a frame strip per take. Views (W144_VIEWS=a,b for some):
##   hero_walk / hero_run / hero_sprint   the hero on the sidewalk at three stick strengths, camera beside him at knee height, travelling with him (planted feet against the paving)
##   terrace      the cafe terrace nearest the spawn, 3.2 m from the tables: people sit, talk, drink
##   people       the sidewalk crowd walking at the camera
##   cars         the avenue's traffic from the kerb
## W147_OLD=1: the wave 146 hero, people and cars.
const FILM := {"hero_walk": 48, "hero_run": 36, "hero_sprint": 36, "terrace": 75, "people": 60, "cars": 45}
const START := {"hero_walk": 60, "hero_run": 60, "hero_sprint": 70, "terrace": 210, "people": 90, "cars": 90}
const PUSH := {"hero_walk": 0.32, "hero_run": 0.8, "hero_sprint": 1.0}


var _cam := Transform3D.IDENTITY


func _init() -> void:
	VIEWS.clear()
	var only := OS.get_environment("W144_VIEWS")
	for v: String in FILM:
		if only == "" or only.split(",").has(v):
			VIEWS.append(v)


func _begin() -> void:
	super._begin()
	var p := Game.player as Player
	match String(VIEWS[_i]):
		"terrace":
			_find_terrace()
			var t := Vector3(-_terrace_n.z, 0.0, _terrace_n.x)
			p.teleport_to(_terrace + t * 9.0 + _terrace_n * 1.0 + Vector3(0.0, 0.5, 0.0))
		"people", "cars":
			p.teleport_to(Vector3(12.5, 0.5, 44.0))
		_:
			p.teleport_to(Vector3(12.5, 0.5, 84.0))


func step(t: float, d: float) -> bool:
	var p := Game.player as Player
	if p == null or Game.world == null or _i < 0 or _i >= VIEWS.size():
		return super.step(t, d)
	for n in Game.world.get_tree().root.find_children("*", "CanvasLayer", true, false):      # the HUD, and the radio's subtitle over it
		if n.get_script() == null or not String((n.get_script() as Script).resource_path).ends_with("atmosphere_post.gd"):      # w149: the grade of the picture stays: without it the films were brighter than the game
			(n as CanvasLayer).visible = false
	if Encounters.current != null:                                       # a quiet street: no fight walks into the take and scares everybody away
		Encounters.current.enabled = false
	(Game.enemies as EnemyManager).clear()
	_f += 1
	var v: String = VIEWS[_i]
	var at: int = START[v]
	if v.begins_with("hero"):
		if _f == 20:
			Input.action_press(&"move_forward", float(PUSH[v]))
			if v == "hero_sprint":
				Input.action_press(&"sprint")
		var b := p.body as Node3D
		var e := b.global_position + Vector3(-4.6, 0.85, -0.5)
		p.camera_rig.cine_set(Transform3D(Basis.looking_at(b.global_position + Vector3(0.0, 0.8, -0.35) - e, Vector3.UP), e), 48.0)
	elif v == "terrace":
		if _terrace == Vector3.INF:
			_find_terrace()
		var t2 := Vector3(-_terrace_n.z, 0.0, _terrace_n.x)
		var e2 := _terrace + t2 * 3.4 + _terrace_n * 1.5 + Vector3(0.0, 1.55, 0.0)
		if _f < 170:                                                     # nobody sits down in view (AmbientCrowd.spot_seen): look away first
			p.camera_rig.cine_set(Transform3D(Basis.looking_at(-t2 * -1.0 + Vector3(0.0, -0.1, 0.0), Vector3.UP), e2 + t2 * 5.0), 60.0)
		elif _f == 170:
			_cam = _pair(true, Transform3D(Basis.looking_at(_terrace + Vector3(0.0, 0.85, 0.0) - e2, Vector3.UP), e2))
			p.camera_rig.cine_set(_cam, 50.0)
		else:
			p.camera_rig.cine_set(_cam, 50.0)
	elif v == "people":
		var e3 := Vector3(12.6, 1.5, 40.0)
		if _f == 1 or _f == 80:
			_cam = _pair(false, Transform3D(Basis.looking_at(Vector3(11.3, 0.9, 28.0) - e3, Vector3.UP), e3))
		p.camera_rig.cine_set(_cam, 45.0)
	else:
		var e4 := Vector3(10.9, 2.1, 46.0)
		p.camera_rig.cine_set(Transform3D(Basis.looking_at(Vector3(3.0, 0.3, 26.0) - e4, Vector3.UP), e4), 55.0)
	var k := _f - at
	if k < 0:
		return false
	p.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%03d.png" % [_out, _tag, v, k])
	if k + 1 < int(FILM[v]):
		return false
	print("W147FILM ", v)
	_release()
	_i += 1
	_f = 0
	if _i >= VIEWS.size():
		Game.world.get_tree().quit()
		return true
	_begin()
	return false


## The camera on the best company near the player: two or more people at a table (3.4 m away, level with their heads), or the walkers with the most others about them (6 m ahead of them).
func _pair(sit: bool, fallback: Transform3D) -> Transform3D:
	var c = (Game.world as City).ambient.crowd
	var at := (Game.player as Player).global_position
	var best := -1
	var bs := 0.0
	var sp := (Game.world as City).get_world_3d().direct_space_state
	var out := fallback
	for i in c.count:
		if c._alive[i] == 0 or c._hide[i] != 0 or c.is_sitting(i) != sit or (not sit and (c._pin[i] != 0 or c._idle[i] > 0.0)):
			continue
		var q: Vector3 = c.person_position(i)
		if q.distance_to(at) > (40.0 if sit else 20.0):
			continue
		var mid := q
		var n := 1
		for j in c.count:
			if j != i and c._alive[j] != 0 and c.is_sitting(j) == sit and c.person_position(j).distance_to(q) < (2.2 if sit else 7.0):
				n += 1
				if sit:
					mid = (q + c.person_position(j)) * 0.5
		var f2: Vector2 = c._forward(i)
		var f := Vector3(f2.x, 0.0, f2.y)
		for side: float in [1.0, -1.0]:
			var e: Vector3 = mid + (f.cross(Vector3.UP) * side * 3.0 + f * 0.8 if sit else f * 5.0 + f.cross(Vector3.UP) * side * 1.2) + Vector3(0.0, 1.45, 0.0)
			var look := mid + Vector3(0.0, 0.95, 0.0)
			if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(e, look + Vector3(0.0, 0.3, 0.0), 1)).is_empty():
				continue
			var score := float(n) * (3.0 if sit else 1.0) - q.distance_to(at) * 0.02
			if score > bs:
				bs = score
				best = i
				out = Transform3D(Basis.looking_at(look - e, Vector3.UP), e)
	print("W147PAIR sit ", sit, " person ", best, " score ", bs)
	return out
