extends RefCounted
## w133-popin: the CPU half of assets/shaders/pop_fade.gdshaderinc (a dithered distance cross-fade that also works on the phone's Mobile renderer, which has no
## visibility-range fade). `near_far` gives a near piece and its far stand-in complementary dissolves over the same band; `fade_out` lets one piece dissolve over
## the last metres of its range. The CPU visibility range is widened by the piece's radius so the engine never culls a piece while some of its pixels are still due.
## W133P_OLD=1: the old hard cuts (the checks compare against it).

static var on := OS.get_environment("W133P_OLD") != "1"


static func radius_of(g: GeometryInstance3D) -> float:
	var ab := g.get_aabb()
	var s := g.global_transform.basis.get_scale() if g.is_inside_tree() else Vector3.ONE
	return ab.size.length() * 0.5 * maxf(s.x, maxf(s.y, s.z))


## A piece drawn up to `end` m that dissolves over the last `width` m (per pixel, by its distance from the camera).
static func fade_out(g: GeometryInstance3D, end: float, width: float, radius := -1.0) -> void:
	if g == null:
		return
	if not on:
		return
	var r := radius_of(g) if radius < 0.0 else radius
	g.set_instance_shader_parameter(&"pop_range", Vector4(0.0, 0.0, end, width))
	g.visibility_range_end = end + r
	g.visibility_range_end_margin = 0.0
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


## The near piece of a hand-over at `at` m over `width` m (it is gone beyond `at`).
static func near_piece(g: GeometryInstance3D, at: float, width: float, radius := -1.0) -> void:
	fade_out(g, at, width, radius)


## The far piece of the same hand-over (it starts at `at - width` and is whole beyond `at`), ending at `end` (0 = never) with an `end_width` m dissolve.
static func far_piece(g: GeometryInstance3D, at: float, width: float, end := 0.0, end_width := 0.0, radius := -1.0) -> void:
	if g == null or not on:
		return
	var r := radius_of(g) if radius < 0.0 else radius
	g.set_instance_shader_parameter(&"pop_range", Vector4(at - width, width, end, end_width))
	g.visibility_range_begin = maxf(0.0, at - width - r)
	g.visibility_range_begin_margin = 0.0
	if end > 0.0:
		g.visibility_range_end = end + r
		g.visibility_range_end_margin = 0.0
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


## Every GeometryInstance3D under `n` (and `n` itself).
static func _geoms(n: Node, out: Array[GeometryInstance3D]) -> void:
	if n is GeometryInstance3D:
		out.append(n as GeometryInstance3D)
	for c in n.get_children():
		_geoms(c, out)


## A thing that must come into being in view (a building's inside, a lift on a facade) dissolves in over `secs` instead of appearing in one frame
## (GeometryInstance3D.transparency 1 -> 0; only while it fades is it drawn in the transparent pass).
static func fade_in(n: Node, secs := 0.5) -> void:
	if n == null or not on or not n.is_inside_tree():
		return
	var list: Array[GeometryInstance3D] = []
	_geoms(n, list)
	if list.is_empty():
		return
	for g in list:
		g.transparency = 1.0
	var tw := n.create_tween()
	tw.tween_method(func(k: float) -> void:
		for g in list:
			if is_instance_valid(g):
				g.transparency = k, 1.0, 0.0, secs)


## The same thing going: its colliders stop at once, it dissolves out over `secs`, then it is freed. Without the fade (W133P_OLD=1 or out of the tree) it is freed now.
static func fade_out_free(n: Node, secs := 0.5) -> void:
	if n == null or not is_instance_valid(n):
		return
	if not on or not n.is_inside_tree() or _out_of_sight(n):
		n.queue_free()
		return
	var list: Array[GeometryInstance3D] = []
	_geoms(n, list)
	_no_collide(n)
	n.name = String(n.name) + "_fading"
	var tw := n.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)            # it goes even under a pause or a disabled parent: never a node left behind
	tw.tween_method(func(k: float) -> void:
		for g in list:
			if is_instance_valid(g):
				g.transparency = maxf(g.transparency, k), 0.0, 1.0, secs)
	tw.tween_callback(n.queue_free)


## w136-ci: the camera is far from the piece (the hero was taken into an interior room 1 km away, or teleported): nobody sees a dissolve there, so it goes
## at once. A fading copy left behind each jump is what test_interior_gameplay counted (+3 LiftShaft_fading, +13 LiftCabin_fading on CI 46923903386).
const UNSEEN_M := 250.0

static func _out_of_sight(n: Node) -> bool:
	if not (n is Node3D):
		return false
	var cam := n.get_viewport().get_camera_3d() if n.get_viewport() != null else null
	if cam == null:
		return true
	return cam.global_position.distance_to((n as Node3D).global_position) > UNSEEN_M


static func _no_collide(n: Node) -> void:
	if n is CollisionObject3D:
		(n as CollisionObject3D).collision_layer = 0
		(n as CollisionObject3D).collision_mask = 0
	for c in n.get_children():
		_no_collide(c)


# --- distance fades for any material ----------------------------------------------------------------------------------------------------------------
## A static piece that ends at a visibility range (a rail chunk, a site, a bridge, a sign) is registered here with its end distance: one Fader node raises its
## GeometryInstance3D.transparency from 0 to 1 over the last `width` m before the end (by the distance of its box centre from the camera, as the engine's range
## does), so the engine's cut at the end only takes away something already invisible. A piece is drawn in the transparent pass only while it is in its fade band.

class Fader extends Node:
	var items: Array = []                ## [GeometryInstance3D, centre, end, width]
	var _i := 0

	func _process(_delta: float) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null:                                  # w133-ci-apk: no camera (the game was freed): only drop the pieces that are gone
			for k in range(items.size() - 1, -1, -1):
				if not is_instance_valid(items[k][0]):
					items.remove_at(k)
			_i = 0
		if items.is_empty():
			queue_free()                                 # w133-ci-apk: it lives as long as something it fades: freeing the game freed every piece and must leave no node
			return                                       # behind under the root (test_integration counted this one, 242 -> 245 nodes; a later distance_fade makes a new one)
		if cam == null:
			return
		var cp := cam.global_position
		var n := items.size()
		var budget := mini(n, 400)                       # at most 400 a frame (round robin): a few hundred pieces in all
		for k in budget:
			_i = (_i + 1) % n
			var it: Array = items[_i]
			var g = it[0]
			if not is_instance_valid(g):
				items.remove_at(_i)
				n -= 1
				if n == 0:
					return
				_i = _i % n
				continue
			var d := cp.distance_to(it[1])
			var e: float = it[2]
			var w: float = it[3]
			var t := clampf((d - (e - w)) / w, 0.0, 1.0)
			if (g as GeometryInstance3D).transparency != t:
				(g as GeometryInstance3D).transparency = t


static var _fader: Fader = null


## Fade `g` (static, in the tree) out over the last `width` m before `end` (its visibility_range_end is set to `end`, no engine margin).
static func distance_fade(g: GeometryInstance3D, end: float, width: float) -> void:
	if g == null or not on or not g.is_inside_tree():
		return
	g.visibility_range_end = end
	g.visibility_range_end_margin = 0.0
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if _fader == null or not is_instance_valid(_fader) or _fader.is_queued_for_deletion():
		_fader = Fader.new()
		_fader.name = "PopFader"
		g.get_tree().root.add_child.call_deferred(_fader)
	var c := g.global_transform * g.get_aabb().get_center()
	_fader.items.append([g, c, end - 1.0, maxf(width, 1.0)])
	var cam := g.get_viewport().get_camera_3d()
	if cam != null:
		g.transparency = clampf((cam.global_position.distance_to(c) - (end - 1.0 - width)) / maxf(width, 1.0), 0.0, 1.0)
