extends RefCounted
## w137-missions (docs/sprint/audit_w137/missions.md), part C: finding #9, where a dead hero gets up. The REAL main scene with the phone HUD; the RESPAWN is a real finger on the
## death screen's button (InputEventScreenTouch through Input.parse_input_event, tests/w116_fingers.gd).
##  1. Free roam: a death on a street 800 m from the city start respawns on the street beside it (it used to be the fixed start at (-30, 0, 4)).
##  2. An air mission (DOGFIGHT, its first step: reach the airport strip where the plane waits): a death at the airport respawns there with the step's plane, within 200 m of the
##     step goal (it used to leave the hero on foot at the city start, kilometres away, while the step restarted at the airport).
## Every check fails with W137M_OLD=1 (the wave 136 behaviour). Run: tools/test.sh tests/test_missions_w137_c.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const FINGER := 7

var L: Lib
var hud: Hud
var board: MissionBoard
var camp: CampaignRunner


func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	h.get_tree().root.size = Vector2i(1600, 720)
	hud = h.get_tree().root.find_child("Hud", true, false) as Hud
	var m := Game.missions as Missions
	board = m.board
	camp = m.campaign
	ResultCard.enabled = false
	await _street_death()
	await _air_step_death()
	TestMode.god = true
	await L.finish()


func _rect(id: StringName) -> Rect2:
	hud._layout_key = ""
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			return b["rect"]
	return Rect2()


## Kill the hero where he stands, wait out the death screen's lock, a finger on RESPAWN.
func _die_and_respawn() -> bool:
	TestMode.god = false
	L.p.invuln = 0.0
	L.p.damage(100000.0)
	for i in 120:
		if Game.state == &"dead":
			break
		await L.f(1)
	if Game.state != &"dead":
		return false
	await L.secs(Hud.LOCK + 0.4)
	var r := _rect(&"respawn")
	if r.size == Vector2.ZERO:
		return false
	L.fg.down(FINGER, r.get_center())
	await L.f(3)
	L.fg.up(FINGER)
	for i in 120:
		if Game.state == &"play":
			break
		await L.f(1)
	TestMode.god = true
	return Game.state == &"play"


func _street_death() -> void:
	var spot := PlayerUtil.nearest_street(Vector3(560.0, 0.0, 600.0))
	await L.tp(spot + Vector3(0.0, 0.5, 0.0), 0.0)
	var dpos := L.p.global_position
	TestLib.check(await _die_and_respawn(), "the hero dies on the street and a finger on RESPAWN brings him back")
	await L.f(10)
	var d := Lib.flat(L.p.global_position, dpos)
	TestLib.check(d < 60.0, "#9 he gets up on the street beside his death (%.0f m from it, the city start is %.0f m away) [old fails]" % [d, Lib.flat(Game.SPAWN, dpos)])


func _air_step_death() -> void:
	board.set_take_over(true)
	board.auto_open = false
	camp.enabled = true
	await L.tp(Vector3(80.0, 0.5, 40.0), 0.0)
	var o := board.build(&"air_dogfight", L.p.global_position)
	TestLib.check(not o.is_empty() and board.accept_offer(o), "a DOGFIGHT air mission starts from the board")
	for i in 240:
		if camp.state == &"active":
			break
		await L.f(1)
	TestLib.check(camp.state == &"active" and camp.step_index == 0 and camp.kind == &"reach", "its first step runs: reach the airport strip (%s)" % camp.kind)
	var goal := camp.pos
	await L.tp(goal + Vector3(40.0, 2.0, 30.0), 0.0)
	TestLib.check(Lib.flat(L.p.global_position, goal) < 120.0 and Lib.flat(Game.SPAWN, goal) > 400.0, "the hero stands at the airport, %.0f m from the city start" % Lib.flat(Game.SPAWN, goal))
	TestLib.check(await _die_and_respawn(), "he dies at the airport and a finger on RESPAWN brings him back")
	for i in 300:
		if camp.state == &"active":
			break
		await L.f(1)
	await L.f(20)
	var d := Lib.flat(L.p.global_position, goal)
	TestLib.check(camp.state == &"active" and camp.step_index == 0 and d < 200.0, "#9 the retried air step has him back at the airport: %.0f m from the step goal (step %d, %s) [old fails]" % [d, camp.step_index, camp.state])
	var ride := false
	for v: Vehicle in camp.ws.provided:
		if is_instance_valid(v) and Lib.flat(v.global_position, L.p.global_position) < 120.0:
			ride = true
	TestLib.check(ride, "#9 the step's plane waits near him [old fails]")
	board.abandon("ABANDONED")
	await L.f(4)
