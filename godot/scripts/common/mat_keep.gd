class_name MatKeep
extends RefCounted
## w145 (score_w144 Stability: "the builder reports 4 material errors when em:hound is freed"; score_w143: 44 "Parameter material is null" per probe run).
## What the error is: a GeometryInstance3D that holds the ONLY reference to its override material is deleted before the renderer has looked at it once since that material was
## set (a node made and freed inside one rendered frame: 8 physics ticks at 7 fps; or re-dressed in the frame it is freed). The node's destructor lets go of the material
## first, the material is freed, and only then is the render instance freed. Freeing an instance makes the renderer update every dirty instance, this one included, with the
## material that is already gone: material_casts_shadows / material_is_animated / material_get_instance_shader_parameters / material_update_dependency, "Parameter material is
## null", four lines per instance (one line under the headless Dummy renderer). Nothing is drawn wrong; the log fills up and hides real errors.
## The cure: every geometry node that leaves the tree hands its own override materials to this keeper for HOLD_FRAMES frames, so the material outlives the render instance.
## One callback per removed node (a class test for anything that is not geometry). MatKeep.enabled = false: the old behaviour (tests/test_w145_matnull.gd fails on it).

const HOLD_FRAMES := 3
static var enabled := true
static var kept := 0                         ## materials taken in so far (tests)
static var _held: Array = []                 ## [frame, Material]
static var _tree: SceneTree


static func install(tree: SceneTree) -> void:
	if tree == null or _tree == tree:
		return
	_tree = tree
	tree.node_removed.connect(_on_removed)
	tree.process_frame.connect(_sweep)


static func _on_removed(n: Node) -> void:
	if not enabled or not (n is GeometryInstance3D):
		return
	var g := n as GeometryInstance3D
	var frame := Engine.get_process_frames()
	if g.material_override != null:
		_held.append([frame, g.material_override])
		kept += 1
	if g.material_overlay != null:
		_held.append([frame, g.material_overlay])
		kept += 1
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i)
			if m != null:
				_held.append([frame, m])
				kept += 1


static func _sweep() -> void:
	if _held.is_empty():
		return
	var frame := Engine.get_process_frames()
	var k := 0
	while k < _held.size() and frame - int(_held[k][0]) >= HOLD_FRAMES:
		k += 1
	if k > 0:
		_held = _held.slice(k)


## Lets go of everything (the game is closing).
static func clear() -> void:
	_held.clear()
