extends RefCounted
## w133-popin: a pop detector for the roaming probe (tests/dev_w133_popin.gd) and the permanent check (tests/test_popin_w133.gd).
## Every `scan` walks every GeometryInstance3D of the scene and works out whether the renderer draws it NOW, independent of where the camera looks:
## visible in the tree, inside its own visibility range (the Mobile and Compatibility renderers have NO range fade: FADE_SELF / FADE_DEPENDENCIES act as
## FADE_DISABLED there, so a range edge is a hard cut on the phone), the same mesh. A change of that state (a node made, freed, shown, hidden, a range edge crossed,
## the mesh swapped) is a POP when it happens on screen: the centre inside the view, nearer than the camera's far plane, at least MIN_PX big on a 540 px tall
## screen and not behind something solid (one ray). Turning the view never makes a pop (the state does not depend on the view); a shader fade (the city's
## lod_range shrink) never makes one either (it is not a state change). MultiMesh windows are not counted per instance (their shaders shrink them).
## Each event: {t, kind (appear / vanish / swap), cat (the script family that owns it), path, d (m), r (m), px, range}.

const MIN_PX := 3.0
const NEAR_M := 4.0
const FADED := 0.8                  ## a node at least this transparent (PopFade.fade_in / fade_out_free) changes at most 20 % of its pixels' colour
const MIN_CLEAR := 0.12             ## a change behind more fog than this (88 % fog) is not seen
const SKIP_CLASSES: Array[StringName] = [&"GPUParticles3D", &"CPUParticles3D"]
## Scripts whose nodes are effects, the hero, weapons, HUD bits: never a world pop.
const SKIP_CATS: Array[String] = ["player", "camera_rig", "fx", "combat", "weapon", "hud", "touch", "quantum", "snake", "blast", "damage", "projectile", "muzzle", "tracer",
	"impact", "explosion", "crater", "debris", "hit_", "shell", "grenade", "rocket", "bullet", "spark", "decal", "marker", "beam", "ring", "pickup", "mission", "beacon", "waypoint", "_marks", "contract"]

var cam: Camera3D
var root: Node
var state := {}                    ## instance id -> [visible, mesh id, centre, radius, cat, path]
var events: Array[Dictionary] = []
var all_changes := 0               ## state changes anywhere (on or off screen)
var scans := 0
var fade_works := false            ## true only under Forward+ (range fades really fade there)
var space: PhysicsDirectSpaceState3D
var _cat_cache := {}


func _init(scene_root: Node) -> void:
	root = scene_root
	fade_works = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile")) == "forward_plus"


static func _cat_of_script(n: Node) -> String:
	var s := n.get_script() as Script
	if s == null:
		return ""
	return s.resource_path.get_file().get_basename()


## The owning family of a node: the file name of the nearest ancestor's script.
func cat_of(n: Node) -> String:
	var p: Node = n
	var hops := 0
	while p != null and hops < 14:
		var id := p.get_instance_id()
		if _cat_cache.has(id):
			return _cat_cache[id]
		var c := _cat_of_script(p)
		if c != "" and c != "main":
			_cat_cache[n.get_instance_id()] = c
			return c
		p = p.get_parent()
		hops += 1
	return "?"


static func skipped_cat(c: String) -> bool:
	for k in SKIP_CATS:
		if c.contains(k):
			return true
	return false


func _drawn(g: GeometryInstance3D, d: float) -> bool:
	if not g.is_visible_in_tree():
		return false
	if g is MeshInstance3D and (g as MeshInstance3D).mesh == null:
		return false
	if g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm == null or mm.instance_count == 0 or mm.visible_instance_count == 0:
			return false
	var b := g.visibility_range_begin
	var e := g.visibility_range_end
	if b > 0.0 and d < b:
		return false
	if e > 0.0 and d >= e:
		return false
	return true


func _mesh_id(g: GeometryInstance3D) -> int:
	if g is MeshInstance3D:
		var m := (g as MeshInstance3D).mesh
		return m.get_instance_id() if m != null else 0
	if g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		return mm.get_instance_id() if mm != null else 0
	return 1


## Pixel size of a sphere of radius r at distance d on a 540 px tall screen.
func px_of(r: float, d: float) -> float:
	var f := 270.0 / tan(deg_to_rad(cam.fov) * 0.5)
	return r / maxf(d, 0.1) * f


func on_screen(c: Vector3, r: float) -> bool:
	if cam.is_position_behind(c):
		return false
	var d := cam.global_position.distance_to(c)
	if d > cam.far or d < NEAR_M:
		return false
	for pl: Plane in cam.get_frustum():
		if pl.distance_to(c) > 0.0:
			return false
	return px_of(r, d) >= MIN_PX


func occluded(c: Vector3, r: float, self_node: Node) -> bool:
	if space == null:
		return false
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, c)
	q.collide_with_areas = false
	var ex: Array[RID] = []
	if is_instance_valid(Game.player):
		ex.append((Game.player as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	var hd := from.distance_to(hit["position"])
	if self_node != null and hit.get("collider") != null and (hit["collider"] as Node) != null:
		var col := hit["collider"] as Node
		if col == self_node or self_node.is_ancestor_of(col) or col.is_ancestor_of(self_node):
			return false
	return hd < from.distance_to(c) - r - 1.0


func scan(t: float) -> void:
	cam = root.get_viewport().get_camera_3d()
	if cam == null:
		return
	if space == null and cam.get_world_3d() != null:
		space = cam.get_world_3d().direct_space_state
	var cp := cam.global_position
	var seen := {}
	var list := root.find_children("*", "GeometryInstance3D", true, false)
	var hero: Node = Game.player if is_instance_valid(Game.player) else null
	for node in list:
		var g := node as GeometryInstance3D
		if SKIP_CLASSES.has(g.get_class()) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or (g.layers & cam.cull_mask) == 0:
			continue
		if hero != null and hero.is_ancestor_of(g):
			continue
		var id := g.get_instance_id()
		var ab := g.get_aabb()
		var gx := g.global_transform
		var c := gx * ab.get_center()
		var sc := gx.basis.get_scale()
		var r := ab.size.length() * 0.5 * maxf(sc.x, maxf(sc.y, sc.z)) if ab.size != Vector3.ZERO else 0.5
		var d := cp.distance_to(c)
		var vis := _drawn(g, d)
		var mid := _mesh_id(g) if vis else 0
		seen[id] = true
		var old: Array = state.get(id, [])
		if old.is_empty():
			var cat := cat_of(g)
			state[id] = [vis, mid, c, r, cat, g.get_instance_shader_parameter(&"pop_range"), _flags(g), g.transparency]
			if vis and scans > 0:
				_event(t, "appear", g, cat, c, r, d)
			continue
		var was: bool = old[0]
		if vis != was or (vis and was and mid != int(old[1])):
			all_changes += 1
			var kind := "swap" if vis == was else ("appear" if vis else "vanish")
			_event(t, kind, g, old[4], c, r, d)
		old[0] = vis
		old[1] = mid
		old[2] = c
		old[3] = r
		if old[6] != 0:
			old[6] = _flags(g)
		old[7] = g.transparency
	for id in state.keys():
		if not seen.has(id):
			var o: Array = state[id]
			if o[0]:
				all_changes += 1
				var c: Vector3 = o[2]
				if float(o[7]) < FADED:                      # a node that had dissolved (transparency 1, tests: PopFade.fade_out_free) goes unseen
					_event(t, "vanish", null, o[4], c, o[3], cp.distance_to(c), o[5], o[6])
			state.erase(id)
	_resolve_dither()
	scans += 1


## Fog left between the camera and a point d m away (Godot's exponential fog: 1 - exp(-density * d) of the colour is fog).
func clear_of_fog(d: float) -> float:
	var env: Environment = cam.environment
	if env == null and cam.get_world_3d() != null:
		env = cam.get_world_3d().environment
	if env == null or not env.fog_enabled:
		return 1.0
	return exp(-env.fog_density * d)


## True when a w133 pop_fade piece has no pixel left to show at this distance (it has dissolved before the CPU range cut it).
static func dissolved(v: Variant, d: float, r: float) -> bool:
	if not (v is Vector4):
		return false
	var pr: Vector4 = v
	if pr.z > 0.0 and d - r >= pr.z - 3.0:
		return true
	if pr.x > 0.0 and d + r <= pr.x + 3.0:
		return true
	return false


## Flags of a node that dissolves by a distance dither (meta pop_dither): 1 dithered, 2 dissolving in over time (pop_fade_in), 4 dissolved out before it went (pop_faded).
static func _flags(g: GeometryInstance3D) -> int:
	if g.has_meta(&"pop_morph"):
		return 8
	if not g.has_meta(&"pop_dither") and not g.has_meta(&"pop_same"):
		return 0
	return 1 | (2 if g.has_meta(&"pop_fade_in") else 0) | (4 if g.has_meta(&"pop_faded") else 0)


var _pending: Array[Dictionary] = []


## A dithered node replaced by a new one in the same scan (a rebuild) changes nothing on screen inside its dither distance: the pair is dropped. A lone appear counts unless it
## dissolves in; a lone vanish counts unless it had dissolved out.
func _resolve_dither() -> void:
	var kinds := {}
	for e in _pending:
		kinds["%s:%s" % [e["cat"], e["kind"]]] = true
	for e in _pending:
		var other := "%s:%s" % [e["cat"], "vanish" if e["kind"] == "appear" else "appear"]
		if kinds.has(other):
			continue
		var fl: int = e["flags"]
		if e["kind"] == "appear" and fl & 2:
			continue
		if e["kind"] == "vanish" and fl & 4:
			continue
		if e["seen"]:
			events.append(e)
	_pending.clear()


func _event(t: float, kind: String, g: GeometryInstance3D, cat: String, c: Vector3, r: float, d: float, pr: Variant = null, flags := -1) -> void:
	if skipped_cat(cat):
		return
	if g != null:
		flags = _flags(g)
		if g.has_meta(&"pop_morph"):
			return                                      # geomorphed terrain: swapped meshes have the same shape on screen (test_popin_w133 checks the morph itself)
	elif flags == 8:
		return
	if flags > 0 and kind == "swap":
		return                                          # a dithered / same-outside node rebuilt in place
	var seen := true
	if not on_screen(c, r) or clear_of_fog(maxf(d - r * 0.5, 0.0)) < MIN_CLEAR:
		seen = false
	if seen and g != null:
		pr = g.get_instance_shader_parameter(&"pop_range")
		if g.transparency >= FADED:
			seen = false
	if seen and kind != "swap" and dissolved(pr, d, r):
		seen = false
	if seen and occluded(c, r, g):
		seen = false
	if not seen and flags <= 0:
		return
	var e := {"t": t, "kind": kind, "cat": cat, "path": (str(g.get_path()).right(70) if g != null else "(freed)"), "d": d, "r": r, "px": px_of(r, d),
		"range": (Vector2(g.visibility_range_begin, g.visibility_range_end) if g != null else Vector2.ZERO), "pos": c, "seen": seen}
	if g != null and g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		e["mesh"] = (g as MeshInstance3D).mesh.resource_name
	if flags > 0:
		e["flags"] = flags
		_pending.append(e)                              # a rebuild pair is matched even when the old one's centre was off screen
		return
	events.append(e)


## Events grouped by family: {cat: count}.
func by_cat(from_t := -1.0e9) -> Dictionary:
	var out := {}
	for e in events:
		if float(e["t"]) >= from_t:
			out[e["cat"]] = int(out.get(e["cat"], 0)) + 1
	return out


static func fmt(e: Dictionary) -> String:
	return "%6.1fs %-6s %-18s d=%5.0f r=%4.1f px=%5.1f range=%s %s %s" % [e["t"], e["kind"], e["cat"], e["d"], e["r"], e["px"], e["range"], e.get("mesh", ""), e["path"]]
