extends "res://tests/w120_reach_lib.gd"
## w137-world: shared finger helpers of the wave 137 world checks (on top of tests/w120_reach_lib.gd: the real main scene, the phone HUD, real fingers).
const Reach := preload("res://tests/w120_reach_lib.gd")

var said: Array[String] = []


func listen() -> void:
	Game.message.connect(func(t: String, _s: float) -> void: said.append(t))


func heard(part: String) -> bool:
	for s in said:
		if s.contains(part):
			return true
	return false


## The right thumb turns the view toward q (stick released).
func face(q: Vector3) -> void:
	for i in 24:
		var err := wrapf(Reach.yaw_to(p.global_position, q) - p.camera_rig.yaw, -PI, PI)
		if absf(err) < 0.08:
			return
		fg.look(-err * 160.0, 0.0, 4)
		await f(3)


## One point by fingers: turn the view toward it first, then the left thumb pushes; never more than 25 degrees off (tests/test_buildings_w134.gd `_step`).
func step(q: Vector3, limit: float, arrive := 0.45) -> Dictionary:
	var t := 0.0
	var pushing := false
	var still := 0.0
	var last := p.global_position
	while t < limit:
		var gp := p.global_position
		if Reach.flat(gp, q) < arrive:
			fg.stick(Vector2.ZERO)
			return {"reached": true, "dist": 0.0, "block": []}
		var err := wrapf(Reach.yaw_to(gp, q) - p.camera_rig.yaw, -PI, PI)
		if absf(err) > 0.42 or (not pushing and absf(err) > 0.15):
			if pushing:
				fg.stick(Vector2.ZERO)
				pushing = false
			fg.look(-err * 160.0, 0.0, 4)
			await f(3)
			t += 0.1
			continue
		if not pushing:
			fg.stick(Vector2(0.0, -0.6))
			pushing = true
		await secs(0.1)
		t += 0.1
		if absf(err) > 0.2:
			fg.look(-err * 160.0, 0.0, 3)
		var mv := Reach.flat(p.global_position, last)
		last = p.global_position
		still = still + 0.1 if mv < 0.03 else 0.0
		if still > 1.5:
			break
	fg.stick(Vector2.ZERO)
	var col := p.get_last_slide_collision()
	var what := "-"
	if col != null and col.get_collider() is Node:
		what = str((col.get_collider() as Node).get_parent().name) + "/" + str((col.get_collider() as Node).name)
	return {"reached": false, "dist": Reach.flat(p.global_position, q), "block": [what]}


func follow(pts: Array, limit := 9.0) -> bool:
	for q: Vector3 in pts:
		var r := await step(q, limit)
		if not r["reached"]:
			print("  point %s not reached (hero %s, %.1f m short, block %s)" % [q, p.global_position, r["dist"], r["block"]])
			return false
	return true


## A real tap of the on-screen button of `action` (true when the button is on screen).
func tap(action: StringName, frames := 4) -> bool:
	if not fg.press(6, action):
		return false
	await f(frames)
	fg.up(6)
	await f(3)
	return true


func city_door(lot_i: int) -> Dictionary:
	for d: Dictionary in Game.world.doors:
		if int(d["id"]) == lot_i:
			return d
	return {}
