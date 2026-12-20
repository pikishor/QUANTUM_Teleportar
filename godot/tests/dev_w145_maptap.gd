extends "res://tests/test_map_no_freeze.gd"
## w145 DEV PROBE (not a suite test): test_map_no_freeze's first cycle, one tap at a time: which tap closes the map, and what is under it.


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	Game.force_touch = true
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 8)
	Game.state = &"play"
	hud = host.get_tree().root.find_child("Hud", true, false) as Hud
	touch = hud.touch
	ms = host.get_tree().root.find_child("MapScreen", true, false) as MapScreen
	var w := host.get_viewport() as Window
	print("window ", w.size, " visible ", host.get_viewport().get_visible_rect().size, " canvas/px ", ms._canvas_per_px(), " menu scale ", UiUtil.menu_scale(host.get_viewport().get_visible_rect().size))
	for way in 3:
		match way:
			0:
				hud.pause_game()
				await host.get_tree().process_frame
				hud.press_button(&"pause_map")
			1:
				_tap_minimap()
			2:
				_key(KEY_M)
		await host.get_tree().process_frame
		await _frames_timed(4)
		print("way ", way, " open ", ms.is_open(), " state ", Game.state)
		for c in ms._root.get_children():
			if c is Button and (c as Button).visible:
				print("   button ", c.name, " ", (c as Button).get_global_rect())
		hud._ensure_layout()
		for id: StringName in [&"resume", &"pause_map", &"options", &"menu_gear", &"loadout"]:
			for b: Dictionary in hud.buttons:
				if b["id"] == id:
					var pos := (b["rect"] as Rect2).get_center()
					var mk := ms.marker_at(pos)
					_tap_screen(pos)
					await host.get_tree().process_frame
					print("  tap ", id, " at ", pos, " -> open ", ms.is_open(), " state ", Game.state, " goals ", ms.goals_open, " marker ", mk.get("kind", "-"), " offer ", mk.get("offer_id", "-"), " board ", hud._board_open)
		_tap_screen(ms._map.size * 0.5)
		await host.get_tree().process_frame
		print("  tap centre -> open ", ms.is_open(), " state ", Game.state)
		if ms.is_open():
			ms.close_screen()
		await host.get_tree().process_frame
		if Game.state == &"paused":
			hud.toggle_pause()
		await host.get_tree().process_frame
	TestLib.check(true, "probe done")
	Game.state = &"menu"
	Game.force_touch = false
	main.queue_free()
	await TestLib.frames(host, 2)
