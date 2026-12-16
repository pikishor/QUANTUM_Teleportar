extends RefCounted
## w143-visuals-world look-dev bot: the city streets in the real game at phone size (844x390), HUD off, fixed camera poses, so a before / after pair is
## the same picture. Saves W143_OUT/<tag>_<view>.png, one per view:
##   street_noon   eye height on a core sidewalk, down the street at noon
##   street_dusk   the same at 18.7 h
##   street_night  the same at 21.5 h
##   avenue_noon   4 m over the middle of a core road, looking down it
##   block_noon    a 22 m high look across a block corner (roofs, facades, the crossing)
##   hero_noon     the gameplay camera behind the hero on the sidewalk
##   street_pm / avenue_pm / block_pm   the three street poses at 16:00 (a low sun across the streets: the building shadows)
##   W143_VIEWS=a,b   only these views
##   BOT_RES=844x390 QUALITY=0 W143_OUT=/dir W143_TAG=after tools/bot.sh res://tests/bot_w143_city_look.gd /tmp/x 100000 1
const ALL_VIEWS := ["street_noon", "street_dusk", "street_night", "avenue_noon", "block_noon", "hero_noon", "street_pm", "avenue_pm", "block_pm"]
const ALL_HOURS := [12.0, 18.7, 21.5, 12.0, 12.0, 12.0, 16.0, 16.0, 16.0]
const WAIT := 90

var VIEWS: Array = []
var HOURS: Array = []
var _i := -1
var _f := 0
var _out := OS.get_environment("W143_OUT")
var _tag := OS.get_environment("W143_TAG")


func _init() -> void:
	var only := OS.get_environment("W143_VIEWS")
	for k in ALL_VIEWS.size():
		if only == "" or only.split(",").has(ALL_VIEWS[k]):
			VIEWS.append(ALL_VIEWS[k])
			HOURS.append(ALL_HOURS[k])


func _pose(v: String) -> Transform3D:
	v = v.replace("_pm", "_noon")
	match v:
		"avenue_noon":
			return Transform3D.IDENTITY.looking_at(Vector3(0.0, 3.0, -60.0) - Vector3(0.0, 4.0, 120.0), Vector3.UP).translated(Vector3(0.0, 4.0, 120.0))
		"block_noon":
			var o := Vector3(-18.0, 22.0, 70.0)
			return Transform3D(Basis.looking_at(Vector3(30.0, 4.0, 10.0) - o, Vector3.UP), o)
	var e := Vector3(12.5, 1.7, 70.0)
	return Transform3D(Basis.looking_at(Vector3(6.0, 4.0, -40.0) - e, Vector3.UP), e)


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
		for n in Game.world.get_tree().root.find_children("*", "Weather", true, false):
			(n as Weather).set_state(&"clear", true)
		DirAccess.make_dir_recursive_absolute(_out)
		p.teleport_to(Vector3(12.5, 0.5, 64.0))
		_i = 0
		_f = 0
		_begin()
		return false
	var hud := Game.world.get_tree().root.find_child("Hud", true, false) as CanvasLayer
	if hud != null:
		hud.visible = false
	var v: String = VIEWS[_i]
	if v != "hero_noon":
		p.camera_rig.cine_set(_pose(v), 70.0)
	if _f < WAIT:
		return false
	var img := p.get_viewport().get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [_out, _tag, v])
	print("W143SHOT ", v)
	_i += 1
	_f = 0
	if _i >= VIEWS.size():
		Game.world.get_tree().quit()
		return true
	_begin()
	return false


func _begin() -> void:
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(HOURS[_i])
	for n in Game.world.get_tree().root.find_children("*", "Weather", true, false):
		(n as Weather).set_state(&"clear", true)
	var p := Game.player as Player
	if VIEWS[_i] == "hero_noon":
		p.camera_rig.cine_clear()
		p.camera_rig.reset_view(0.0, -0.1)
