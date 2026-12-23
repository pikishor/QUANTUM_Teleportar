extends "res://tests/bot_w146_world_hero.gd"
## w147 store trailer bot: MOVING frames of the real game for the store trailer (tools/release/trailer_w147.sh). The views of the w146 look-dev bot, each held for
## HOLD frames at a fixed 30 fps and saved frame by frame (W144_OUT/tr_NNNNN.jpg, the first SKIP frames of a view are not saved: the streaming settles there): the
## night market under its lantern row, the street at dusk, the hero sprinting, the hero aiming and firing, a cafe terrace, the avenue at noon. The static views drift
## forward slowly (a dolly of DOLLY metres a frame along the view). HUD off, no blasts placed by code: what moves is the game (people, traffic, lanterns, the hero).
##   W147_TRAILER_VIEWS=a,b  other views or order;  W147_TRAILER_HOLD=n  frames a view (default 78)
const TRAILER_VIEWS := ["market_dusk", "run_a", "street_dusk", "aim_fire", "terrace_noon", "avenue_noon", "market_noon"]
const SKIP := 14
const DOLLY := 0.035

var _hold := 78
var _n := 0


func _init() -> void:
	VIEWS.clear()
	var only := OS.get_environment("W147_TRAILER_VIEWS")
	for v in (only.split(",") if only != "" else PackedStringArray(TRAILER_VIEWS)):
		if W146_VIEWS.has(v):
			VIEWS.append(v)
	if OS.get_environment("W147_TRAILER_HOLD") != "":
		_hold = maxi(SKIP + 10, int(OS.get_environment("W147_TRAILER_HOLD")))


func step(_t: float, _d: float) -> bool:
	var p := Game.player as Player
	if p == null or Game.world == null:
		return false
	if _i >= VIEWS.size():
		return true
	_f += 1
	if _i < 0:
		if _f < 20:
			return false
		Game.state = &"play"
		TestMode.god = true
		for n in Game.world.get_tree().root.find_children("*", "AutoQuality", true, false):
			(n as AutoQuality).enabled = false
		if Game.enemies != null:
			(Game.enemies as EnemyManager).clear()
		if Encounters.current != null:
			Encounters.current.enabled = false
		DirAccess.make_dir_recursive_absolute(_out)
		_i = 0
		_f = 0
		_begin()
		return false
	var hud := Game.world.get_tree().root.find_child("Hud", true, false) as CanvasLayer
	if hud != null:
		hud.visible = false
	var v: String = VIEWS[_i]
	match v:
		"run_a":
			if _f == 8:
				Input.action_press(&"move_forward")
				Input.action_press(&"sprint")
		"aim_fire":
			if _f == 8:
				Input.action_press(&"aim")
			if _f == 30:
				Input.action_press(&"fire")
		_:
			var pose := _pose(v)
			pose.origin += -pose.basis.z * (DOLLY * float(_f))
			p.camera_rig.cine_set(pose, 70.0)
	if _f >= SKIP:
		var img := p.get_viewport().get_texture().get_image()
		img.save_jpg("%s/tr_%05d.jpg" % [_out, _n], 0.95)
		_n += 1
	if _f < _hold:
		return false
	print("W144SHOT ", v, " frames ", _n)
	_release()
	_i += 1
	_f = 0
	if _i >= VIEWS.size():
		Game.world.get_tree().quit()
		return true
	_begin()
	return false
