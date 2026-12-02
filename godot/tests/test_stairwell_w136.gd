extends RefCounted
## WAVE 136 (w136-leftovers, critic w135 "found, not fixed"): on floor 1 of a walk-in building, after a look swipe at the stair landing, the phone screen was a flat grey wall with the
## hero faded out (docs/sprint/review_w135/critic_LOW_stairs.jpg), and the stairwell walls were one flat untextured grey (surface class 0 = furniture in tower_floors.gdshader).
## The real main scene at the phone's 1200x540, the phone HUD, REAL FINGERS only (left thumb on the stick, right thumb view swipes: tests/w116_fingers.gd via tests/w120_reach_lib.gd),
## phone-only layers on. Four walk-in buildings (the w135 lobby test's pick); the hero walks in through the street door and up the stairs to floor 1 by stick, then the right thumb swipes
## the view round in 8 steps of 45 degrees (and one up / down pair) on the landing; after each swipe settles:
##   no grey-wall frame: never "hero faded (fade >= 0.6) AND half the picture a wall within 1.2 m of the lens", never "80 % of the picture a wall within 1.2 m"
##   the hero stays seen: faded (>= 0.6) in at most 1 of the 10 views of a building
## Plus the stairwell's walls, landing and steps are drawn with a texture class of the tower shader (stair concrete / painted block), not the flat furniture class.
## W136S_OLD=1 = the wave 135 stairwell (the checks fail). Run: tools/test.sh tests/test_stairwell_w136.gd
const TIMEOUT_SECONDS := 260
const Lib := preload("res://tests/w120_reach_lib.gd")
const B := preload("res://tests/test_buildings_w134.gd")
const LOBBY := preload("res://tests/test_lobby_cam_w135.gd")

var L: Lib
var b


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
	var list: Array = LOBBY.new()._pick()
	list = list.slice(0, 4)
	TestLib.check(list.size() >= 3, "%d walk-in buildings found" % list.size())
	var shots := OS.get_environment("SW_SHOTS")
	var bad_all: Array[String] = []
	var hidden_all: Array[String] = []
	var n_views := 0
	var tex_checked := false
	for i in list.size():
		if OS.get_environment("SW_ONLY") != "" and not OS.get_environment("SW_ONLY").split(",").has(str(i)):
			continue
		var tw: Dictionary = list[i]
		var d: Dictionary = b._city_door(tw)
		if d.is_empty():
			continue
		var gpos: Vector3 = d["pos"]
		var pts: Array = b._path(tw, 1)
		await L.tp(gpos + (d["normal"] as Vector3) * 1.5, Lib.yaw_to(gpos, pts[0]))
		var ok: bool = await b._follow(pts, "floor 1 b%d" % i)
		await L.f(20)
		var nm := "b%d %s lot %d" % [i, tw["kind"], (tw["lot"] as CityLayout.Lot).index]
		if not ok:
			print("  %s: floor 1 not reached by stick, skipped" % nm)
			continue
		if not tex_checked:
			tex_checked = true
			_check_texture(tf)
		var bad := 0
		var hidden := 0
		var views: Array[String] = []
		var swipes: Array[Vector2] = []
		for k in 8:
			swipes.append(Vector2(150.0, 0.0))
		swipes.append(Vector2(0.0, -140.0))
		swipes.append(Vector2(0.0, 280.0))
		for k in swipes.size():
			L.fg.look(swipes[k].x, swipes[k].y, 6)
			await L.f(24)
			var s := _sample(h)
			n_views += 1
			if float(s["fade"]) >= 0.6:
				hidden += 1
			var grey := (float(s["fade"]) >= 0.6 and float(s["near"]) >= 0.5) or float(s["near"]) >= 0.8
			if grey:
				bad += 1
			views.append("%d:f%.2f n%.2f a%.2f" % [k, s["fade"], s["near"], s["arm"]])
			if shots != "":
				DirAccess.make_dir_recursive_absolute(shots)
				var img := h.get_tree().root.get_texture().get_image()
				if img != null and not img.is_empty():
					img.save_jpg("%s/stair_%s_b%d_v%d.jpg" % [shots, "OLD" if CameraRig.stair_old() else "NEW", i, k], 0.8)
		print("  %s: floor 1 at %s, %d grey-wall views, %d hidden of %d  [%s]" % [nm, L.p.global_position.snapped(Vector3.ONE * 0.1), bad, hidden, swipes.size(), ", ".join(views)])
		if bad > 0:
			bad_all.append("%s: %d" % [nm, bad])
		if hidden > 1:
			hidden_all.append("%s: %d of %d" % [nm, hidden, swipes.size()])
	TestLib.check(n_views >= 20 and bad_all.is_empty(), "no grey-wall view after a swipe on the floor 1 stair landing (%d views): %s" % [n_views, str(bad_all)])
	TestLib.check(n_views >= 20 and hidden_all.is_empty(), "the hero stays seen on the landing (faded in at most 1 of 10 views): %s" % str(hidden_all))
	await L.finish()


func _sample(h: Node) -> Dictionary:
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
	return {"fade": rig.hero_fade, "near": float(near) / float(n), "arm": cam.global_position.distance_to(head)}


## The stairwell walls / landing / steps of the open tower carry a texture class (UV.x 4 = painted block walls, 5 = concrete steps) that the tower shader draws, not class 0 (flat furniture colour).
func _check_texture(tf: TowerFloors) -> void:
	var mi: MeshInstance3D = tf._mesh
	var stair := 0
	var flat := 0
	if mi != null and mi.mesh != null:
		var tw: Dictionary = tf._cur
		var a := mi.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var lv := tf._levels
		for j in vs.size():
			var w := mi.global_transform * vs[j]
			var loc := _local(tw, w)
			# inside the shaft (u 0..SHAFT_L, v 0..SHAFT_W), between the street floor and floor 1
			if loc.x > 0.05 and loc.x < TowerFloors.SHAFT_L - 0.05 and loc.y > 0.05 and loc.y < TowerFloors.SHAFT_W - 0.05 and w.y > lv[0] + 0.3 and w.y < lv[1] - 0.1:
				if uv[j].x > 3.5:
					stair += 1
				elif uv[j].x < 0.5:
					flat += 1
	var sh := (tf._mat.shader as Shader).code if tf._mat != null and tf._mat.shader != null else ""
	TestLib.check(stair > 200 and stair > flat * 3 and sh.contains("cls > 3.5"), "the stairwell is textured: %d stair-class vertices against %d flat-colour ones in the shaft, the shader draws class 4" % [stair, flat])


## World point -> (u, v) of the open tower's frame (TowerFloors.at is the inverse).
func _local(tw: Dictionary, w: Vector3) -> Vector2:
	var o := TowerFloors.at(tw, 0.0, 0.0, 0.0)
	var eu := TowerFloors.at(tw, 1.0, 0.0, 0.0) - o
	var ev := TowerFloors.at(tw, 0.0, 1.0, 0.0) - o
	var r := w - o
	return Vector2(r.dot(eu) / eu.length_squared(), r.dot(ev) / ev.length_squared())
