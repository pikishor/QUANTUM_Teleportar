extends RefCounted
## WAVE 133 INDEPENDENT REVIEW (agent w133-critic, owner round 8: "whenever I am roaming I see things popping up", rating 4/10 "are you even checking").
## The real main scene as a phone (Game.force_touch, reward cards on: CrateReveal._quiet = 0, 1200x540), REAL fingers only (tests/w116_fingers.gd: InputEventScreenTouch /
## InputEventScreenDrag through Input.parse_input_event in window coordinates): the hero walks the city streets by the stick and turns the view by a swipe, on LOW then MED.
## What the review found that both w133 builders left between them (identity: "vanish / appear is w133-popin's subject"; popin: "car and people swaps are w133-identity's"):
##   1. a pedestrian who re-entered the crowd ring was born IN VIEW 21-42 m from the camera (and grew out of the pavement; AmbientCrowd.VIEW_BIAS even preferred the view):
##      no re-spawn may land in the camera frustum within the ring; a stall / bench / stop spot is filled in view only beyond 0.6 of the ring, dissolving in (at least 80 % hidden at birth).
##   1b. people were cut at the ring's edge in one frame (no shrink: the crowd shader's lod_range_far is never set): a person in the last metre of the ring is at least half dissolved
##      (AmbientCrowd._fill -> INSTANCE_CUSTOM.w + 8 x steps, prop_crowd_core screen-door dither; a new person dissolves in over a second instead of growing).
##   2. a near street car that re-spawned was born IN VIEW (RESPAWN_MIN 0.55 x ring = 40 m, inside the 42 m draw radius) and grew in: no re-spawn in the frustum within the draw radius.
##   3. near, road and parked street cars (one shared MultiMesh) were cut at their draw radius in one frame (a car popped in / out 42-52 m ahead, ~40 px tall on the phone):
##      a car drawn in the last metre of its layer's radius must be at least half dissolved (the camera moves a little between the write and this read) (NearTraffic.fade_code -> INSTANCE_CUSTOM.w, prop_nearcar near_hide_clip).
##   4. the street stays alive: people within 40 m and street cars drawn are not lost by the fix.
## Fail-first: W133C_OLD=1 tools/test.sh tests/test_critic_w133.gd (old: 1, 1b, 2, 3 fail).  Run: tools/test.sh tests/test_critic_w133.gd

const TIMEOUT_SECONDS := 140
const Fingers := preload("res://tests/w116_fingers.gd")
var tree: SceneTree
var fg
var p: Player
var crowd_born_in_view: Array[String] = []
var pin_judged := 0                     ## w133-integrator: pinned births in view judged on their first drawn frame
var pin_wait := {}                      ## w133-integrator: slot -> [life, tier, metres] of a pinned birth in view whose buffer is not written yet
var cars_born_in_view: Array[String] = []
var edge_solid: Array[String] = []
var edge_seen := 0
var ppl_edge_seen := 0
var ppl_edge_solid: Array[String] = []
var ppl_min := 999
var ppl_sum := 0
var ppl_n := 0
var cars_drawn_max := 0


func _f(n: int) -> void:
	for i in n:
		await tree.process_frame


## w148: one tier a file (the run of both took 128 s of the 140 s limit on CI): LOW here, MED in tests/test_critic_w133_med.gd, the same walks, thresholds and checks.
func tiers() -> Array:
	return [0]


func run(h: Node) -> void:
	tree = h.get_tree()
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	tree.root.size = Vector2i(1200, 540)
	await _f(20)
	Game.state = &"play"
	CrateReveal._quiet = 0                                     # the phone-only layers on (reward cards)
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	p = Game.player as Player
	fg = Fingers.new(h)
	fg.tc.controls_on = true
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(12.0)
	var amb: Object = city.get("ambient") if city != null else null
	var crowd: Object = amb.get("crowd") if amb != null else null
	var nt := NearTraffic.instance
	TestLib.check(crowd != null and nt != null, "set-up: the street crowd and the near traffic exist")
	if crowd == null or nt == null:
		return
	for q: int in tiers():
		Game.set_quality(q)
		var at := Vector3(CityLayout.road_center(12) + 7.0, 0.0, 300.0)       # set-up: the hero on a core street sidewalk, facing north along it
		at.y = TerrainHeight.height_at(at.x, at.z) + 1.0
		for i in 3:
			p.teleport_to(at)
			p.velocity = Vector3.ZERO
			await _f(5)
		p.yaw = 0.0
		p.camera_rig.reset_view(0.0, -0.1)
		await _f(150)                                                     # first fill settles (the first fill may land anywhere: only re-spawns are judged)
		var wf := 0
		while float(crowd.get(&"_fresh")) <= float((crowd.get_script() as Script).get_script_constant_map()["FRESH_S"]) + 0.05 and wf < 1200:
			await _f(1)                                                   # w133-ci-apk: ... and the first fill lasts FRESH_S of GAME time after the teleport (AmbientCrowd._fresh): 150 frames
			wf += 1                                                       # were 0.6 to 1.2 s on the fast CI runner (CI 46470448916: "Q0 36 m fresh 1.5", both attempts), 3 s and more here
		await _walk(crowd, nt, 26.0 if q == 0 else 20.0, q)
		fg.up_all()
	var tag := "tier " + str(tiers()) + ", %d frames of people sampled" % ppl_n
	TestLib.check(crowd_born_in_view.is_empty(), "[old fails] no pedestrian is born in view within the crowd ring (%d: %s; %d far stall / bench / stop fills judged on their first drawn frame)" % [crowd_born_in_view.size(), str(crowd_born_in_view.slice(0, 5)), pin_judged])
	TestLib.check(ppl_edge_seen >= 5 and ppl_edge_solid.is_empty(), "[old fails] people in the last metre of the crowd ring are at least half dissolved, not cut in one frame (%d seen, %d solid: %s)" % [ppl_edge_seen, ppl_edge_solid.size(), str(ppl_edge_solid.slice(0, 4))])
	TestLib.check(cars_born_in_view.is_empty(), "[old fails] no near street car is born in view within its draw radius (%d: %s)" % [cars_born_in_view.size(), str(cars_born_in_view.slice(0, 5))])
	TestLib.check(edge_seen >= 5 and edge_solid.is_empty(), "[old fails] street cars in the last metre of their draw radius are at least half dissolved, not cut in one frame (%d seen, %d solid: %s)" % [edge_seen, edge_solid.size(), str(edge_solid.slice(0, 4))])
	var avg := float(ppl_sum) / maxf(float(ppl_n), 1.0)
	TestLib.check(avg >= 12.0 and cars_drawn_max >= 6, "the street stays alive: %.1f people within 40 m on average (min %d), up to %d street cars drawn (%s)" % [avg, ppl_min, cars_drawn_max, tag])
	Game.set_quality(1)
	fg.up_all()


func _walk(crowd: Object, nt: NearTraffic, secs: float, q: int) -> void:
	var life0: PackedInt32Array = (crowd.get(&"life") as PackedInt32Array).duplicate()
	var alive0: PackedByteArray = nt._alive.duplicate()
	var t := 0.0
	var k := 0
	while t < secs:
		fg.stick(Vector2(0.0, -1.0))
		if k % 150 == 75:
			fg.look(180.0 if (k / 150) % 2 == 0 else -180.0, 0.0, 12)           # a slow swipe left / right
		await _f(1)
		t += tree.root.get_process_delta_time() if tree.root.get_process_delta_time() > 0.0 else 1.0 / 60.0
		k += 1
		var cam := Game.camera if is_instance_valid(Game.camera) else tree.root.get_viewport().get_camera_3d()
		if cam == null:
			continue
		var cp := cam.global_position
		# 1. people born in view
		var life: PackedInt32Array = crowd.get(&"life")
		var alive: PackedByteArray = crowd.get(&"_alive")
		var r: float = crowd.get(&"radius")
		var n := 0
		for i in int(crowd.get(&"count")):
			var pp: Vector3 = crowd.person_position(i)
			if alive[i] != 0 and Vector2(pp.x - p.global_position.x, pp.z - p.global_position.z).length() < 40.0:
				n += 1
			if life[i] != life0[i] and alive[i] != 0:
				var d := Vector2(pp.x - cp.x, pp.z - cp.z).length()
				if d < r and d > 1.0 and cam.is_position_in_frustum(pp + Vector3(0, 1.0, 0)):
					var cb: PackedFloat32Array = crowd.get(&"_buf")
					var born_hide := floorf(cb[i * 20 + 19] / 8.0 + 0.001) / 15.0 if i * 20 + 19 < cb.size() and absf(cb[i * 20 + 5]) > 0.01 else 0.0
					if crowd.is_pinned(i) and d >= r * 0.6 and not _drawn_at(cb, i, pp):
						pin_wait[i] = [life[i], q, d]                             # w133-integrator: the pinners run after the crowd's step, so this frame's buffer still holds the slot's
						continue                                                  # previous occupant: judge the new life on the first frame that draws him (below)
					if crowd.is_pinned(i) and d >= r * 0.6 and born_hide >= 0.8:
						continue                                                  # a stall / bench / stop filled far off in view: he dissolves in over a second (allowed)
					crowd_born_in_view.append("Q%d %.0f m%s fresh %.1f" % [q, d, " pinned" if crowd.is_pinned(i) else "", float(crowd.get(&"_fresh"))])
		for i in pin_wait.keys():                                               # w133-integrator: pinned births waiting for their first drawn frame
			var w: Array = pin_wait[i]
			if life[i] != int(w[0]) or alive[i] == 0:
				pin_wait.erase(i)                                                 # gone again before he was ever drawn: nothing appeared
				continue
			var cw: PackedFloat32Array = crowd.get(&"_buf")
			if not _drawn_at(cw, i, crowd.person_position(i)):
				continue
			pin_wait.erase(i)
			pin_judged += 1
			var bh := floorf(cw[i * 20 + 19] / 8.0 + 0.001) / 15.0
			if bh < 0.8:
				crowd_born_in_view.append("Q%d %.0f m pinned, first drawn %.2f hidden" % [int(w[1]), float(w[2]), bh])
		# 1b. people at the ring's edge (the far crowd mesh, slot i at i x 20 floats): dissolved, not cut
		var cbuf: PackedFloat32Array = crowd.get(&"_buf")
		var hide_arr: PackedByteArray = crowd.get(&"_hide")
		for i in int(crowd.get(&"count")):
			if alive[i] == 0 or hide_arr[i] != 0 or crowd.is_pinned(i):
				continue
			var pe: Vector3 = crowd.person_position(i)
			var dh := Vector2(pe.x - p.global_position.x, pe.z - p.global_position.z).length()
			if dh > r - 0.8 and dh <= r and i * 20 + 19 < cbuf.size() and absf(cbuf[i * 20 + 5]) > 0.01:
				ppl_edge_seen += 1
				var ph := floorf(cbuf[i * 20 + 19] / 8.0 + 0.001) / 15.0
				if ph < 0.5:
					ppl_edge_solid.append("Q%d %.1f m of %.0f hide %.2f" % [q, dh, r, ph])
		life0 = life.duplicate()
		ppl_min = mini(ppl_min, n)
		ppl_sum += n
		ppl_n += 1
		# 2. near cars born in view (a re-spawn: the age starts again from 0)
		for i in nt.count:
			if nt._alive[i] != 0 and (i >= alive0.size() or alive0[i] == 0) and t > 0.5:
				var pv: Vector2 = nt._pos[i]
				var d2 := Vector2(pv.x - cp.x, pv.y - cp.z).length()
				if d2 < NearTraffic.DRAW_R[nt.quality] and cam.is_position_in_frustum(Vector3(pv.x, cp.y - 1.5, pv.y)):
					cars_born_in_view.append("Q%d %.0f m" % [q, d2])
		alive0 = nt._alive.duplicate()
		# 3. the draw radius edge: what the shared MultiMesh draws there (near cars, road cars, parked cars)
		var buf := nt.mm.buffer
		cars_drawn_max = maxi(cars_drawn_max, nt.mm.visible_instance_count)
		var near_r: float = NearTraffic.DRAW_R[nt.quality]
		var park_r: float = ParkedCars.DRAW_R[nt.quality]
		for j in nt.mm.visible_instance_count:
			var o := j * 16
			if o + 15 >= buf.size():
				break
			var d3 := Vector2(buf[o + 3] - cp.x, buf[o + 11] - cp.z).length()
			var rr := near_r if j < nt._nw else park_r              # near cars first, then what the road / parked layers appended (only parked cars reach the parked radius)
			if d3 > rr - 1.0 and d3 <= rr + 0.5:
				var hide := floorf(buf[o + 15] * 0.5 + 0.001) / 15.0
				edge_seen += 1
				if hide < 0.5:
					edge_solid.append("Q%d %.1f m of %.0f hide %.2f" % [q, d3, rr, hide])


## w133-integrator: slot i of the far crowd buffer is drawn at the person's place (written since he was pinned there), and visible (not a zero scale).
func _drawn_at(cb: PackedFloat32Array, i: int, pp: Vector3) -> bool:
	if i * 20 + 19 >= cb.size() or absf(cb[i * 20 + 5]) <= 0.01:
		return false
	return absf(cb[i * 20 + 3] - pp.x) < 0.5 and absf(cb[i * 20 + 11] - pp.z) < 0.5
