class_name PowerTry
extends CanvasLayer
## Wave 150: TRY IT and the FIRST LESSON. One plate low in the middle of the glass: the picture of the move, its name, the one line of how to do it; it lights up when the player has done it.
##   TRY IT   (HERO POWERS screen) starts the DEMO sandbox (everything unlocked, nobody can hurt him, the real save untouched), puts the hero where the move can be done and sets up what it
##            needs: a roof over the street, a wall in front of him, a few guards. AGAIN does it once more, NEXT goes on to the next move of the same page, the cross ends it.
##   LESSON   four moves in a row: TELEPORT, SWING, FLY, the POWERS wheel. In the first run of a new player it comes up by itself where he stands (never in a cutscene, a car, a room or a
##            fight), and SKIP ends it for good (UiSettings.moves_lesson_done).
## A move counts as done by what the game itself counts (_mark / _done), not by the button: a swing by any way is a swing.

const LESSON: Array[StringName] = [&"blink", &"swing", &"fly", &"wheel"]
const WHEEL_ROW := {"id": &"wheel", "name": "POWERS WHEEL", "icon": &"wheel", "how": "Hold POWERS, slide to a picture, let go.", "place": &"street"}
const BUTTON := {&"blink": &"teleport_now", &"blink_far": &"teleport_now", &"blink_roof": &"teleport_now", &"air_blink": &"teleport_now", &"swing": &"snake", &"climb": &"snake", &"fly": &"fly", &"slam": &"slam_now",
	&"zip": &"snake_zip", &"jump": &"jump", &"super_jump": &"jump", &"double_jump": &"jump", &"burst": &"jump", &"glide": &"jump", &"vault": &"jump", &"wall_run": &"jump", &"crouch": &"crouch", &"slide": &"crouch",
	&"fire": &"fire", &"blast": &"snake_blast", &"melee": &"more", &"throw": &"more", &"gadget": &"more", &"takedown": &"takedown", &"warp_grab": &"grab", &"pulse": &"pulse", &"sprint": &"", &"roll": &""}
const FOLD_AFTER := 14.0             ## s: in the first run the plate shrinks to one line when the player does something else (a tap opens it again)
const STEP_LIMIT := 75.0            ## s the first lesson waits for one move before it goes on by itself

static var instance: PowerTry
static var force_lesson := false    ## tests: the first lesson starts under Game.autostart too

var id: StringName = &""
var lesson := false
var in_run := false                 ## the lesson of the first run (no sandbox)
var step := 0
var done := false
var finished := 0                   ## moves done since it opened (tests)
var t := 0.0
var _done_t := 0.0
var _base := {}
var _next_r := Rect2()
var _again_r := Rect2()
var _x_r := Rect2()
var _plate := Rect2()
var _c: Control
var _wait := 0.0
var _start := {}                    ## the counts when the lesson began: a move he has used since is not taught again
var folded := false


static func of(hud: Node) -> PowerTry:
	if not is_instance_valid(instance):
		instance = PowerTry.new()
		instance.name = "PowerTry"
		instance.layer = 10
		hud.add_child(instance)
	return instance


static func up() -> bool:
	return is_instance_valid(instance) and instance.id != &""


## The touch button to ring (&"" none).
static func button() -> StringName:
	return StringName(BUTTON.get(instance.id, &"ability")) if up() and not instance.done else &""


## From the HERO POWERS screen: into the sandbox (a running game is saved and left first), then the move.
static func open(move: StringName, as_lesson := false) -> bool:
	var hud := Game.get_tree().get_first_node_in_group(&"hud") as Hud
	if hud == null:
		return false
	if not DemoMode.active:
		if Game.state != &"menu":
			if Game.progress != null and Game.progress.has_method(&"save_file"):
				Game.progress.call(&"save_file")
			Game.state = &"menu"
		FreeRoam.end()
		if not DemoMode.enter():
			return false
	Game.state = &"play"
	var me := of(hud)
	me.in_run = false
	me.lesson = as_lesson
	me.step = 0
	me.begin(LESSON[0] if as_lesson else move)
	return true


## The first lesson of a new player, where he stands.
static func first_lesson(hud: Hud) -> bool:
	if hud == null or hud.settings == null or hud.settings.moves_lesson_done or up():
		return false
	var me := of(hud)
	me.in_run = true
	me.lesson = true
	me.step = 0
	me.begin(LESSON[0])
	me._start = me._mark()
	me._base = me._start                # (his first tap may come in the moment the plate appears: it counts)
	me._wait = 0.0
	if hud.touch is TouchControls:
		(hud.touch as TouchControls).last_power = &""
	return true


## In the first run: has he already done `move` by himself since the lesson began?
func _known(move: StringName) -> bool:
	if not in_run or _start.is_empty():
		return false
	if move == &"wheel":
		return false
	var m := _mark()
	var k := String(move)
	return m.has(k) and int(m[k]) > int(_start[k])


static func _hero() -> Player:
	return Game.player as Player if is_instance_valid(Game.player) else null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_c)
	_c.draw.connect(_draw)
	Game.state_changed.connect(_on_state)


func _on_state(s: StringName) -> void:
	if s == &"menu":
		end()


func row() -> Dictionary:
	return WHEEL_ROW if id == &"wheel" else PowerCatalog.row(id)


func begin(move: StringName) -> void:
	id = move
	done = false
	t = 0.0
	folded = false
	_done_t = 0.0
	var p := _hero()
	if p == null:
		id = &""
		return
	if not in_run:
		_place(p, StringName(row().get("place", &"street")))
	_wait = 0.35
	_base = {}
	_c.queue_redraw()


func end() -> void:
	id = &""
	if _c != null:
		_c.queue_redraw()


func again() -> void:
	begin(id)


func next() -> void:
	if lesson:
		step += 1
		while step < LESSON.size() and (_known(LESSON[step]) or (LESSON[step] == &"fly" and not SnakePower.flight_unlocked())):
			step += 1
		if step >= LESSON.size():
			_lesson_over(false)
			return
		begin(LESSON[step])
		return
	var list := PowerCatalog.in_cat(StringName(PowerCatalog.row(id).get("cat", &"move")))
	for i in list.size():
		if list[i]["id"] == id:
			begin(list[(i + 1) % list.size()]["id"])
			return


func _lesson_over(skipped: bool) -> void:
	if in_run:
		var hud := get_parent() as Hud
		if hud != null and hud.settings != null:
			hud.settings.moves_lesson_done = true
			if not Game.autostart:
				hud.settings.save()
	if not skipped:
		Game.say("YOU KNOW THE MOVES  MORE IN HERO POWERS", 3.0)
		Haptics.play(&"level_up")
		Sfx.play(&"ui_upgrade")
	end()


# ---------------------------------------------------------------------------------------------------------------------
# the place
# ---------------------------------------------------------------------------------------------------------------------

func _ray(p: Player, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, Game.L_WORLD)
	return p.get_world_3d().direct_space_state.intersect_ray(q)


## A street spot with air over it, a wall of a building beside it, and its roof: looked for once around the spawn.
static var _spot := {}


func _find(p: Player) -> Dictionary:
	if not _spot.is_empty():
		return _spot
	var base := Game.SPAWN + Vector3(0.0, 1.0, 0.0)
	var out := {"street": Game.SPAWN, "yaw": 0.0}
	var best := 0.0
	for k in 32:
		var a := TAU * float(k) / 32.0
		var d := Vector3(sin(a), 0.0, cos(a))
		var h := _ray(p, base, base + d * 60.0)
		if h.is_empty() or absf((h["normal"] as Vector3).y) > 0.2:
			continue
		var wall: Vector3 = h["position"]
		var n: Vector3 = h["normal"]
		var top := _ray(p, wall - n * 1.6 + Vector3(0.0, 90.0, 0.0), wall - n * 1.6)
		if top.is_empty() or (top["normal"] as Vector3).y < 0.7:
			continue
		var ht := (top["position"] as Vector3).y
		if ht >= 7.0 and ht <= 12.0 and not out.has("low"):
			out["low"] = wall + n * 3.0
			out["low_n"] = n
		if ht > 14.0 and ht < 60.0 and (best == 0.0 or absf(ht - 26.0) < absf(best - 26.0)):
			best = ht
			out["wall"] = wall + n * 3.0
			out["n"] = n
			out["roof"] = (top["position"] as Vector3) + n * 0.5
	_spot = out
	return out


func _place(p: Player, place: StringName) -> void:
	if is_instance_valid(p.vehicle) and is_instance_valid(Game.vehicles):
		(Game.vehicles as VehicleManager).exit_vehicle()
	var ig := InteriorGameplay.instance
	if ig != null and ig.active:
		ig.leave(true)
	p.snake.cancel()
	if is_instance_valid(Game.enemies) and place != &"range":
		(Game.enemies as EnemyManager).clear()
	Game.heat = 0.0
	var f := _find(p)
	var at: Vector3 = f["street"]
	var look := Vector3(0.0, 0.0, -1.0)
	match place:
		&"wall":
			if f.has("low") and id in [&"blink_roof"]:
				at = f["low"]
				look = -(f["low_n"] as Vector3)
			elif f.has("wall"):
				at = f["wall"]
				look = -(f["n"] as Vector3)
			at.y = 0.1
		&"roof", &"air":
			if f.has("roof"):
				at = f["roof"]
				look = f["n"]
	p.teleport_to(at + Vector3(0.0, 0.1, 0.0))
	p.camera_rig.yaw = atan2(-look.x, -look.z)
	p.camera_rig.pitch = -0.1 if place != &"street" else -0.02
	p.energy = p.max_energy
	p.snake.energy = SnakePower.max_energy()
	if place == &"air":
		p.snake._start_flight(false)
	elif place == &"range":
		_guards(p, 3)


func _guards(p: Player, n: int) -> void:
	var mgr := Game.enemies as EnemyManager
	if mgr == null:
		return
	mgr.clear()
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	for i in n:
		var at := p.global_position + fwd * (11.0 + 2.0 * float(i % 2)) + right * (float(i) - float(n - 1) * 0.5) * 4.0
		mgr.spawn(&"operative", at, id != &"takedown")
	p.camera_rig.pitch = -0.04


# ---------------------------------------------------------------------------------------------------------------------
# done?
# ---------------------------------------------------------------------------------------------------------------------

## What the game has counted so far (taken when the move begins; the move is done when its own number has grown).
func _mark() -> Dictionary:
	var p := _hero()
	if p == null:
		return {}
	var sn := p.snake
	var vb := p.verbs
	var war := SnakeWar.instance if is_instance_valid(SnakeWar.instance) else null
	var hud := get_parent() as Hud
	var tc := hud.touch as TouchControls if hud != null else null
	var sb := SnakeBlasts.instance
	return {"blink": p.quick_blink.count, "swing": sn.swings, "zip": sn.zips, "climb": sn.climbs, "fly": sn.flights, "double_jump": sn.double_jumps, "super_jump": sn.super_jumps, "slam": vb.slams,
		"wall_run": vb.wall_runs, "burst": vb.bursts, "warp_grab": vb.grabs, "vault": p.traversal.count, "roll": sn.flight.rolls, "takedown": p.cover.takedowns, "blast": sb.thrown if is_instance_valid(sb) else 0,
		"species": String(sb.species) if is_instance_valid(sb) else "", "shots": p.weapon.shots_fired if p.weapon != null else 0, "cd": war.cd.duplicate() if war != null else {}, "verbs": p.qverbs.uses.duplicate(),
		"power": tc.last_power if tc != null else &"", "y": p.global_position.y, "pos": p.global_position}


func _done() -> bool:
	var p := _hero()
	if p == null or _base.is_empty():
		return false
	var m := _mark()
	match id:
		&"blink_far":
			return p.quick_blink.count > int(_base["blink"]) and _far
		&"blink_roof":
			return p.quick_blink.count > int(_base["blink"]) and p.global_position.y > float(_base["y"]) + 3.0
		&"air_blink":
			return p.quick_blink.count > int(_base["blink"]) and (p.air_time > 0.0 or p.snake.active())
		&"sprint":
			return p.sprinting
		&"jump":
			return p.air_time > 0.15
		&"crouch":
			return p.cover.crouching and not p.cover.sliding
		&"slide":
			return p.cover.sliding
		&"glide":
			return p.gliding
		&"phase":
			var q := p.quantum as Quantum
			return q != null and q.phase.active()
		&"marker":
			return p.quantum != null and bool(p.quantum.get(&"has_beacon"))
		&"superpose":
			return p.quantum != null and p.quantum.get(&"clone") != null
		&"entangle":
			return p.quantum != null and not (p.quantum.get(&"links") as Array).is_empty()
		&"collapse":
			return p.quantum != null and float(p.quantum.get(&"cd_collapse")) > 0.0
		&"shield", &"slip", &"arc":
			return int((m["verbs"] as Dictionary).get(id, 0)) > int((_base["verbs"] as Dictionary).get(id, 0))
		&"pulse":
			return p.pulse != null and p.pulse.cool > 0.0
		&"species":
			return m["species"] != _base["species"]
		&"fire":
			return int(m["shots"]) >= int(_base["shots"]) + 3
		&"melee":
			return Input.is_action_pressed(&"melee")
		&"throw":
			return Input.is_action_pressed(&"throw_item")
		&"gadget":
			return Input.is_action_pressed(&"gadget")
		&"ult":
			return Input.is_action_pressed(&"ultimate")
		&"wheel":
			return m["power"] != _base["power"]
	if SnakeRows.has(id):
		var war := SnakeWar.instance if is_instance_valid(SnakeWar.instance) else null
		return (war != null and (war.cd_left(id) > 0.0 and not (_base["cd"] as Dictionary).has(id) or war.armed == id)) or m["power"] == id
	var k := String(id)
	return m.has(k) and _base.has(k) and int(m[k]) > int(_base[k])


var _far := false


func _physics_process(delta: float) -> void:
	if id == &"" or not Game.is_playing():
		return
	t += delta / maxf(Engine.time_scale, 0.05)
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			var hud := get_parent() as Hud
			if hud != null and hud.touch is TouchControls:
				(hud.touch as TouchControls).last_power = &""
			_base = _mark()
			_far = false
		return
	if not in_run and DemoMode.active:
		Game.heat = 0.0                                       # the safe place: nobody comes for him while he tries a move
	var p := _hero()
	if p != null and p.quick_blink.held:
		_far = true
	if not done and _done():
		done = true
		finished += 1
		_done_t = 1.6 if lesson else 0.0
		Haptics.play(&"reward")
		Sfx.play(&"pickup")
		_c.queue_redraw()
	elif done and _done_t > 0.0:
		_done_t -= delta
		if _done_t <= 0.0:
			next()
	elif lesson and in_run and not done and t > STEP_LIMIT:
		next()
	elif lesson and in_run and not done and t > FOLD_AFTER and t - delta <= FOLD_AFTER:
		folded = true


func _process(_d: float) -> void:
	visible = id != &"" and Game.state == &"play" and not MapScreen.up and not (in_run and _busy_elsewhere())
	if visible:
		_c.queue_redraw()


## The first run's plate waits while he is in a building, in a vehicle or in a room: it is about the street.
func _busy_elsewhere() -> bool:
	var p := _hero()
	return p != null and (InteriorGameplay.active or (RailWorld.instance != null and RailWorld.instance.riding(p.global_position)) or is_instance_valid(p.vehicle) or (TowerFloors.instance != null and TowerFloors.inside(p.global_position)))


# ---------------------------------------------------------------------------------------------------------------------
# the plate
# ---------------------------------------------------------------------------------------------------------------------

func _layout() -> float:
	var vp := _c.get_viewport_rect().size
	var s := TouchControls.touch_scale(vp)
	var left := UiUtil.insets(vp).x + 330.0 * s
	var right := vp.x - UiUtil.insets(vp).y - 600.0 * s
	if UiSettings.s_left_hand:
		left = UiUtil.insets(vp).x + 600.0 * s
		right = vp.x - UiUtil.insets(vp).y - 330.0 * s
	var w := clampf(right - left, 300.0 * s, 660.0 * s)
	var x := (left + right) * 0.5 - w * 0.5
	_plate = Rect2(x, vp.y - UiUtil.insets_v(vp).y - 132.0 * s, w, 122.0 * s)
	var bh := 84.0 * s
	if folded and not done:
		var fw := minf(w - bh - 6.0 * s, 360.0 * s)
		_plate = Rect2((left + right) * 0.5 - (fw + bh + 6.0 * s) * 0.5, _plate.end.y - bh * 0.9, fw, bh * 0.9)
		_x_r = Rect2(_plate.end.x + 6.0 * s, _plate.position.y, bh, bh * 0.9)
		_next_r = Rect2()
		_again_r = Rect2()
		return s
	_x_r = Rect2(_plate.end.x - bh, _plate.position.y - bh * 0.9 - 4.0 * s, bh, bh * 0.9)
	_next_r = Rect2(_x_r.position.x - 128.0 * s, _x_r.position.y, 122.0 * s, _x_r.size.y)
	_again_r = Rect2(_next_r.position.x - 128.0 * s, _x_r.position.y, 122.0 * s, _x_r.size.y) if not lesson else Rect2()
	return s


func _draw() -> void:
	if id == &"" or Game.state != &"play":
		return
	var s := _layout()
	var font := UiUtil.font()
	var r := row()
	var col: Color = UiUtil.GREEN if done else PowerCatalog.CAT_COLORS.get(r.get("cat", &"move"), UiUtil.CYAN)
	UiKit.panel(_c, _plate, s, col, true, 12.0, true)
	var ir := _plate.size.y * 0.38
	var ic := Vector2(_plate.position.x + ir + 14.0 * s, _plate.get_center().y)
	PowerCatalog.draw_icon(_c, r["icon"], ic, ir, col.lerp(Color.WHITE, 0.6))
	var x := ic.x + ir + 14.0 * s
	var w := _plate.end.x - x - 12.0 * s
	var head := Tr.t(str(r["name"]))
	if lesson:
		head = "%d/%d  %s" % [step + 1, LESSON.size(), head]
	if done:
		head += "   " + Tr.t("DONE")
	_c.draw_string(font, Vector2(x, _plate.position.y + (34.0 if not folded or done else 48.0) * s), head, HORIZONTAL_ALIGNMENT_LEFT, w, UiUtil.fit_size(font, head, w, int(27.0 * s)), col.lerp(Color.WHITE, 0.4))
	if not folded or done:
		_c.draw_multiline_string(font, Vector2(x, _plate.position.y + 62.0 * s), Tr.t(str(r["how"])), HORIZONTAL_ALIGNMENT_LEFT, w, int(21.0 * s), 3, Color(1, 1, 1, 0.97))
	var words := [[_next_r, "SKIP" if lesson and not done else "NEXT"], [_x_r, "X"]] if _next_r.has_area() else [[_x_r, "X"]]
	if _again_r.has_area():
		words.append([_again_r, "AGAIN"])
	for e: Array in words:
		var br: Rect2 = e[0]
		UiKit.panel(_c, br, s, col if e[1] != "X" else UiUtil.AMBER, done and e[1] != "X", 8.0)
		var tx: String = Tr.t(str(e[1])) if e[1] != "X" else "X"
		_c.draw_string(font, Vector2(br.position.x, br.get_center().y + 8.0 * s), tx, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, UiUtil.fit_size(font, tx, br.size.x - 10.0 * s, int(21.0 * s)), Color(1, 1, 1, 0.97))


func _input(event: InputEvent) -> void:
	if id == &"" or not visible or not (event is InputEventScreenTouch) or not (event as InputEventScreenTouch).pressed:
		return
	_layout()
	var pos := (event as InputEventScreenTouch).position
	if _x_r.has_point(pos):
		Sfx.play(&"ui_back")
		if lesson:
			_lesson_over(true)
		else:
			end()
	elif folded and not done and _plate.has_point(pos):
		folded = false
		t = 0.0
	elif _next_r.has_point(pos):
		Sfx.play(&"ui_tap")
		if lesson and not done:
			_lesson_over(true)                               # SKIP: the whole lesson, for good
		else:
			next()
	elif _again_r.has_area() and _again_r.has_point(pos):
		Sfx.play(&"ui_tap")
		again()
	else:
		return
	get_viewport().set_input_as_handled()
