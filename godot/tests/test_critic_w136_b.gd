extends RefCounted
## w136-critic fix 2: THE EMPTY SKIFF. Wave 136 remodelled the skiff as an open hull with two bucket seats behind a low windscreen and a wheel on a column
## (tools/blender/model_car_skiff_w136.py), but the hero is hidden in every vehicle that SeatPose has no seat for (cls hover: none), so a skiff driven by the player raced
## through the street with both seats empty and the wheel turning by itself in plain sight of the chase camera (frames docs/sprint/review_w136/critic_skiff_*.jpg).
## Fix: SeatPose._skiff136: the hero sits in the front seat, pelvis on the pan, hands on the wheel (yoke style: the hands turn with the stick), the windscreen see-through while aboard.
## The real main scene as a phone (Game.force_touch, reward cards on). The hero walks to the parked skiff by the left thumb, boards with a finger on ENTER, drives with a finger on GAS
## and steers with the stick, leaves with a finger on EXIT (InputEventScreenTouch / Drag through Input.parse_input_event, window coordinates).
## Checks: he is SEEN in the seat [old fails], the pelvis on the seat, the head above the windscreen (an open boat), both hands on the wheel, the hands turn with the stick,
## the skiff moves under GAS with him in it, EXIT puts him on foot standing and the windscreen dark again. W136CR_OLD=1: FAIL. Run: tools/test.sh tests/test_critic_w136_b.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
signal _flushed


func _late() -> void:
	await L.host.get_tree().process_frame
	_flushed.emit.call_deferred()
	await _flushed


func _tap(action: StringName) -> bool:
	if not L.fg.press(6, action):
		return false
	await L.f(3)
	L.fg.up(6)
	await L.f(3)
	return true


func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	h.get_tree().root.size = Vector2i(1200, 540)
	SeatPose._cache.clear()
	var vm := Game.vehicles as VehicleManager
	var p := L.p
	var spot := Vector3(12.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0, -cos(p.camera_rig.yaw))
	vm._fixed_n += 1
	var v := vm.spawn_parked(&"skiff", spot + fwd * 8.0, p.camera_rig.yaw + PI * 0.5)
	vm._count_fixed()
	TestLib.check(v != null, "a skiff parks for the check")
	if v == null:
		await L.finish()
		return
	await L.f(10)
	await L.walk(v.global_position, 12.0, 3.2)
	for i in 60:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)
	await _tap(&"interact")
	await L.f(30)
	TestLib.check(p.vehicle == v, "a finger on ENTER boards the skiff")
	if p.vehicle != v:
		vm._release(v)
		await L.finish()
		return
	await _late()
	var b := p.body
	var rig := b.rig
	var s: Dictionary = b.seat_info
	TestLib.check(b.visible and not s.is_empty(), "the hero is SEEN in the skiff's seat [old fails] (visible %s, seat %s)" % [b.visible, s.get("style", "none")])
	if not s.is_empty():
		var node: Node3D = v.visual.model
		var inv := node.global_transform.affine_inverse()
		var mx := rig.model.global_transform
		var hip := inv * (mx * rig.hips_now())
		var head := inv * (mx * rig.head_now())
		TestLib.check(hip.distance_to(s["hip"]) < 0.12, "the pelvis sits on the front seat (%.2f m off)" % hip.distance_to(s["hip"]))
		TestLib.check(head.y > 1.5, "the head is above the windscreen of the open hull (head %.2f m, screen top 1.42 m)" % head.y)
		var hands: Array = s["hands"]
		var e0 := (mx * rig.wrist_position(0)).distance_to(node.global_transform * (hands[0] as Vector3))
		var e1 := (mx * rig.wrist_position(1)).distance_to(node.global_transform * (hands[1] as Vector3))
		TestLib.check(e0 < 0.09 and e1 < 0.09, "both hands on the wheel (%.3f / %.3f m)" % [e0, e1])
		var w0 := inv * (mx * rig.wrist_position(1))
		L.fg.stick(Vector2(1.0, 0.0))
		for i in 30:
			await _late()
		var w1 := node.global_transform.affine_inverse() * (rig.model.global_transform * rig.wrist_position(1))
		L.fg.stick(Vector2.ZERO)
		TestLib.check(w1.distance_to(w0) > 0.025, "the stick under the thumb turns the hands on the wheel (%.3f m)" % w1.distance_to(w0))
	var p0 := v.global_position
	var gas := L.fg.press(5, &"move_forward")
	await L.secs(2.5)
	L.fg.up(5)
	await _late()
	TestLib.check(gas and Lib.flat(v.global_position, p0) > 4.0 and p.vehicle == v and b.visible, "a finger on GAS drives the skiff with him in it (%.1f m, seated %s, seen %s)" % [Lib.flat(v.global_position, p0), p.vehicle == v, b.visible])
	await L.secs(1.0)
	await _tap(&"interact")
	await L.f(30)
	TestLib.check(p.vehicle == null and b.visible and rig.seat == 0.0, "a finger on EXIT: on foot, standing (seat %.2f)" % rig.seat)
	var still := false
	if v.visual != null and v.visual.body != null:
		for si in v.visual.body.mesh.get_surface_count():
			still = still or v.visual.body.get_surface_override_material(si) == SeatPose.canopy_material()
	TestLib.check(not still, "the windscreen is dark glass again after he left")
	vm._release(v)
	await L.finish()
