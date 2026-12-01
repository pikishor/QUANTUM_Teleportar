extends RefCounted
## Look-dev bot of wave 134 (w134-weapons): the four energy weapons in the hero's hands on the street, a line of troopers ahead, the touch HUD on. Each weapon gets 4 game seconds:
## 0-0.6 idle, then its own action: SOLAR held until it overheats and vents, HEXCHARGE a tap then a full charge, EMBERFANG a tap that lunges, ZENITH a full charge through the line.
##   BOT_RES=2400x1080 BOT_USER_ARGS="--touch" ENGINE_ARGS="--fixed-fps 12" QUALITY=1 tools/bot.sh res://tests/bot_energy_w134.gd /tmp/out/e 6 32
## BOT_W134=w_zenith limits it to one weapon.

const SLOT := 4.0
var _ids: Array[StringName] = [&"w_solar", &"w_hex", &"w_fang", &"w_zenith"]
var _p: Player
var _t := 0.0
var _i := -1
var _every := 6
var _count := 32
var _start := Vector3.ZERO
var _fwd := Vector3.FORWARD


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=", true, 1)
		if kv.size() > 1:
			if kv[0] == "every":
				_every = maxi(1, int(kv[1]))
			elif kv[0] == "count":
				_count = maxi(1, int(kv[1]))
	var one := OS.get_environment("BOT_W134")
	if one != "":
		_ids = [StringName(one)]


func _setup() -> void:
	_p = Game.player as Player
	var mgr := Game.enemies as EnemyManager
	mgr.patrol_groups().clear()
	mgr.clear()
	WeaponDefs.hero_mode = true
	Hunters.on = false
	if Game.missions != null:
		Game.missions.contracts.enabled = false
	Encounters.current.enabled = false
	_p.max_hp = 1.0e6
	_p.hp = _p.max_hp
	_p.invuln = 600.0
	_start = _p.global_position
	var space := _p.get_world_3d().direct_space_state
	for k in 24:
		var yaw := TAU * float(k) / 24.0
		var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var q := PhysicsRayQueryParameters3D.create(_start + Vector3(0.0, 1.1, 0.0), _start + Vector3(0.0, 1.1, 0.0) + f * 40.0, 1 | 8)
		q.exclude = [_p.get_rid()]
		if space.intersect_ray(q).is_empty():
			_fwd = f
			break


func _next() -> void:
	_i += 1
	var mgr := Game.enemies as EnemyManager
	mgr.clear()
	_p.global_position = _start
	_p.velocity = Vector3.ZERO
	var id := _ids[_i % _ids.size()]
	_p.weapon.switch_to(id, true)
	_p.weapon.reset()
	var near := 6.0 if id == &"w_fang" else (9.0 if id == &"w_hex" else 14.0)
	for k in (5 if id == &"w_zenith" else 2):
		var d := mgr.spawn(&"shield" if (id == &"w_hex" and k == 0) else &"operative", _start + _fwd * (near + 5.0 * float(k)) + _fwd.cross(Vector3.UP) * (0.0 if id == &"w_zenith" or k == 0 else 2.5), false)
		if d != null:
			d.set_physics_process(false)
			var to := _start - d.global_position
			d.set(&"yaw", atan2(-to.x, -to.z))
	_p.camera_rig.aim_at(_start + Vector3(0.0, 1.1, 0.0) + _fwd * 30.0)


func step(_tt: float, delta: float) -> bool:
	if Game.player == null or Game.enemies == null or Game.missions == null:
		return false
	if _p == null:
		_setup()
	Game.state = &"play"
	_t += delta
	var slot := int(floor(_t / SLOT))
	if slot != _i:
		Input.action_release(&"fire")
		_next()
	var lt := _t - float(slot) * SLOT
	var id := _ids[_i % _ids.size()]
	var down := false
	match id:
		&"w_solar":
			down = lt > 0.6 and lt < 3.4
		&"w_hex":
			down = (lt > 0.6 and lt < 0.68) or (lt > 1.4 and lt < 2.6)
		&"w_fang":
			down = (lt > 0.8 and lt < 0.88) or (lt > 2.2 and lt < 2.28)
		&"w_zenith":
			down = lt > 0.6 and lt < 2.0
	if lt < 2.0:
		_p.camera_rig.aim_at(_start + Vector3(0.0, 1.1, 0.0) + _fwd * 30.0)
	if down:
		Input.action_press(&"fire")
	else:
		Input.action_release(&"fire")
	var f: int = Dev.get(&"_frame")
	if f >= _every * _count:
		Input.action_release(&"fire")
		return true
	return false
