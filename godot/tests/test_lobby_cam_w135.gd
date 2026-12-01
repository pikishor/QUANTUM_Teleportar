extends RefCounted
## WAVE 135 (w135-polish, critic w134 "not fixed"): in the lobby of a walk-in building, walking from the street door to the stair door, the camera pulled in to 1.0 m, the hero faded out
## (TOWER fade) and a grey wall filled the phone screen (docs/sprint/review_w134/critic_sheet_lobby.jpg).
## The real main scene at the phone's 1200x540, the phone HUD, REAL FINGERS only (left thumb on the stick, right thumb view swipes: tests/w116_fingers.gd through tests/w120_reach_lib.gd), the
## phone-only layers on. Five walk-in buildings of different kinds (the critic's pick); the hero walks in through the glowing door, across the lobby to the stair door and onto the first steps.
## Every 3 frames on the way: the hero's fade (CameraRig.hero_fade) and the share of the picture that is a wall within 1.2 m of the lens (rays through a 9x5 grid of the screen).
##   no grey-wall frame: never "hero faded (fade >= 0.6) AND half the picture a wall within 1.2 m of the lens"
##   the hero stays seen: fade >= 0.6 in at most 5 % of the samples of a building
## W135L_OLD=1 = the wave 134 camera (the checks fail). Run: tools/test.sh tests/test_lobby_cam_w135.gd
const TIMEOUT_SECONDS := 200
const Lib := preload("res://tests/w120_reach_lib.gd")
const B := preload("res://tests/test_buildings_w134.gd")

var L: Lib
var b
var sampling := false
var samples: Array[Dictionary] = []
var shot_dir := ""
var shot_taken := false
var cur_b := 0


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(1200, 540)
	L = Lib.new()
	await L.start(h)
	var tf := TowerFloors.instance
	tf.set_w134(true)
	b = B.new()
	b.L = L
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(13.0)
	var list := _pick()
	TestLib.check(list.size() >= 4, "%d walk-in buildings of different kinds found" % list.size())
	var shots := OS.get_environment("LC_SHOTS")
	var bad_all: Array[String] = []
	var hidden_all: Array[String] = []
	var n_all := 0
	for i in list.size():
		if OS.get_environment("LC_ONLY") != "" and not OS.get_environment("LC_ONLY").split(",").has(str(i)):
			continue
		var tw: Dictionary = list[i]
		var d: Dictionary = b._city_door(tw)
		if d.is_empty():
			continue
		var gpos: Vector3 = d["pos"]
		var pts: Array = b._path(tw, 1)
		await L.tp(gpos + (d["normal"] as Vector3) * 1.5, Lib.yaw_to(gpos, pts[0]))
		samples.clear()
		shot_dir = shots
		shot_taken = false
		cur_b = i
		sampling = true
		_sampler(h)
		var ok: bool = await b._follow(pts.slice(0, 4), "lobby b%d" % i)
		await L.f(30)
		sampling = false
		await L.f(4)
		var bad := 0
		var hidden := 0
		var worst := {}
		for s in samples:
			if float(s["fade"]) >= 0.6:
				hidden += 1
				if float(s["near"]) >= 0.5:
					bad += 1
			if worst.is_empty() or float(s["fade"]) + float(s["near"]) > float(worst["fade"]) + float(worst["near"]):
				worst = s
		n_all += samples.size()
		var nm := "b%d %s lot %d" % [i, tw["kind"], (tw["lot"] as CityLayout.Lot).index]
		print("  %s: walked %s, %d samples, %d hidden, %d grey-wall; worst fade %.2f near %.2f arm %.2f at %s" % [nm, ok, samples.size(), hidden, bad, worst.get("fade", 0.0), worst.get("near", 0.0), worst.get("arm", 0.0), worst.get("pos", Vector3.ZERO)])
		if OS.get_environment("LC_DEBUG") == "1":
			var shown := 0
			for s2 in samples:
				if s2["why"] != "" and shown < 6 and samples.find(s2) % 4 == 0:
					shown += 1
					print("      hidden at %s: arm %.2f %s" % [s2["pos"], s2["arm"], s2["why"]])
		if bad > 0:
			bad_all.append("%s: %d" % [nm, bad])
		if samples.size() > 0 and float(hidden) / float(samples.size()) > 0.05:
			hidden_all.append("%s: %d of %d" % [nm, hidden, samples.size()])
		if shots != "":
			DirAccess.make_dir_recursive_absolute(shots)
			await L.f(3)
			var img := h.get_tree().root.get_texture().get_image()
			if img != null and not img.is_empty():
				img.save_jpg("%s/lobby_%s_b%d.jpg" % [shots, "OLD" if CameraRig.lobby_old() else "NEW", i], 0.8)
	TestLib.check(n_all > 50 and bad_all.is_empty(), "no grey-wall frame on the way from the street door to the stairs (hero faded and half the picture a wall within 1.2 m): %s" % str(bad_all))
	TestLib.check(n_all > 50 and hidden_all.is_empty(), "the hero stays seen in the lobby (faded in at most 5 %% of the samples): %s" % str(hidden_all))
	await L.finish()


func _sampler(h: Node) -> void:
	var k := 0
	while sampling:
		await h.get_tree().process_frame
		k += 1
		if k % 3 != 0 or not TowerFloors.inside(L.p.global_position):
			continue
		var rig := L.p.camera_rig
		var cam := rig.camera
		var space := L.p.get_world_3d().direct_space_state
		var vs := h.get_tree().root.get_visible_rect().size
		var near := 0
		var n := 0
		for gx in 9:
			for gy in 5:
				var sp := Vector2((float(gx) + 0.5) / 9.0 * vs.x, (float(gy) + 0.5) / 5.0 * vs.y)
				var o := cam.project_ray_origin(sp)
				var q := PhysicsRayQueryParameters3D.create(o, o + cam.project_ray_normal(sp) * 1.2, Game.L_WORLD)
				q.exclude = [L.p.get_rid()]
				n += 1
				if not space.intersect_ray(q).is_empty():
					near += 1
		var head := L.p.global_position + Vector3(0.0, 1.5, 0.0)
		if shot_dir != "" and rig.hero_fade >= 0.6 and not shot_taken:
			shot_taken = true
			var img := h.get_tree().root.get_texture().get_image()
			if img != null and not img.is_empty():
				DirAccess.make_dir_recursive_absolute(shot_dir)
				img.save_jpg("%s/lobby_%s_b%d_hidden.jpg" % [shot_dir, "OLD" if CameraRig.lobby_old() else "NEW", cur_b], 0.8)
		var why := ""
		if OS.get_environment("LC_DEBUG") == "1" and rig.hero_fade >= 0.6:
			var rest: Vector3 = rig._camera_rest_position()
			var q2 := PhysicsRayQueryParameters3D.create(rig._pivot_pos, rest, Game.L_WORLD)
			q2.exclude = [L.p.get_rid()]
			var hh := space.intersect_ray(q2)
			why = "raw %.2f tight %.2f yaw %.2f pivot %s rest %s hit %s at %s n %s" % [rig._arm_raw, rig.door_tight, rig.yaw, rig._pivot_pos.snapped(Vector3.ONE * 0.01), rest.snapped(Vector3.ONE * 0.01), (hh["collider"] as Node).get_path() if not hh.is_empty() else "-", (hh["position"] as Vector3).snapped(Vector3.ONE * 0.01) if not hh.is_empty() else "", (hh["normal"] as Vector3).snapped(Vector3.ONE * 0.01) if not hh.is_empty() else ""]
		samples.append({"fade": rig.hero_fade, "near": float(near) / float(n), "arm": cam.global_position.distance_to(head), "pos": L.p.global_position.snapped(Vector3.ONE * 0.1), "why": why})


## The critic's pick: one setback building and one of each kind, nearest the city centre first.
func _pick() -> Array:
	var tf := TowerFloors.instance
	var want := [&"office", &"apartment", &"hotel", &"warehouse", &"shopflat", &"house"]
	var got := {}
	var out: Array = []
	var by_d := tf.towers.duplicate()
	by_d.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return TowerFloors.door_pos(a).length() < TowerFloors.door_pos(c).length())
	for tw: Dictionary in by_d:
		if tw.has("h") and TowerFloors.foe_floor_of(tw) >= 2:
			out.append(tw)
			got[&"setback"] = true
			break
	for k in want:
		if out.size() >= 5:
			break
		for tw: Dictionary in by_d:
			if not tw.has("h") and tw["kind"] == k and not got.has(k):
				out.append(tw)
				got[k] = true
				break
	return out
