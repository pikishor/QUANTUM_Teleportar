class_name DoorMarkers
extends Node3D
## The glowing doors of the city: ONE MultiMesh (one draw call) with a door-frame sheet on the facade and a pulsing pad on the sidewalk in front, per door of `Game.world.doors`
## (scripts/world/city_doors.gd). Colour = interior type (InteriorData.COLORS). A door whose mission is still open glows brighter; a door a rumour pointed at brighter still.
## Built once from the door list; hidden while the player is inside an interior (the city is hidden then anyway). Costs nothing per frame.

const MB := preload("res://scripts/world/mesh_builder.gd")
const SHADER := preload("res://scripts/interiors_gameplay/door_glow.gdshader")

var mmi: MultiMeshInstance3D
var count := 0
var doors: Array[Dictionary] = []
## w146-world-hero (paying for the LANTERN ROW in the MED triangle budget): the MultiMesh drew every one of the city's ~2100 doors (4 triangles each, 8.5k triangles in every frame
## that saw the city) although a door glow beyond the fog is under a pixel. Now only the doors within WINDOW_R m of the camera are in the drawn part of the MultiMesh
## (visible_instance_count; re-filled when the camera moved STEP m); the instance count, the colours of open / hinted doors and every door near the hero are as before.
## W146D_OLD=1: every door drawn (the wave 145 marker).
const WINDOW_R := 300.0
const STEP := 24.0
## w146 (checker): the glow fades out with the view distance and is gone at FADE_END m, inside the radius the window always holds (WINDOW_R - STEP), so a marker never pops in or
## out at the window's edge (the glow shader ignores the fog). A rumour-hinted door (alpha 1) stays in the drawn part at ANY distance and never fades: it is the player's target.
const FADE_END := WINDOW_R - STEP - 6.0
static var window_on := OS.get_environment("W146D_OLD") != "1"
var drawn := 0                                 ## doors in the drawn part (tests)
var drawn_idx := PackedInt32Array()            ## their indices in `doors` (tests: the headless renderer keeps no instance data)
var _alpha := {}                               ## door id -> glow alpha (refresh)
var _at := Vector2(1.0e9, 1.0e9)


static func quad_mesh() -> ArrayMesh:
	var b := MB.new()
	var w := 1.2
	var h := 3.2
	b.quad(Vector3(-w, 0.0, 0.04), Vector3(w, 0.0, 0.04), Vector3(w, h, 0.04), Vector3(-w, h, 0.04), Vector3.BACK, Color.WHITE, Vector2.ZERO, Vector2.ZERO,
			PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	var pw := 1.5
	var pd := 2.2
	b.quad(Vector3(-pw, 0.06, 0.0), Vector3(pw, 0.06, 0.0), Vector3(pw, 0.06, pd), Vector3(-pw, 0.06, pd), Vector3.UP, Color.WHITE, Vector2.ZERO, Vector2.ZERO,
			PackedVector2Array([Vector2(2, 0), Vector2(3, 0), Vector2(3, 1), Vector2(2, 1)]))
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 10
	return b.build(m, false, true)


func build(list: Array[Dictionary]) -> void:
	doors = list
	count = list.size()
	if mmi != null:
		mmi.queue_free()
		mmi = null
	if count == 0:
		return
	var mm := MB.new_multimesh(quad_mesh(), count, true, true)
	var buf := MB.new_buffer(count, true, true)
	for i in count:
		var d: Dictionary = list[i]
		var xf := Transform3D(Basis(Vector3.UP, float(d["yaw"])), d["wall"] as Vector3)
		var c := InteriorData.color(d["type"])
		MB.write_instance(buf, i, xf, true, Color(c.r, c.g, c.b, 0.0), true, Color(fposmod(float(int(d["id"])) * 0.61803, 1.0), 0.0, 0.0, 0.0))
	mm.buffer = buf
	drawn = count
	drawn_idx.resize(count)
	for i in count:
		drawn_idx[i] = i
	_at = Vector2(1.0e9, 1.0e9)
	mmi = MultiMeshInstance3D.new()
	mmi.name = "DoorGlow"
	mmi.multimesh = mm
	if window_on:
		(mm.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"far_fade", FADE_END)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-1300, -2, -1300), Vector3(2600, 12, 2600))
	add_child(mmi)


## Brighter glow for doors whose mission is open (`open`: door id -> true) and rumour-hinted doors (`hinted`).
func refresh(open: Dictionary, hinted: Dictionary) -> void:
	if mmi == null:
		return
	for i in count:
		var d: Dictionary = doors[i]
		var id := int(d["id"])
		var c := InteriorData.color(d["type"])
		var a := 0.0
		if hinted.has(id):
			a = 1.0
		elif open.has(id):
			a = 0.4
		_alpha[id] = a
		if not window_on:
			mmi.multimesh.set_instance_color(i, Color(c.r, c.g, c.b, a))
	if window_on:
		_at = Vector2(1.0e9, 1.0e9)
		window(_cam_xz(), true)


func _cam_xz() -> Vector2:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return Vector2(Game.SPAWN.x, Game.SPAWN.z)
	return Vector2(cam.global_position.x, cam.global_position.z)


func _process(_delta: float) -> void:
	if window_on and mmi != null and mmi.visible:
		window(_cam_xz())


## w146: fills the drawn part of the MultiMesh with the doors within WINDOW_R of `cam` (nearest first is not needed: all of them are drawn).
func window(cam: Vector2, force := false) -> void:
	if mmi == null or count == 0:
		return
	if not force and cam.distance_to(_at) < STEP:
		return
	_at = cam
	var mm := mmi.multimesh
	var buf := MB.new_buffer(count, true, true)
	var n := 0
	var r2 := WINDOW_R * WINDOW_R
	drawn_idx.clear()
	for i in count:
		var d: Dictionary = doors[i]
		var w: Vector3 = d["wall"]
		var al := float(_alpha.get(int(d["id"]), 0.0))
		if al < 0.9 and (w.x - cam.x) * (w.x - cam.x) + (w.z - cam.y) * (w.z - cam.y) > r2:
			continue
		var c := InteriorData.color(d["type"])
		var xf := Transform3D(Basis(Vector3.UP, float(d["yaw"])), w)
		MB.write_instance(buf, n, xf, true, Color(c.r, c.g, c.b, al), true, Color(fposmod(float(int(d["id"])) * 0.61803, 1.0), 0.0, 0.0, 0.0))
		n += 1
		drawn_idx.append(i)
	mm.buffer = buf
	mm.visible_instance_count = n
	drawn = n
