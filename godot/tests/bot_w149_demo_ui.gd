extends RefCounted
## Look-dev bot (w149-freedom): the CAPABILITIES page (top and scrolled), the pages POWERS, JOBS and SONGS, and the ring of snake types on the phone HUD, one frame each: <UI_OUT>/<name>.png.
##   UI_OUT=/tmp/x BOT_RES=844x390 QUALITY=0 BOT_USER_ARGS="--touch" ENGINE_ARGS="--fixed-fps 12" tools/bot.sh res://tests/bot_w149_demo_ui.gd /tmp/x/seq 100000 1
var _n := 0
var _i := 0
var _dp: DemoPanel
const SHOTS := ["CAPABILITIES", "CAPABILITIES+", "POWERS", "JOBS", "SONGS", "ring", "hud"]


func step(_t: float, _dt: float) -> bool:
	if Game.player == null or Game.progress == null:
		return false
	var tree := Engine.get_main_loop() as SceneTree
	_n += 1
	if _dp == null:
		_dp = tree.get_first_node_in_group(&"demo_panel") as DemoPanel
		Game.state = &"menu"
		DemoMode.enter()
		return false
	Game.state = &"play"
	if _n < 30:
		return false
	var k := (_n - 30) % 8
	if _i >= SHOTS.size():
		tree.quit()
		return true
	var name: String = SHOTS[_i]
	var tc := tree.root.find_children("*", "TouchControls", true, false)[0] as TouchControls
	if k == 0:
		if name == "ring" or name == "hud":
			if _dp.is_open:
				_dp.close()
			Game.state = &"play"
			tc.wheel.close()
			SnakeBlasts.instance.select(&"sp_venom")
			if name == "ring":
				tc.wheel.open_at(&"ability", SnakeBlasts.ring_items(), tc.wheel_centre(tc.get_viewport().get_visible_rect().size * Vector2(0.8, 0.55)), tc._scale(), true, tc.wheel_bounds())
		else:
			if not _dp.is_open:
				_dp.open()
			_dp.set_page(DemoPanel.TABS.find(name.trim_suffix("+")))
			_dp.scroll = 330.0 if name.ends_with("+") else 0.0
	if k == 7:
		DirAccess.make_dir_recursive_absolute(OS.get_environment("UI_OUT"))
		tc.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("UI_OUT"), name])
		_i += 1
	return false
