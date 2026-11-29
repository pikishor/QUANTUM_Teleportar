extends RefCounted
## WAVE 131 CASUAL PLAY, part c: FREE-ROAM ACTIVITIES FROM ANYWHERE (agent w131-casual). The real main scene as a phone (touch forced, reward cards on, 844x390) and a REAL finger
## (tests/touch_audit_lib.gd): PAUSE, EXTRAS, ACTIVITIES; the page lists the activities (range, rampage arena, rooftop run, drift, street race, stunt jump) on clean 44 px cards; a finger on
## TARGET RANGE takes the hero there and starts it; a finger on STREET RACE seats him in a car at the nearest race, and a finger on GAS drives into the ring and starts the race.
## Fail-first: W131_OLD=1 tools/test.sh tests/test_casual_w131_c.gd (no ACTIVITIES card).
## Run: tools/test.sh tests/test_casual_w131_c.gd

const TIMEOUT_SECONDS := 150
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit


func run(h: Node) -> void:
	A = Audit.new()
	A.shot_dir = OS.get_environment("W131_SHOTS")
	Sfx.muted = true
	var ok := await A.boot(h, "w131x")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	await _range()
	await _race()
	await A.shutdown()


func _hud_btn(id: StringName) -> Dictionary:
	A.hud._ensure_layout()
	for b: Dictionary in A.hud.buttons:
		if b["id"] == id:
			return b
	return {}


## From play: a finger on PAUSE, EXTRAS, ACTIVITIES. True when the activity page is up.
func _open_page() -> bool:
	await A.to_root(&"play")
	await A.pframes(3)
	var pb := A.hud_button("pause")
	if pb.is_empty():
		return false
	await A.tap(A.centre_of(pb))
	await A.frames(3)
	var ex := _hud_btn(&"menu_gear")
	if ex.is_empty():
		return false
	await A.tap((ex["rect"] as Rect2).get_center())
	await A.frames(2)
	var ac := _hud_btn(&"acts_open")
	if ac.is_empty():
		return false
	await A.tap((ac["rect"] as Rect2).get_center())
	await A.frames(2)
	return not _hud_btn(&"act_range").is_empty()


func _range() -> void:
	var up := await _open_page()
	TestLib.check(up, "a finger on PAUSE, EXTRAS, ACTIVITIES opens the activity page")
	if not up:
		return
	var ids: Array[String] = []
	for b: Dictionary in A.hud.buttons:
		if String(b["id"]).begins_with("act_"):
			ids.append(String(b["id"]))
	TestLib.check(ids.size() >= 6 and ids.has("act_race") and ids.has("act_stunt") and ids.has("act_arena"), "the page lists races, stunt jumps, the rampage arena, the range, the rooftop run and drift (%s)" % str(ids))
	var bad := A.geometry("activities", A.hud_controls())
	TestLib.check(bad.is_empty(), "the activity cards are clean (44 px or more, no overlap, on screen: %s)" % str(bad))
	await A.shot("activities_w131")
	var r := _hud_btn(&"act_range")
	await A.tap((r["rect"] as Rect2).get_center())
	await A.pframes(6)
	var acts := A.tree.get_first_node_in_group(&"activities") as Activities
	var at: Vector3 = Activities.entries()[Activities.RANGE]
	var d := (Game.player as Node3D).global_position.distance_to(at)
	TestLib.check(Game.state == &"play" and acts != null and acts.active == Activities.RANGE and d < 6.0, "a finger on TARGET RANGE takes the hero there (%.1f m) and starts it (%s)" % [d, acts.active if acts != null else "none"])
	await A.shot("range_w131")
	if acts != null:
		acts.stop()


func _race() -> void:
	var up := await _open_page()
	if not up:
		TestLib.check(false, "the activity page opens again")
		return
	var rb := _hud_btn(&"act_race")
	await A.tap((rb["rect"] as Rect2).get_center())
	await A.pframes(8)
	var pl := Game.player as Player
	var car: Node3D = pl.vehicle
	TestLib.check(Game.state == &"play" and car != null, "a finger on STREET RACE seats the hero in a car (%s)" % str(car))
	var runs: RoamRuns = Freedom.current.roam_world.runs if Freedom.current != null and Freedom.current.roam_world != null else null
	TestLib.check(runs != null, "the landmark races exist")
	if car == null or runs == null:
		return
	await A.shot("race_seat_w131")
	var gas := A.hud_button("move_forward")
	TestLib.check(not gas.is_empty(), "GAS is on screen in the car")
	if gas.is_empty():
		return
	A.finger_down(A.centre_of(gas))
	var started := await A.until(func() -> bool: return runs.active != &"", 300)
	A.finger_up()
	TestLib.check(started, "a finger on GAS drives into the ring and the race starts (%s, %.1f m/s)" % [runs.active, float(car.get("speed"))])
	await A.shot("race_go_w131")
	if started:
		runs.cancel_race("test")
