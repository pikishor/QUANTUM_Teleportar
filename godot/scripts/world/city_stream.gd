extends RefCounted
## Camera-centred instance windows for the static MultiMesh families of the city.
##
## A MultiMesh of the whole city has one bounding box that always contains the camera, so the engine can never cull any of its instances:
## all 6800 props and 900 skyline towers would be submitted every frame, wherever the camera looks. Instead every family keeps its
## instances bucketed in square cells, and the MultiMesh only draws the cells that lie within the family's radius of the camera
## (`visible_instance_count` over a re-filled buffer). The shaders shrink an instance to nothing between 75 % and 100 % of the radius
## (see `lod_range` in prop_core.gdshaderinc and building_core.gdshaderinc), so instances never pop.
##
## The window is rebuilt only when the camera has moved `step` metres (and only when the set of cells really changes), at most
## MAX_PER_FRAME families per frame; a jump (teleport, respawn, camera cut) rebuilds everything at once so no frame shows a hole.
## Without a camera (headless tests) the families keep all their instances.

const MAX_PER_FRAME := 2
const FADE_START := 0.75           ## fraction of the radius where instances start to shrink
## The default cell grid of the playable city: 40 m cells from -(HALF + 40) over (2 * HALF + 80) / 40 cells per side.
const CITY_ORIGIN := -CityLayout.HALF - 40.0
const CITY_CELL := 40.0
const CITY_CELLS := int((2.0 * CityLayout.HALF + 80.0) / 40.0)


class Family extends RefCounted:
	var name := ""
	var mm: MultiMesh
	var stride := 0
	var total := 0
	var tris := 0                  ## triangles of one instance
	var radius := 150.0            ## metres from the camera where the family has faded out completely (before the quality scale)
	var scale := 1.0               ## quality scale of the radius
	var origin := CITY_ORIGIN      ## the cell grid: lower-left corner, cell size and cells per side
	var cell := 40.0
	var n := CITY_CELLS
	var cells: Array = []          ## n * n entries; each a PackedFloat32Array with `stride` floats per instance (empty cells stay empty)
	var counts := PackedInt32Array()
	var materials: Array[ShaderMaterial] = []
	var built_at := Vector2(1.0e9, 1.0e9)
	var step := 12.0
	var shown := -1                ## instances currently drawn (-1: not windowed yet, all of them)
	var sig := -1
	var rank_off := -1             ## >= 0: float offset (in a record) of a 0..1 rank; only records with rank < keep are drawn (steam: puffs per vent by tier)
	var keep := 1.0
	var height_fade := false       ## w1242-fps: the shader fades by the camera's height over the instance too (prop_core): the window shrinks with it
	var top_y := 0.0               ## highest instance base of the family
	var cell_top := PackedFloat32Array()   ## highest instance base per cell (the camera's height is counted above the cell's own top: a roof vent on a low roof goes before one on a tower)
	var built_h := 0.0             ## the camera height the window was built for
	var air := false               ## w134-world: the window reaches farther the higher the camera (buildings, skyline towers: a city seen from the air is not cut off)
	var air_add := 0.0             ## metres added to the radius for the camera's height now
	var wedge := true              ## w149-speed: the window may leave out the cells outside the camera's view (not the buildings, the far towers and the lamps)
	var built_dir := Vector2.ZERO  ## the view direction the window was built for
	var built_half := -1.0         ## half angle (rad) of the window's wedge; < 0: the whole disc
	var reach := 16.0              ## metres an instance reaches from its origin, flat (the mesh's box times the largest instance scale)
	var drawn := true              ## w150: false = its node is hidden on this tier (RoofCrowns below HIGH, FacadeKit where the modelled facades are): no window is made for it
	var turn_step := 0.2           ## the camera has turned this far (rad): the window is built again when there is time, long before it has to be

	var roof_cy := 1.0e9           ## w149-look: the camera height the roof test of this window is good for
	var roof_out := 0
	var roof: Array = []           ## w149-look: per cell ROOF_N floats per instance (roof_info); empty = the family does not stand on roofs

	func fade_end() -> float:
		return radius * scale + air_add

	func apply_lod() -> void:
		var e := fade_end()
		for m in materials:
			m.set_shader_parameter(&"lod_range", Vector2(e * FADE_START, e))


var families: Array[Family] = []
## w134-world (owner round 9: "from above it looks very hazy not clear"): with the haze thinned for a high camera (Weather.air_cap) the buildings' window grows by AIR_GROW m per m
## of camera height over AIR_FROM (in AIR_STEP steps): the city is whole from the air. A building is 10 - 42 triangles, so even all 2,130 of them stay cheap; the draw calls do not change.
static var AIR_OLD := OS.get_environment("W134H_OLD") == "1"
const AIR_FROM := 30.0
const AIR_GROW := 3.2
const AIR_STEP := 12.0
const AIR_MAX := 2400.0


static func air_add_for(cam_height: float) -> float:
	return minf(floorf(maxf(cam_height - AIR_FROM, 0.0) * AIR_GROW / AIR_STEP) * AIR_STEP, AIR_MAX)
var eye_known := false             ## w149: `cam_y` is the height of the camera that looks now (city.gd, every frame); the roof test needs it
var cam_y := 0.0                   ## camera height (m) of the next `update` (city.gd sets it); only families with `height_fade` use it
## w149-speed (the budget: LOW total draws and MED triangles were spent to the last per cent). A family's window was the whole disc around the camera, so two of every
## three props the frame submitted stood beside or behind the lens (one MultiMesh, one bounding box: the engine cannot cull them). The window now also leaves out the
## cells outside the camera's horizontal view: the wedge of the four corner rays of the lens (city.gd `view_of`), VIEW_MARGIN wider on each side, and VIEW_PAD plus the
## cell and the camera's travel around it. The window is built again as the camera turns (`turn_step`, a few families a frame) and AT ONCE, in the same frame and
## before it is drawn (city.gd on RenderingServer.frame_pre_draw), when the view would leave the wedge: no frame can show a hole, however fast the turn or the cut.
## Only the frame-by-frame path of the game's own camera uses it (`use_view`); `City.update_streaming` (tests, cut cameras) still gives the whole disc.
## W149V_OLD=1: the whole disc always (the old code).
static var view_on := OS.get_environment("W149V_OLD") != "1"
const VIEW_MARGIN := 0.49          ## rad (28 degrees) beside the lens on each side
const VIEW_PAD := 16.0             ## metres a glow sprite or a steam puff may reach from its origin; a mesh family's own reach is measured (Family.reach)
const VIEW_SOFT_PER_FRAME := 4
var view_dir := Vector2.ZERO       ## horizontal view direction of the camera (unit), set by city.gd
var view_half := -1.0              ## half angle (rad) of the lens's horizontal wedge; < 0: no wedge (looking down, an orthogonal camera)
var view_rebuilds := 0             ## windows built again for a turn (tests)
static var height_on := OS.get_environment("W124_OLD") != "1"     ## W124_OLD=1: the windows ignore the camera height (the old code)
var _sel := PackedInt32Array()


## w149-look: roof clutter behind its own parapet. From the street a tank or an air unit in the middle of a high roof is hidden by the building it stands on, and still all of them went to the
## GPU (about 27,000 triangles in the MED frame). `roof_info` gives every instance its height over the roof and its distance to the four roof edges; `rebuild` leaves out the ones whose line of
## sight passes under the edge for EVERY camera position the window is good for (ROOF_MOVE metres sideways, ROOF_RISE up). Nothing that can be seen goes: the test shoots rays. W149R_OLD=1: off.
const ROOF_N := 5
const ROOF_MOVE := 14.0            ## (their windows are rebuilt after ROOF_STEP metres, at the latest after ROOF_MOVE - 1)
const ROOF_STEP := 7.0
const ROOF_RISE := 9.0
const ROOF_TOP := 70.0             ## a camera higher than this looks down on most roofs: everything is drawn
static var roof_on := OS.get_environment("W149R_OLD") != "1"


## True when the instance at (x, z) on a roof at height `h` can not be seen from any camera within `mv` metres of `cam` below height `cy`. `i` = its ROOF_N floats at `k`: height over the roof,
## then the distance from its near side to the edges at +x, -x, +z, -z.
static func roof_blind(x: float, z: float, h: float, i: PackedFloat32Array, k: int, cam: Vector2, cy: float, mv: float) -> bool:
	if cy >= h - 0.5:
		return false
	var s := 1.0e6
	if cam.x + mv > x + i[k + 1]:
		s = minf(s, i[k + 1])
	if cam.x - mv < x - i[k + 2]:
		s = minf(s, i[k + 2])
	if cam.y + mv > z + i[k + 3]:
		s = minf(s, i[k + 3])
	if cam.y - mv < z - i[k + 4]:
		s = minf(s, i[k + 4])
	if s <= 0.0:
		return false
	var t := i[k]
	return t * (Vector2(x, z).distance_to(cam) + mv) < s * (h + t - cy)


## Hand a family the roofs its instances stand on. `edges` (x, z) -> [x0, x1, z0, z1] of the roof plate, [] = unknown (never hidden). `top` / `reach`: the mesh's height and horizontal radius.
func roof_info(f: Family, edges: Callable, top: float, reach: float) -> void:
	f.roof.resize(f.cells.size())
	if roof_on:
		f.step = ROOF_STEP + 0.5 * float(families.size() % 7)
	for c in f.cells.size():
		var arr: PackedFloat32Array = f.cells[c]
		var out := PackedFloat32Array()
		for o in range(0, arr.size(), f.stride):
			var x := arr[o + 3]
			var z := arr[o + 11]
			var r := reach * maxf(Vector3(arr[o], arr[o + 4], arr[o + 8]).length(), Vector3(arr[o + 2], arr[o + 6], arr[o + 10]).length())
			var e: Array = edges.call(x, z)
			out.append(maxf(top * absf(arr[o + 5]), 0.05))
			if e.is_empty():
				out.append_array([-1.0, -1.0, -1.0, -1.0])
			else:
				out.append_array([float(e[1]) - x - r, x - float(e[0]) - r, float(e[3]) - z - r, z - float(e[2]) - r])
		f.roof[c] = out


## Register a family whose MultiMesh already holds its full buffer (instance-major, `stride` floats per instance, origin in floats 3 and 11).
func add(name: String, mm: MultiMesh, radius: float, tris: int, materials: Array[ShaderMaterial], grid_origin := CITY_ORIGIN, cell := CITY_CELL, cells_per_side := CITY_CELLS) -> Family:
	var f := Family.new()
	f.name = name
	f.mm = mm
	f.stride = 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	f.total = mm.instance_count
	f.tris = tris
	f.radius = radius
	f.origin = grid_origin
	f.cell = cell
	f.n = cells_per_side
	f.materials = materials
	f.step = 10.0 + 0.9 * float(families.size() % 7)           # staggered, so the families do not all rebuild in the same frame
	f.turn_step = 0.14 + 0.035 * float(families.size() % 8)    # 8 to 22 degrees of turn, staggered the same way
	f.wedge = name != "Lamps" and not name.begins_with("Buildings_") and not name.begins_with("Skyline_")
	f.cells.resize(cells_per_side * cells_per_side)
	f.counts.resize(cells_per_side * cells_per_side)
	f.cell_top.resize(cells_per_side * cells_per_side)
	f.cell_top.fill(-1.0e9)
	for c in f.cells.size():
		f.cells[c] = PackedFloat32Array()
	var buf := mm.buffer
	var s := f.stride
	var l0 := 0.0                                              # the longest flat length of each local axis over the instances
	var l1 := 0.0
	var l2 := 0.0
	for i in f.total:
		var o := i * s
		l0 = maxf(l0, buf[o] * buf[o] + buf[o + 8] * buf[o + 8])
		l1 = maxf(l1, buf[o + 1] * buf[o + 1] + buf[o + 9] * buf[o + 9])
		l2 = maxf(l2, buf[o + 2] * buf[o + 2] + buf[o + 10] * buf[o + 10])
		var c := _cell_of(f, buf[o + 3], buf[o + 11])
		var arr: PackedFloat32Array = f.cells[c]
		arr.append_array(buf.slice(o, o + s))
		f.cells[c] = arr
		f.counts[c] += 1
		f.top_y = maxf(f.top_y, buf[o + 7])
		f.cell_top[c] = maxf(f.cell_top[c], buf[o + 7])
	if mm.mesh != null and name != "Glow" and name != "Steam":
		# flat reach of an instance from its origin: the box's farthest extent along each local axis times that axis's longest flat length (an upper bound)
		var bb := mm.mesh.get_aabb()
		var ex := maxf(absf(bb.position.x), absf(bb.end.x))
		var ey := maxf(absf(bb.position.y), absf(bb.end.y))
		var ez := maxf(absf(bb.position.z), absf(bb.end.z))
		f.reach = clampf(ex * sqrt(l0) + ey * sqrt(l1) + ez * sqrt(l2) + 1.0, 3.0, 80.0)
	else:
		f.reach = VIEW_PAD
	f.apply_lod()
	families.append(f)
	return f


## Triangles of one instance of a mesh (all surfaces).
static func mesh_triangles(mesh: Mesh) -> int:
	var t := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.size() > 0:
			t += idx.size() / 3
		else:
			t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


static func _cell_of(f: Family, x: float, z: float) -> int:
	var cx := clampi(int(floor((x - f.origin) / f.cell)), 0, f.n - 1)
	var cz := clampi(int(floor((z - f.origin) / f.cell)), 0, f.n - 1)
	return cz * f.n + cx


## Move every family's window to the camera at `cam` (x, z). A family rebuilds when the camera has left its window's centre by
## `step` metres (a few per frame; a big jump rebuilds at once); `force` rebuilds all of them now.
func update(cam: Vector2, force := false, use_view := false) -> void:
	var rebuilt := 0
	var turned := 0
	var vw := _view_ok(use_view)
	var add := air_add_for(cam_y) if not AIR_OLD else 0.0
	for f in families:
		if not f.drawn:
			continue
		if f.air and f.air_add != add:
			f.air_add = add
			f.apply_lod()
			f.sig = -1
			rebuild(f, cam)
			rebuilt += 1
			continue
		var moved := cam.distance_to(f.built_at)
		if f.height_fade:
			moved = maxf(moved, absf(_up_cam() - f.built_h))
		var must := force or moved > _far(f)
		var soft := moved > f.step and rebuilt < MAX_PER_FRAME
		if not f.roof.is_empty():                              # w149-look: he climbs: the roofs open before he looks over an edge
			must = must or cam_y > f.roof_cy - 1.0 or (not eye_known and f.roof_out > 0)      # (asked for by position only: whole again, w149-speed V5)
			soft = soft or (cam_y > f.roof_cy - 5.0 and rebuilt < MAX_PER_FRAME)
		var turn := false
		if f.wedge:
			if not vw:
				must = must or f.built_half >= 0.0          # asked for by position only (tests, a cut camera): the whole disc again
			elif f.built_half < 0.0:
				turn = turned < VIEW_SOFT_PER_FRAME
			else:
				var dev := absf(view_dir.angle_to(f.built_dir))
				if dev + view_half > f.built_half - 0.02:
					must = true
				elif dev > f.turn_step:
					turn = turned < VIEW_SOFT_PER_FRAME
		if must or soft:
			rebuild(f, cam, vw)
			rebuilt += 1
		elif turn:
			rebuild(f, cam, vw)
			turned += 1
			view_rebuilds += 1


## The camera may not be farther than this (x, z) from the centre of a family's window: a family on roofs (w149-look) leaves out what its roofs hide, which
## holds only within ROOF_MOVE metres.
static func _far(f: Family) -> float:
	return f.step + 14.0 if f.roof.is_empty() else ROOF_MOVE - 1.0


func _view_ok(use_view: bool) -> bool:
	return use_view and view_on and view_half > 0.0 and view_half + VIEW_MARGIN < 2.9


## Just before the frame is drawn (the camera has its final place): a window whose wedge the view has left, or whose centre the camera has jumped away from (a
## teleport, a warp, a cut after the city's own update: the wedge has next to nothing behind it, so the new place could be bare for a frame), is built again now.
## Returns the windows built.
func late_view(cam: Vector2) -> int:
	var vw := _view_ok(true)
	var n := 0
	for f in families:
		if f.shown < 0 or not f.drawn:
			continue
		# a jump in the same frame also leaves what the roofs hid behind (a teleport up or far: w149-look's roof test is for one place and height)
		var stale := f.roof_out > 0 and (cam_y > f.roof_cy - 1.0 or cam.distance_to(f.built_at) > ROOF_MOVE - 1.0)
		var wedged := f.wedge and f.built_half >= 0.0
		if wedged and vw:
			stale = stale or absf(view_dir.angle_to(f.built_dir)) + view_half > f.built_half - 0.02 or cam.distance_to(f.built_at) > _far(f)
		if stale or (wedged and not vw):
			rebuild(f, cam, f.wedge and vw)
			n += 1
	view_rebuilds += n
	return n


func _up_cam() -> float:
	return cam_y if height_on else 0.0


## Re-centre one family's window on `cam`.
func rebuild(f: Family, cam: Vector2, view := false) -> void:
	f.built_at = cam
	var wedge := view and f.wedge
	var w_dir := view_dir
	var w_cos := 1.0
	var w_sin := 0.0
	var w_slop := 0.0
	if wedge:
		f.built_dir = view_dir
		f.built_half = view_half + VIEW_MARGIN
		w_cos = cos(f.built_half)
		w_sin = sin(f.built_half)
		w_slop = f.reach + f.step + 16.0                        # an instance's reach and the camera's travel before the next window
	else:
		f.built_half = -1.0
	# the window must cover everything within fade_end of the camera until the next rebuild: the camera may travel `step` (plus a few
	# frames of delay), and an included cell only needs to touch the disc
	var r := f.fade_end() + f.step + 16.0
	var e := f.fade_end()
	if f.height_fade:
		f.built_h = _up_cam()                            # the camera may sink by `step` before the next rebuild
	var c0x := maxi(0, int(floor((cam.x - r - f.origin) / f.cell)))
	var c1x := mini(f.n - 1, int(floor((cam.x + r - f.origin) / f.cell)))
	var c0z := maxi(0, int(floor((cam.y - r - f.origin) / f.cell)))
	var c1z := mini(f.n - 1, int(floor((cam.y + r - f.origin) / f.cell)))
	_sel.clear()
	var sig := 7
	for cz in range(c0z, c1z + 1):
		var z0 := f.origin + float(cz) * f.cell
		var dz := maxf(maxf(z0 - cam.y, cam.y - (z0 + f.cell)), 0.0)
		for cx in range(c0x, c1x + 1):
			var idx := cz * f.n + cx
			if f.counts[idx] == 0:
				continue
			var x0 := f.origin + float(cx) * f.cell
			var dx := maxf(maxf(x0 - cam.x, cam.x - (x0 + f.cell)), 0.0)
			if dx * dx + dz * dz > r * r:
				continue
			if wedge and dx * dx + dz * dz > w_slop * w_slop:
				# The cell is not beside the camera: is any of it within w_slop of the wedge? First its centre against the wedge's edge with the half diagonal
				# as slack (most cells are decided here), then its four corners (two convex shapes are nearest at a corner of one of them; the wedge's own
				# corner is the camera, tested above).
				var px := x0 + f.cell * 0.5 - cam.x
				var pz := z0 + f.cell * 0.5 - cam.y
				var u := px * w_dir.x + pz * w_dir.y
				var sd := absf(px * w_dir.y - pz * w_dir.x)
				var perp := sd * w_cos - u * w_sin
				var diag := f.cell * 0.7072
				if perp > w_slop + diag:
					continue
				if perp > w_slop - diag:
					var near_enough := false
					for q in 4:
						var qx := px + (f.cell * 0.5 if q & 1 else -f.cell * 0.5)
						var qz := pz + (f.cell * 0.5 if q & 2 else -f.cell * 0.5)
						var qu := qx * w_dir.x + qz * w_dir.y
						var qs := absf(qx * w_dir.y - qz * w_dir.x)
						var qp := qs * w_cos - qu * w_sin
						if qp <= w_slop if qu * w_cos + qs * w_sin >= 0.0 else qx * qx + qz * qz <= w_slop * w_slop:
							near_enough = true
							break
					if not near_enough:
						continue
			if f.height_fade and f.built_h > 0.0:
				# the shader has shrunk everything farther than fade_end in 3D (the camera's height over the instance counted): the cell's horizontal reach shrinks with its own top
				var h := maxf(f.built_h - f.cell_top[idx] - f.step, 0.0)
				if h >= e:
					continue
				var rc := sqrt(e * e - h * h) + f.step + 16.0
				if dx * dx + dz * dz > rc * rc:
					continue
			_sel.append(idx)
			sig = sig * 1000003 + idx
	var masks := {}                                          # w149: the cells of which some instances are behind their own roof edge: idx -> what is left
	if not f.roof.is_empty():
		f.roof_out = 0
		var test := roof_on and eye_known and cam_y < ROOF_TOP
		f.roof_cy = cam_y + ROOF_RISE + cam_y * 0.2 if test else 1.0e9
		if test:
			for idx in _sel:
				var cell: PackedFloat32Array = f.cells[idx]
				var info: PackedFloat32Array = f.roof[idx]
				var left := PackedFloat32Array()
				var out_n := 0
				var k := 0
				for o in range(0, cell.size(), f.stride):
					if roof_blind(cell[o + 3], cell[o + 11], cell[o + 7], info, k, cam, f.roof_cy, ROOF_MOVE):
						out_n += 1
						sig = sig * 1000003 + o + 1
					else:
						left.append_array(cell.slice(o, o + f.stride))
					k += ROOF_N
				if out_n > 0:
					masks[idx] = left
					f.roof_out += out_n
	if sig == f.sig and f.shown >= 0:
		return                                           # the same cells as before: nothing to upload
	f.sig = sig
	var out := PackedFloat32Array()
	var shown := 0
	for idx in _sel:
		if f.rank_off >= 0 and f.keep < 1.0:
			var cell: PackedFloat32Array = f.cells[idx]
			for o in range(0, cell.size(), f.stride):
				if cell[o + f.rank_off] < f.keep:
					out.append_array(cell.slice(o, o + f.stride))
					shown += 1
			continue
		if masks.has(idx):
			out.append_array(masks[idx])
			shown += (masks[idx] as PackedFloat32Array).size() / f.stride
			continue
		out.append_array(f.cells[idx])
		shown += f.counts[idx]
	out.resize(f.total * f.stride)                       # the tail is never drawn (visible_instance_count)
	f.mm.buffer = out
	f.mm.visible_instance_count = shown
	f.shown = shown


## w128-open: shrink away (hide = true) or bring back the instance of family `fname` standing at `origin` (a prop a tank knocked down: city_colliders.gd knock), and for a lamp or a
## signal pole also its lens glows / light shaft within GLOW_R metres. The record keeps its place; only its basis is zeroed (saved for the way back). Returns the records changed.
const BASIS_F := [0, 1, 2, 4, 5, 6, 8, 9, 10]
const GLOW_R := 5.2
var _hidden := {}                  ## key "fname@x,z" -> Array of [Family, cell index, float offset, PackedFloat32Array basis]

func hide_near(fname: String, origin: Vector3, hide: bool) -> int:
	var key := "%s@%.2f,%.2f" % [fname, origin.x, origin.z]
	var changed := 0
	if not hide:
		var rec: Array = _hidden.get(key, [])
		_hidden.erase(key)
		var touched := {}
		for r: Array in rec:
			var f: Family = r[0]
			var cell: PackedFloat32Array = f.cells[r[1]]
			var bv: PackedFloat32Array = r[3]
			for q in 9:
				cell[int(r[2]) + BASIS_F[q]] = bv[q]
			f.cells[r[1]] = cell
			touched[f] = true
			changed += 1
		for f: Family in touched:
			_refresh(f)
		return changed
	var glows := fname == "Lamps" or fname == "Signals"
	var out: Array = []
	for f in families:
		var exact := f.name == fname
		if not exact and not (glows and (f.name == "Glow" or f.name == "LampShafts")):
			continue
		var r := 0.06 if exact else GLOW_R
		var hit := false
		for cz in [_cell_z(f, origin.z - r), _cell_z(f, origin.z + r)]:
			for cx in [_cell_x(f, origin.x - r), _cell_x(f, origin.x + r)]:
				var idx: int = cz * f.n + cx
				if f.counts[idx] == 0 or out.any(func(e: Array) -> bool: return e[0] == f and e[1] == idx and e[4] == -1):
					continue
				var cell: PackedFloat32Array = f.cells[idx]
				for o in range(0, cell.size(), f.stride):
					var dx := cell[o + 3] - origin.x
					var dz := cell[o + 11] - origin.z
					if dx * dx + dz * dz > r * r:
						continue
					if not exact and (cell[o + 7] < 3.8 or cell[o + 7] > 8.5) and f.name == "Glow":
						continue
					var bv := PackedFloat32Array()
					for q in 9:
						bv.append(cell[o + BASIS_F[q]])
						cell[o + BASIS_F[q]] *= 0.0001          # shrunk to a point (not 0: no NaN normals)
					out.append([f, idx, o, bv, 0])
					hit = true
				f.cells[idx] = cell
				out.append([f, idx, 0, PackedFloat32Array(), -1])          # marks the cell as searched
		if hit:
			_refresh(f)
	var keep: Array = out.filter(func(e: Array) -> bool: return e[4] == 0)
	if not keep.is_empty():
		var prev: Array = _hidden.get(key, [])
		prev.append_array(keep)
		_hidden[key] = prev
	return keep.size()


static func _cell_x(f: Family, x: float) -> int:
	return clampi(int(floor((x - f.origin) / f.cell)), 0, f.n - 1)


static func _cell_z(f: Family, z: float) -> int:
	return clampi(int(floor((z - f.origin) / f.cell)), 0, f.n - 1)


## Upload a family's records again after a record changed: the window as it stands, or every instance when it is not windowed (headless).
func _refresh(f: Family) -> void:
	if f.shown >= 0:
		f.sig = -1
		var keep_dir := view_dir
		var keep_half := view_half
		if f.built_half >= 0.0:                          # the same wedge again
			view_dir = f.built_dir
			view_half = f.built_half - VIEW_MARGIN
		rebuild(f, f.built_at, f.built_half >= 0.0)
		view_dir = keep_dir
		view_half = keep_half
	else:
		var out := PackedFloat32Array()
		for idx in f.cells.size():
			if f.counts[idx] > 0:
				out.append_array(f.cells[idx])
		f.mm.buffer = out


## Show every instance again (no windows). The instance order changes to cell order, which does not matter for a MultiMesh.
func show_all() -> void:
	for f in families:
		var out := PackedFloat32Array()
		for idx in f.cells.size():
			if f.counts[idx] > 0:
				out.append_array(f.cells[idx])
		f.mm.buffer = out
		f.mm.visible_instance_count = f.total
		f.shown = -1
		f.sig = -1
		f.built_half = -1.0
		f.built_at = Vector2(1.0e9, 1.0e9)


## Draw only the records whose rank (float `rank_off` of a record) is below `keep` (the puffs per vent of the steam, by tier).
func set_keep(f: Family, rank_off: int, keep: float) -> void:
	f.rank_off = rank_off
	f.keep = keep
	f.built_at = Vector2(1.0e9, 1.0e9)
	f.sig = -1


## A family whose node is hidden (the tier leaves it out) is not windowed and counts nothing; shown again, its window is made on the next update.
func set_drawn(mm: MultiMesh, on: bool) -> void:
	for f in families:
		if f.mm != mm or f.drawn == on:
			continue
		f.drawn = on
		f.built_at = Vector2(1.0e9, 1.0e9)
		f.sig = -1
		f.built_half = -1.0
		if not on:
			f.shown = 0
			f.mm.visible_instance_count = 0


## Apply a new quality scale to the radii (and the shader fade ranges); the windows are rebuilt on the next update.
func set_scale(s: float) -> void:
	for f in families:
		f.scale = s
		f.apply_lod()
		f.built_at = Vector2(1.0e9, 1.0e9)
		f.sig = -1


## Triangles currently drawn by the real (not the mirrored) nodes of the windowed families.
func visible_triangles() -> int:
	var t := 0
	for f in families:
		t += f.tris * (f.total if f.shown < 0 else f.shown)
	return t


func total_triangles() -> int:
	var t := 0
	for f in families:
		t += f.tris * f.total
	return t
