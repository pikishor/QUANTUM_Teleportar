extends RefCounted
## w149-freedom: what a frame of the demo menu and one weapon change cost, in ms (tools/test.sh tests/dev_w149_demo_cost.gd). Only prints.


func run(h: Node) -> void:
	Sfx.muted = true
	Game.force_touch = true
	h.add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())
	await TestLib.frames(h, 20)
	Game.state = &"menu"
	DemoMode.enter()
	await TestLib.frames(h, 20)
	Game.state = &"play"
	await TestLib.frames(h, 10)
	var dp := h.get_tree().root.find_children("*", "DemoPanel", true, false)[0] as DemoPanel
	var t := Time.get_ticks_usec()
	await TestLib.frames(h, 60)
	print("COST play frame %.1f ms" % (float(Time.get_ticks_usec() - t) / 60000.0))
	dp.open()
	dp.set_page(DemoPanel.TABS.find("WEAPONS"))
	await TestLib.frames(h, 5)
	t = Time.get_ticks_usec()
	await TestLib.frames(h, 60)
	print("COST menu frame %.1f ms" % (float(Time.get_ticks_usec() - t) / 60000.0))
	DemoPanel.fit_cache = false
	t = Time.get_ticks_usec()
	await TestLib.frames(h, 60)
	print("COST menu frame, every text measured %.1f ms" % (float(Time.get_ticks_usec() - t) / 60000.0))
	DemoPanel.fit_cache = true
	t = Time.get_ticks_usec()
	for i in 10:
		DemoMode.catalog()
	print("COST catalog %.2f ms" % (float(Time.get_ticks_usec() - t) / 10000.0))
	t = Time.get_ticks_usec()
	for i in 10:
		dp.set(&"_layout_key", "")
		dp.layout()
	print("COST layout %.2f ms" % (float(Time.get_ticks_usec() - t) / 10000.0))
	t = Time.get_ticks_usec()
	for i in 20:
		DemoMode.equip_weapon(WeaponDefs.IDS[i * 7])
	print("COST equip %.2f ms" % (float(Time.get_ticks_usec() - t) / 20000.0))
	t = Time.get_ticks_usec()
	for i in 20:
		DemoMode.equip_weapon(WeaponDefs.IDS[i * 7 + 3])
		await TestLib.frames(h, 6)
	print("COST equip + 6 frames %.2f ms" % (float(Time.get_ticks_usec() - t) / 20000.0))
	TestLib.check(true, "measured")
