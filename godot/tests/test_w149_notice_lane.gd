extends RefCounted
## w149 integration: the FIRST LAUNCH graphics notice does not lie under the toasts of the first minute (a new phone shows both at once: the start of the game).
## Run: tools/test.sh tests/test_w149_notice_lane.gd
const TIMEOUT_SECONDS := 90


func run(host: Node) -> void:
	Game.force_touch = true
	host.get_window().size = Vector2i(844, 390)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 30:
		await host.get_tree().process_frame
	var hud := host.get_tree().get_first_node_in_group(&"hud") as Hud
	var aq: AutoQuality = null
	for c in main.get_children():
		if c is AutoQuality:
			aq = c
	TestLib.check(hud != null and aq != null and Game.state == &"play", "in play with the HUD")
	var text := "VAEL PATROL: 4 TROOPERS. AHEAD AND LEFT AND BEHIND"
	Game.say(text, 8.0)
	aq._show_notice(AutoQuality.first_launch_text(), 8.0)
	for i in 6:
		await host.get_tree().process_frame
	var vp := host.get_viewport().get_visible_rect().size
	var s := UiUtil.ui_scale(vp)
	var toast := hud.msg_rect(vp, s, text, int(30.0 * s), UiUtil.font())
	var lines := Rect2(Vector2(vp.x * 0.3, aq._label.position.y), Vector2(vp.x * 0.4, 2.0 * 22.0 * s))
	TestLib.check(not toast.intersects(lines), "[old fails] the notice (y %.0f to %.0f) is clear of the toast plate (y %.0f to %.0f)" % [lines.position.y, lines.end.y, toast.position.y, toast.end.y])
	var face := hud.face_rect(vp, s)
	TestLib.check(lines.end.y <= vp.y and lines.position.y > vp.y * 0.75 and not lines.intersects(face), "and it stands at the foot of the screen, off the hero's face (%s)" % face)
	main.queue_free()
	await host.get_tree().process_frame
