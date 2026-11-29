extends RefCounted
## WAVE 131 INDEPENDENT REVIEW (agent w131-critic). The real main scene as a phone (touch forced, reward cards on, 844x390, tests/touch_audit_lib.gd) and REAL fingers
## (InputEventScreenTouch through Input.parse_input_event in window coordinates), a NEW GAME (not the demo):
##   1. The TEST GROUNDS can be reached in an ordinary game: PAUSE, EXTRAS, ACTIVITIES, TEST GROUNDS by finger takes the hero to the hub (its station list opens), and LEAVE THE GROUNDS
##      by finger takes him back where he was. Before: only the DEMO menu or a QUANTUM PAD 2.6 km out at sea that a new game has not found.
##   7. ACTIVITIES > TARGET RANGE by finger: the pop-up targets are in front of the hero, whichever way he faced (before: his old heading, the targets behind him or off screen).
##   Part 2 and on: tests/test_critic_w131_b.gd (one file did not fit the time limit on a loaded machine).
## Fail-first: W131C_OLD=1 tools/test.sh tests/test_critic_w131.gd
## Run: tools/test.sh tests/test_critic_w131.gd

const TIMEOUT_SECONDS := 150
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit


func run(h: Node) -> void:
	A = Audit.new()
	A.shot_dir = OS.get_environment("W131C_SHOTS")
	Sfx.muted = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://roam_world.cfg"))     # a fresh game: no pad found yet
	var ok := await A.boot(h, "w131crit")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	if Encounters.current != null:
		Encounters.current.enabled = false
	await _grounds()
	await _range_in_view()
	await A.shutdown()


func _hud_btn(id: StringName) -> Dictionary:
	A.hud._ensure_layout()
	for b: Dictionary in A.hud.buttons:
		if b["id"] == id:
			return b
	return {}


## From play: a finger on PAUSE, EXTRAS, ACTIVITIES. True when the activity page is up.
func _open_acts() -> bool:
	await A.to_root(&"play")
	await A.pframes(3)
	var pb := A.hud_button("pause")
	if pb.is_empty():
		return false
	await A.tap(A.centre_of(pb))
	await A.frames(3)
	for id: StringName in [&"menu_gear", &"acts_open"]:
		var b := _hud_btn(id)
		if b.is_empty():
			return false
		await A.tap((b["rect"] as Rect2).get_center())
		await A.frames(2)
	return not _hud_btn(&"act_range").is_empty()


func _ta_tap(key: String) -> bool:
	var ta := TestArea.instance
	if ta == null or not ta.buttons.has(key) or not is_instance_valid(ta.buttons[key]):
		return false
	await A.tap((ta.buttons[key] as Button).get_global_rect().get_center())
	await A.pframes(4)
	return true


# --- 1. the grounds from an ordinary game ---------------------------------------------------------------------------

func _grounds() -> void:
	TestLib.check(not DemoMode.active, "set-up: an ordinary game, not the demo")
	var pl := Game.player as Player
	var rw: RoamWorld = Freedom.current.roam_world if Freedom.current != null else null
	TestLib.check(rw == null or not rw.pad_known(&"testarea"), "set-up: this game has not found the grounds' QUANTUM PAD")
	var start := pl.global_position
	var up := await _open_acts()
	TestLib.check(up, "a finger on PAUSE, EXTRAS, ACTIVITIES opens the activity page")
	var card := _hud_btn(&"act_testarea")
	TestLib.check(not card.is_empty(), "the activity page has a TEST GROUNDS card (%s)" % str(card.get("label", "none")))
	if up:
		var bad := A.geometry("activities", A.hud_controls())
		TestLib.check(bad.is_empty(), "the activity cards stay clean with it (44 px or more, no overlap, on screen: %s)" % str(bad))
		await A.shot("acts_w131c")
	if card.is_empty():
		return
	await A.tap((card["rect"] as Rect2).get_center())
	var ta := TestArea.instance
	var there := await A.until(func() -> bool: return ta != null and ta.on_island() and ta.station == &"hub", 240)
	TestLib.check(Game.state == &"play" and there, "a finger on TEST GROUNDS takes the hero to the grounds and the station list opens (station %s)" % (ta.station if ta else "none"))
	await A.shot("hub_w131c")
	if not there:
		return
	await _ta_tap("leave_grounds")
	await A.pframes(10)
	var d := pl.global_position.distance_to(start)
	TestLib.check(not ta.on_island() and d < 6.0, "a finger on LEAVE THE GROUNDS takes him back where he was (%.1f m off)" % d)




# --- 7. TARGET RANGE: the targets in view ------------------------------------------------------------------------------

func _range_in_view() -> void:
	var pl := Game.player as Player
	var dirs := [PI, PI * 0.5]
	var seen_min := 99
	for yaw: float in dirs:
		await A.to_root(&"play")
		pl.yaw = yaw                                                     # set-up: a player who came from the other way
		pl.camera_rig.reset_view(yaw, -0.1)
		await A.pframes(4)
		if not await _open_acts():
			TestLib.check(false, "the activity page opens")
			return
		var b := _hud_btn(&"act_range")
		await A.tap((b["rect"] as Rect2).get_center())
		await A.pframes(12)
		var acts := A.tree.get_first_node_in_group(&"activities") as Activities
		var cam := pl.camera_rig.camera
		var seen := 0
		for t in (acts._targets if acts != null else []):
			if is_instance_valid(t) and cam.is_position_in_frustum((t as Node3D).global_position):
				var v := cam.unproject_position((t as Node3D).global_position)
				if Rect2(Vector2.ZERO, A.vp()).grow(-40.0).has_point(v):
					seen += 1
		seen_min = mini(seen_min, seen)
		if acts != null:
			acts.stop()
	TestLib.check(seen_min >= 3, "after TARGET RANGE by finger at least 3 targets are on screen, whichever way the hero faced (fewest %d)" % seen_min)
