extends RefCounted
## w148-look, the hero's weight (scripts/characters/hero_weight.gd): the real main scene as a phone (844x390, LOW), a finger on the stick and on JUMP.
##  #1 start    a hard push on the stick: the pelvis drops 2.5 cm or more within 0.4 s                                  [old fails: under 1 cm]
##  #2 stop     the finger lifts at a run: a braking crouch of 5 cm or more, and he is back up (under 1.5 cm) within 1.6 s  [old fails]
##  #3 landing  a fall of about 8 m/s: the knees take it (12 cm or more), up again within 1.6 s                          [old fails: 1 to 6 cm, feet and all]
##  #4 hit      a blow from the right knocks the pelvis to the left (3 cm or more)                                        [old fails: the pelvis stood still]
##  #5 feet     while the pelvis moves the soles stay where the gait put them (1 cm)                                      [old: the feet went down with it]
##  #6 seat     the breath of a seated pilot does not move his feet on the pedals (under 1 mm)
## W148_OLD=1: the wave 147 body. Run: tools/test.sh tests/test_w148_hero_weight.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var p: Player
var spot := Vector3(3.0, 0.5, 60.0)


func ok(c: bool, msg: String) -> void:
	TestLib.check(c, msg)


## How far the pelvis is under the place the gait gives it (m, + = down) this frame.
func _drop() -> float:
	return -float(p.body.get(&"weight").hips.y) if p.body.get(&"weight") != null else 0.0


func _peak(secs: float) -> Dictionary:
	var top := 0.0
	var last := 0.0
	var h0 := p.body.rig.hips_now().y
	var low := h0
	var t := 0.0
	while t < secs:
		await L.f(1)
		t += p.get_process_delta_time()
		last = _drop()
		top = maxf(top, last)
		low = minf(low, p.body.rig.hips_now().y)
	return {"top": top, "last": last, "fell": h0 - low}


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	p = L.p
	await L.tp(spot, 0.0)
	await L.secs(1.0)
	L.fg.stick(Vector2(0.0, -1.0))
	var a := await _peak(0.45)
	ok(float(a["top"]) > 0.025, "#1 a hard start drops the pelvis (%.3f m)" % float(a["top"]))
	await L.secs(0.8)
	L.fg.stick(Vector2.ZERO)
	a = await _peak(0.6)
	ok(float(a["top"]) > 0.05, "#2 a stop from a run: a braking crouch (%.3f m)" % float(a["top"]))
	a = await _peak(1.0)
	ok(float(a["last"]) < 0.015, "#2 and he stands up again (%.3f m)" % float(a["last"]))
	# --- landing
	p.velocity = Vector3.ZERO
	p.global_position += Vector3(0.0, 3.2, 0.0)
	var n0: int = p.body.weight.landings if p.body.get(&"weight") != null else 0
	var t := 0.0
	while not p.is_on_floor() and t < 3.0 or t < 0.2:
		await L.f(1)
		t += p.get_process_delta_time()
	a = await _peak(0.5)
	ok(float(a["top"]) > 0.12, "#3 the knees take a %.1f m fall (%.3f m)" % [3.2, float(a["top"])])
	ok(float(a["fell"]) > 0.08, "#3 the pelvis bone itself goes down (%.3f m)" % float(a["fell"]))
	a = await _peak(1.1)
	ok(float(a["last"]) < 0.015 and (p.body.get(&"weight") == null or p.body.weight.landings == n0 + 1), "#3 up again (%.3f m), one landing" % float(a["last"]))
	# --- hit from the right
	var right := Vector3(cos(p.body.rotation.y), 0.0, -sin(p.body.rotation.y))
	p.body.flinch(1.0, p.body.global_position + right * 4.0)
	var side := 0.0
	t = 0.0
	while t < 0.4:
		await L.f(1)
		t += p.get_process_delta_time()
		if p.body.get(&"weight") != null:
			side = minf(side, p.body.weight.hips.x)
	ok(side < -0.03, "#4 a blow from the right knocks the pelvis left (%.3f m)" % side)
	await L.secs(1.0)
	# --- the feet stay
	var rig := p.body.rig
	var worst := 0.0
	var moved := 0.0
	for w: Vector3 in [Vector3(0.0, -0.18, 0.0), Vector3(0.06, -0.06, 0.05), Vector3(-0.07, -0.1, -0.05)]:
		if &"weight_hips" in rig:
			rig.weight_hips = Vector3.ZERO
			rig.apply()
			var s0 := [rig.sole_now(0), rig.sole_now(1)]
			var h0 := rig.hips_now()
			rig.weight_hips = w
			rig.set(&"weight_step", INF)                    # the whole offset at once: this part measures the leg solver
			rig.apply()
			moved = maxf(moved, rig.hips_now().distance_to(h0))
			for k in 2:
				worst = maxf(worst, (s0[k] as Vector3).distance_to(rig.sole_now(k)))
			rig.weight_hips = Vector3.ZERO
	ok(moved > 0.1 and worst < 0.01, "#5 the pelvis moves %.2f m, the soles stay (%.4f m)" % [moved, worst])
	# --- seated
	rig.seat = 1.0
	rig.seat_hips = Vector3(0.0, 0.55, 0.0)
	rig.seat_feet[0] = Vector3(-0.13, 0.12, -0.45)
	rig.seat_feet[1] = Vector3(0.13, 0.12, -0.45)
	rig.breathe = -0.006
	rig.pose_hips = Vector3.ZERO
	rig.apply()
	var f0 := rig.sole_now(0)
	rig.breathe = 0.006
	rig.pose_hips = Vector3(0.0, -0.03, 0.0)
	rig.apply()
	ok(f0.distance_to(rig.sole_now(0)) < 0.001, "#6 the seated foot stays on its pedal (%.4f m)" % f0.distance_to(rig.sole_now(0)))
	rig.seat = 0.0
	# --- the denser armour does not eat the hair (the first fit left him bald: 3 levels off the largest hair piece)
	for set_id: StringName in HeroSuit.SETS:
		var info: Dictionary = HeroCharacter.build({"body": &"male", "skin": &"dark", "hair": &"parted", "beard": false, "suit": set_id, "gear": true})["info"]
		ok(int(info.get("hair_tris", 0)) >= 600 and int(info["tris"]) <= HeroCharacter.BUDGET, "#7 %s: %d triangles of hair and brows in a hero of %d" % [set_id, int(info.get("hair_tris", 0)), int(info["tris"])])
	await L.finish()
