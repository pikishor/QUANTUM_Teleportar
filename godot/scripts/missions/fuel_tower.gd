extends Node3D
## w149-play (preloaded by JobTwists as FuelTower): DEMOLITION brings down something big. Over the fuel stack of each site stands a VAEL FUEL TOWER (three legs, two tanks, a red beacon,
## 19 m). PULSE the stack, walk onto it or SHOOT the drums (SHOTS rounds): the drums blow, the fire climbs the tanks one after the other, and the tower TOPPLES across the street with a
## shock ring, a line of fires and a blast that takes foes, cars and props along its whole length. It lies burning, then sinks away. One draw (its own mesh).

const Twists := preload("res://scripts/missions/job_twists.gd")
const HEIGHT := 19.0
const SHOTS := 6
const CHAIN := [[0.3, 6.5, 6.0], [0.7, 11.5, 7.5], [1.05, 16.0, 5.5]]      ## [s after ignition, height, radius] of the blasts up the tower
const FALL_AT := 1.15
const FALL_TIME := 1.5
const LIE := 9.0

static var felled := 0                   ## towers brought down (tests)
static var _mesh: ArrayMesh

var state: StringName = &"stand"         ## stand | chain | down
var hits := 0
var angle := 0.0                         ## rad it leans (tests)
var fall_dir := Vector3.FORWARD
var on_shot_open: Callable               ## JobTwists: enough rounds in the drums
var on_impact: Callable
var _t := 0.0
var _down_t := 0.0
var _next := 0
var _body: StaticBody3D
var _mi: MeshInstance3D


func _ready() -> void:
	top_level = true


## Stand it at `at` (ground); it will fall along `dir`.
func setup(at: Vector3, dir: Vector3) -> void:
	position = at
	fall_dir = dir
	_mi = MeshInstance3D.new()
	_mi.mesh = mesh()
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)
	_body = StaticBody3D.new()                                 # on the enemy layer: rounds hit it, nobody walks into it
	_body.collision_layer = Game.L_ENEMY
	_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.3
	cyl.height = 7.0
	cs.shape = cyl
	cs.position = Vector3(0.0, 3.5, 0.0)
	_body.add_child(cs)
	_body.set_meta(&"on_shot", Callable(self, &"shot"))
	add_child(_body)


## A round in the drums or the legs.
func shot(at: Vector3) -> void:
	if state != &"stand":
		return
	hits += 1
	FX.burst(at, Color(1.0, 0.6, 0.2), 8, 6.0, 0.4, 8.0, 0.8)
	if hits == 1:
		Game.say("THE FUEL TOWER: KEEP SHOOTING", 1.8)
	if hits >= SHOTS and on_shot_open.is_valid():
		on_shot_open.call()


## The chain starts (the stack below has just gone up).
func ignite() -> void:
	if state != &"stand":
		return
	state = &"chain"
	_t = 0.0
	_next = 0
	_body.queue_free()
	Game.say("FUEL TOWER COMING DOWN!", 2.2)


func seconds_to_impact() -> float:
	return FALL_AT + FALL_TIME


func _process(delta: float) -> void:
	if state == &"stand":
		return
	if state == &"down":
		_down_t += delta
		if _down_t > LIE:
			position.y -= delta * 1.6
			if _down_t > LIE + 3.0:
				queue_free()
		return
	_t += delta
	while _next < CHAIN.size() and _t >= float(CHAIN[_next][0]):
		var c: Array = CHAIN[_next]
		var at := global_position + Vector3(0.0, float(c[1]), 0.0)
		FX.blast(at, float(c[2]), Color(1.0, 0.55, 0.15), 0.6, -1, 3.0)
		Spectacle.shatter(at, Vector3.ZERO, Color(1.0, 0.55, 0.2), true, global_position.y)
		Sfx.play_at(&"boom", at, 0.0, 1.0 - 0.12 * float(_next))
		FX.shake(0.5)
		_next += 1
	if _t < FALL_AT:
		rotation = Vector3.ZERO
		position.x += sin(_t * 60.0) * 0.012                     # it shudders before it goes
		return
	var k := clampf((_t - FALL_AT) / FALL_TIME, 0.0, 1.0)
	angle = PI * 0.5 * 0.97 * k * k
	basis = Basis(Vector3.UP.cross(fall_dir).normalized(), angle)
	if k >= 1.0:
		_impact()


func _impact() -> void:
	state = &"down"
	_down_t = 0.0
	felled += 1
	var base := global_position
	for s: float in [4.0, 9.0, 14.0, 18.5]:
		var at := base + fall_dir * s + Vector3(0.0, 0.8, 0.0)
		FX.blast(at, 7.0 if s > 5.0 else 5.0, Color(1.0, 0.5, 0.12), 0.7, -1, 6.0)
		if Breakables.current != null:
			Breakables.current.blast(at, 8.0)
	var mid := base + fall_dir * 11.0
	Game.explode(mid + Vector3(0.0, 1.0, 0.0), 13.0, {"enemy_dmg": 400.0, "car_dmg": 220.0, "player_dmg": 0.0, "color": Color(1.0, 0.5, 0.15)})
	Spectacle.ring(mid + Vector3(0.0, 0.2, 0.0), 30.0, Color(1.0, 0.65, 0.3), 0.9)
	Spectacle.ring(mid + Vector3(0.0, 0.25, 0.0), 17.0, Color(1.0, 0.9, 0.7), 0.55)
	FX.shake(1.0)
	GameFeel.fire(&"slam")
	Sfx.crash_at(mid, 1.0, &"car", true)
	Sfx.play_at(&"boom", mid, 4.0, 0.55)
	if on_impact.is_valid():
		on_impact.call()


static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.34, 0.37, 0.44)
	var tank := Color(0.95, 0.42, 0.08)
	var band := Color(0.42, 0.16, 0.62)
	var white := Color(0.92, 0.93, 0.95)
	var red := Color(0.85, 0.08, 0.05)
	for i in 3:                                                          # three legs leaning in, braced
		var a := TAU * float(i) / 3.0 + 0.5
		var foot := Vector3(cos(a), 0.0, sin(a)) * 3.4
		var head := Vector3(cos(a), 0.0, sin(a)) * 1.3 + Vector3(0.0, 9.0, 0.0)
		_strut(st, foot, head, 0.42, steel)
		var b := TAU * float(i + 1) / 3.0 + 0.5
		var other := Vector3(cos(b), 0.0, sin(b)) * 3.4
		_strut(st, foot.lerp(head, 0.25), other.lerp(Vector3(cos(b), 0.0, sin(b)) * 1.3 + Vector3(0.0, 9.0, 0.0), 0.5), 0.16, steel * 0.8)
		Twists._solid(st, foot + Vector3(0.0, 0.3, 0.0), Vector3(1.1, 0.6, 1.1), Color(0.95, 0.72, 0.1), Vector2(0.7, 0.7), -a)
	Twists._drum(st, Vector3(0.0, 5.4, 0.0), 1.7, 0.6, steel * 0.7, 12, 2.6)        # the lower tank
	Twists._drum(st, Vector3(0.0, 6.0, 0.0), 2.6, 3.4, tank, 14)
	Twists._drum(st, Vector3(0.0, 7.1, 0.0), 2.66, 0.9, band, 14)
	Twists._drum(st, Vector3(0.0, 9.4, 0.0), 2.6, 0.9, tank * 0.8, 14, 0.8)
	Twists._drum(st, Vector3(0.0, 10.3, 0.0), 0.55, 1.2, steel, 8)
	Twists._drum(st, Vector3(0.0, 11.5, 0.0), 1.9, 3.0, white, 12)                  # the upper tank
	Twists._drum(st, Vector3(0.0, 12.4, 0.0), 1.96, 0.7, red, 12)
	Twists._drum(st, Vector3(0.0, 13.5, 0.0), 1.96, 0.35, band, 12)
	Twists._drum(st, Vector3(0.0, 14.5, 0.0), 1.9, 0.8, white * 0.85, 12, 0.3)
	for i in 4:                                                          # the mast, red and white
		Twists._drum(st, Vector3(0.0, 15.3 + float(i) * 0.9, 0.0), 0.22, 0.9, red if i % 2 == 0 else white, 6)
	Twists._box(st, Vector3(0.0, 19.1, 0.0), Vector3(0.7, 0.5, 0.7), Color(1.0, 0.15, 0.1))
	for sgn: float in [-1.0, 1.0]:                                       # lit hazard signs on both faces
		Twists._box(st, Vector3(0.0, 7.6, 2.7 * sgn), Vector3(1.5, 1.5, 0.08), Color(1.0, 0.85, 0.15), PI * 0.25)
		Twists._box(st, Vector3(0.0, 7.6, 2.76 * sgn), Vector3(0.22, 0.85, 0.06), Color(0.08, 0.06, 0.02))
	st.set_material(Twists._light())
	_mesh = st.commit()
	return _mesh


## A square strut from `a` to `b`, shaded.
static func _strut(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	var y := x.cross(d).normalized()
	var k := [0.62, 0.95, 0.5, 0.8]
	var c := [x + y, -x + y, -x - y, x - y]
	for i in 4:
		var p0: Vector3 = c[i] * (w * 0.5)
		var p1: Vector3 = c[(i + 1) % 4] * (w * 0.5)
		for v: Vector3 in [a + p0, a + p1, b + p1, a + p0, b + p1, b + p0]:
			var l := col.srgb_to_linear()
			st.set_color(Color(l.r * float(k[i]), l.g * float(k[i]), l.b * float(k[i])))
			st.add_vertex(v)
