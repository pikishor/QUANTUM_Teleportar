extends RefCounted
## w144-hero-city look-dev bot: plain walk frames of the hero and the city at phone size (844x390, HUD off), no blasts, so a before / after pair is the
## same picture. Saves W144_OUT/<tag>_<view>.png:
##   run_a / run_b      the gameplay camera behind the hero sprinting down a core sidewalk at noon (two stride phases)
##   aim_fire           the hero aiming and firing (the fire action held): recoil
##   hit                one frame after a hit from his right (PlayerBody.flinch)
##   vault              the hero in the middle of a vault (Traversal)
##   street_noon / street_dusk / avenue_noon   the city alone, the street poses of bot_w143_city_look.gd
##   W144_VIEWS=a,b   only these views
##   tools/w144_hero_city.sh TAG QUALITY OUTDIR
const ALL_VIEWS := ["run_a", "run_b", "aim_fire", "hit", "vault", "street_noon", "street_dusk", "avenue_noon"]
const HOURS := {"street_dusk": 18.7}
const WAIT := 70

var VIEWS: Array = []
var _i := -1
var _f := 0
var _out := OS.get_environment("W144_OUT")
var _tag := OS.get_environment("W144_TAG")


func _init() -> void:
	var only := OS.get_environment("W144_VIEWS")
	for v in ALL_VIEWS:
		if only == "" or only.split(",").has(v):
			VIEWS.append(v)


func _pose(v: String) -> Transform3D:
	if v == "avenue_noon":
		return Transform3D.IDENTITY.looking_at(Vector3(0.0, 3.0, -60.0) - Vector3(0.0, 4.0, 120.0), Vector3.UP).translated(Vector3(0.0, 4.0, 120.0))
	var e := Vector3(12.5, 1.7, 70.0)
	return Transform3D(Basis.looking_at(Vector3(6.0, 4.0, -40.0) - e, Vector3.UP), e)


func _release() -> void:
	for a: StringName in [&"move_forward", &"sprint", &"aim", &"fire"]:
		if InputMap.has_action(a):
			Input.action_release(a)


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
	var shot_at := WAIT
	match v:
		"run_a", "run_b":
			if _f == 30:
				Input.action_press(&"move_forward")
				Input.action_press(&"sprint")
			shot_at = 30 + (22 if v == "run_a" else 26)
		"aim_fire":
			if _f == 30:
				Input.action_press(&"aim")
			if _f == 45:
				Input.action_press(&"fire")
			shot_at = 49
		"hit":
			if _f == 40:
				var b := p.body as PlayerBody
				var yw := b.rotation.y
				b.flinch(1.3, b.global_position + Vector3(cos(yw), 0.0, -sin(yw)) * 6.0)
			shot_at = 43
		"vault":
			if _f == 40:
				var fwd := -p.camera_rig.global_transform.basis.z
				fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
				p.traversal._begin(p, {"kind": Traversal.Kind.VAULT, "to": p.global_position + fwd * 2.2, "dir": fwd, "h": 1.0})
			shot_at = 44
		_:
			p.camera_rig.cine_set(_pose(v), 70.0)
	if _f < shot_at:
		return false
	var img := p.get_viewport().get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [_out, _tag, v])
	print("W144SHOT ", v)
	_release()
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
		city.day_night.set_hour(float(HOURS.get(VIEWS[_i], 12.0)))
	for n in Game.world.get_tree().root.find_children("*", "Weather", true, false):
		(n as Weather).set_state(&"clear", true)
	var p := Game.player as Player
	_release()
	p.camera_rig.cine_clear()
	p.teleport_to(Vector3(12.5, 0.5, 64.0) if String(VIEWS[_i]).begins_with("run") else Vector3(12.5, 0.5, 40.0))
	p.camera_rig.reset_view(0.0, -0.1)
