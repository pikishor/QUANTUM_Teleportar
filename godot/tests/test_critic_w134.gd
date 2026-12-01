extends RefCounted
## w134-critic (independent review of wave 134): the armed men of a walk-in building must never stand in its stairwell / lift block or in the lift's walls.
## In the review a hero who waited on the stairs one floor under the men saw them walk INTO the lift block (Drone._step tested one leading corner point: a man moving
## diagonally slipped past the block's corner) and stand in the lift's side wall (the block ended at 10.25 m, the wall at 10.3 m); the wave 122 top-floor group of a narrow
## building was even spawned inside it. There they cannot be shot (the hero's rounds hit the lift) and their own bolts die at once: a stand-off the phone player cannot win.
## The real main scene at the phone's aspect (1200x540), Game.force_touch, reward cards on (CrateReveal._quiet = 0), REAL fingers only (tests/w116_fingers.gd via
## tests/w120_reach_lib.gd): the stick walks the hero through the glowing door and up the stairs of three buildings (a setback hotel, an office, a warehouse) to the floor
## under their men, and he waits there 16 s while they hunt him (wanted). Every half second each man's body is tested against the block and the world colliders.
## W134C_OLD=1 = the code before the review (it fails: men in the block in every one of the three).   Run: tools/test.sh tests/test_critic_w134.gd
const TIMEOUT_SECONDS := 145
const Lib := preload("res://tests/w120_reach_lib.gd")
const B := preload("res://tests/test_buildings_w134.gd")
const WAIT := 16.0

var L: Lib
var b


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(1200, 540)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	b = B.new()
	b.L = L
	var tf := TowerFloors.instance
	tf.set_w134(true)
	var list := _pick()
	TestLib.check(list.size() == 3, "three walk-in buildings with armed men above the street floor (%d)" % list.size())
	for tw: Dictionary in list:
		await _wait_under(tw)
	await L.finish()


## The setback hotel nearest the spawn with men above floor 1, then the nearest office and warehouse with men above floor 1 (the review's buildings).
func _pick() -> Array:
	var tf := TowerFloors.instance
	var by_d := tf.towers.duplicate()
	by_d.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return TowerFloors.door_pos(a).length() < TowerFloors.door_pos(c).length())
	var out: Array = []
	for want in [&"setback", &"office", &"warehouse"]:
		for tw: Dictionary in by_d:
			var sb: bool = tw.has("h")
			if TowerFloors.foe_floor_of(tw) >= 2 and ((want == &"setback" and sb) or (not sb and tw["kind"] == want)):
				out.append(tw)
				break
	return out


func _wait_under(tw: Dictionary) -> void:
	var lot: CityLayout.Lot = tw["lot"]
	var ff := TowerFloors.foe_floor_of(tw)
	var d: Dictionary = b._city_door(tw)
	var gpos: Vector3 = d["pos"]
	var pts: Array = b._path(tw, ff)
	await L.tp(gpos, Lib.yaw_to(gpos, pts[0]))
	var ok: bool = await b._follow(pts.slice(0, 3 + 5 * (ff - 1)), "up to the floor under the men")
	var gp := L.p.global_position
	TestLib.check(ok and TowerFloors.open_lot == lot.index, "%s lot %d: by the stick through the door and up the stairs to floor %d, under the men of floor %d (hero %s)" % [tw["kind"], lot.index, ff - 1, ff, gp])
	Game.heat = 2.0                                   # wanted: the men hunt him
	var space := L.p.get_world_3d().direct_space_state
	var bad := 0
	var samples := 0
	var first := ""
	var t := 0.0
	while t < WAIT:
		await L.secs(0.5)
		t += 0.5
		for f in TowerFloors.instance.people()["foes"]:
			var fd := f as Drone
			var c := fd.center()
			samples += 1
			var uv := TowerFloors.uv_of(tw, c)
			var r := 0.25
			# the stairwell + lift block up to the lift's real side wall (TowerLift: u = bay end + 0.1 +- 0.1), the man's body of r round his centre
			var in_block := uv.x > -r and uv.x < TowerFloors.LIFT_BAY.end.x + 0.2 + r and uv.y > -r and uv.y < TowerFloors.SHAFT_W + TowerFloors.SW_T + r and c.y < TowerFloors.top_of(tw)
			var in_wall := false
			for o: Vector3 in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
				var pq := PhysicsPointQueryParameters3D.new()
				pq.position = c + o
				pq.collision_mask = Game.L_WORLD
				var hits := space.intersect_point(pq, 2)
				for hh: Dictionary in hits:
					var nm := String((hh["collider"] as Node).name)
					if nm in ["LiftShaft", "TowerShell"]:
						in_wall = true
			if in_block or in_wall:
				bad += 1
				if first == "":
					first = "uv %s y %.1f at %.1f s%s" % [uv.snapped(Vector2.ONE * 0.01), fd.global_position.y, t, " (in a lift / stair wall)" if in_wall else ""]
	Game.heat = 0.0
	TestLib.check(samples > 0 and bad == 0, "%s lot %d: in %.0f s on the stairs no armed man stands in the stairwell / lift block or its walls (%d of %d looks; first: %s) [old fails]" % [tw["kind"], lot.index, WAIT, bad, samples, first])
	(Game.enemies as EnemyManager).clear()
	await L.f(2)
