class_name TerrainMesher
extends RefCounted
## Builds the vertex arrays of one square of terrain from TerrainHeight (thread-safe: pure reads after TerrainHeight.warm()). A square is `cells` x `cells` quads with a skirt (a
## wall hanging `skirt` metres below its border: it hides the crack to a neighbour of another detail level). Normals come from central differences of the height function one
## sample beyond the square, so lighting is continuous across squares and levels. Vertex COLOR = shade weights (r forest, g desert, b shoreline, a road verge).
## `build(x0, z0, size, cells, skirt, sink, want_faces)` returns {verts, norms, colors, idx, faces (collision triangles of the square itself, no skirt), min_y, max_y}.

const ROAD_VERGE_NEAR := 70.0      ## the verge weight is only computed this close to a road (saves the road query elsewhere)


## w149-speed: `pre` = {"hs", "col"} of TerrainFarBake.tile (the stored heights and shade weights of a far tile): then the height function is not asked at all.
static func build(x0: float, z0: float, size: float, cells: int, skirt: float, sink: float, want_faces: bool, morph_steps := Vector2i.ZERO, pre := {}) -> Dictionary:
	var cell := size / float(cells)
	var n1 := cells + 1
	var n3 := cells + 3
	var hs := PackedFloat32Array()
	var baked := not pre.is_empty() and sink != 0.0
	var pcol := PackedByteArray()
	if baked:
		hs = pre["hs"]
		pcol = pre["col"]
	else:
		hs.resize(n3 * n3)
		for j in n3:
			var z := z0 + float(j - 1) * cell
			for i in n3:
				hs[j * n3 + i] = TerrainHeight.height_at(x0 + float(i - 1) * cell, z)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(n1 * n1)
	norms.resize(n1 * n1)
	cols.resize(n1 * n1)
	var min_y := 1.0e9
	var max_y := -1.0e9
	var inv2 := 1.0 / (2.0 * cell)
	for j in n1:
		var z := z0 + float(j) * cell
		for i in n1:
			var x := x0 + float(i) * cell
			var k := (j + 1) * n3 + i + 1
			var h := hs[k]
			var dx := (hs[k + 1] - hs[k - 1]) * inv2
			var dz := (hs[k + n3] - hs[k - n3]) * inv2
			var o := j * n1 + i
			verts[o] = Vector3(x, h - sink, z)
			norms[o] = Vector3(-dx, 1.0, -dz).normalized()
			if baked:                                                 # the middle of the 8-bit step the mesh stores: the same byte comes out again
				cols[o] = Color((float(pcol[o * 3]) + 0.5) / 255.0, (float(pcol[o * 3 + 1]) + 0.5) / 255.0, (float(pcol[o * 3 + 2]) + 0.5) / 255.0, 0.0)
			else:
				var c := TerrainBase.shade_weights(x, z, h)
				c.a = TerrainRoads.shoulder_weight(x, z) if sink == 0.0 else 0.0
				cols[o] = c
			min_y = minf(min_y, h - sink)
			max_y = maxf(max_y, h - sink)
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	var anc0 := _ancestors(morph_steps)
	idx.resize(cells * cells * 6)
	var w := 0
	for j in cells:
		for i in cells:
			var a := j * n1 + i
			var b := a + 1
			var c2 := a + n1
			var d := c2 + 1
			# the diagonal follows the surface (the shorter one), so ridges are not cut by it; w133-popin: with a geomorph a cell on the diagonal of its coarser
			# parent takes the parent's diagonal (else the morphed mesh folds across the parent's crease and is not the parent's surface)
			var main_diag := absf(verts[a].y - verts[d].y) <= absf(verts[b].y - verts[c2].y)
			if morph_steps != Vector2i.ZERO:
				main_diag = _orient(hs, n3, cells, i, j, 1, anc0)
			if main_diag:
				idx[w] = a
				idx[w + 1] = b
				idx[w + 2] = d
				idx[w + 3] = a
				idx[w + 4] = d
				idx[w + 5] = c2
			else:
				idx[w] = a
				idx[w + 1] = b
				idx[w + 2] = c2
				idx[w + 3] = b
				idx[w + 4] = d
				idx[w + 5] = c2
			w += 6
	if want_faces:
		faces.resize(idx.size())
		for t in idx.size():
			faces[t] = verts[idx[t]]
	# skirt: duplicate the border ring `skirt` metres lower and stitch it
	if skirt > 0.0:
		var ring: Array[int] = []
		for i in n1:
			ring.append(i)                                    # top edge, west to east
		for j in range(1, n1):
			ring.append(j * n1 + cells)                       # east edge, north to south
		for i in range(cells - 1, -1, -1):
			ring.append(cells * n1 + i)                       # bottom edge, east to west
		for j in range(cells - 1, 0, -1):
			ring.append(j * n1)                               # west edge, south to north
		var base := verts.size()
		var m := ring.size()
		for r in m:
			var v := verts[ring[r]]
			verts.append(Vector3(v.x, v.y - skirt, v.z))
			norms.append(norms[ring[r]])
			cols.append(cols[ring[r]])
		var sk := PackedInt32Array()
		sk.resize(m * 12)
		var s := 0
		for r in m:
			var r2 := (r + 1) % m
			var t0 := ring[r]
			var t1 := ring[r2]
			var b0 := base + r
			var b1 := base + r2
			# both windings: the wall is visible from outside whichever way the ring runs (the skirt material is double-sided)
			sk[s] = t0
			sk[s + 1] = t1
			sk[s + 2] = b0
			sk[s + 3] = t1
			sk[s + 4] = b1
			sk[s + 5] = b0
			sk[s + 6] = t0
			sk[s + 7] = b0
			sk[s + 8] = t1
			sk[s + 9] = t1
			sk[s + 10] = b0
			sk[s + 11] = b1
			s += 12
		idx.append_array(sk)
		min_y -= skirt
	var out := {"verts": verts, "norms": norms, "colors": cols, "idx": idx, "faces": faces, "min_y": min_y, "max_y": max_y, "cell": cell}
	if morph_steps != Vector2i.ZERO:
		out["morph"] = _morph_targets(hs, n3, cells, verts.size(), morph_steps, skirt)
	return out


## w139 CI: the height of the built surface at (x, z): the triangle of `build(x0, z0, size, cells, 0, 0, _, morph_steps)` under the point, with the same split of its cell (the
## shorter diagonal, or the parent's with a geomorph). That surface is what the hero sees and what the collider of the chunk is made of (`faces`); between the grid points it
## lies up to about 2 m under TerrainHeight.height_at on a sharp ridge (cells of 7.8 m). Reads only the corners it needs (a few height_at calls).
static func surface_y(x0: float, z0: float, size: float, cells: int, morph_steps: Vector2i, x: float, z: float) -> float:
	var cell := size / float(cells)
	var fi := clampf((x - x0) / cell, 0.0, float(cells))
	var fj := clampf((z - z0) / cell, 0.0, float(cells))
	var i := mini(int(floor(fi)), cells - 1)
	var j := mini(int(floor(fj)), cells - 1)
	var fx := fi - float(i)
	var fz := fj - float(j)
	var ha := _grid_h(x0, z0, cell, i, j)
	var hb := _grid_h(x0, z0, cell, i + 1, j)
	var hc := _grid_h(x0, z0, cell, i, j + 1)
	var hd := _grid_h(x0, z0, cell, i + 1, j + 1)
	var main_diag := absf(ha - hd) <= absf(hb - hc)
	if morph_steps != Vector2i.ZERO:
		main_diag = _orient_at(x0, z0, cell, cells, i, j, 1, _ancestors(morph_steps))
	if main_diag:                                         # triangles (a, b, d) and (a, d, c)
		if fx >= fz:
			return ha + fx * (hb - ha) + fz * (hd - hb)
		return ha + fz * (hc - ha) + fx * (hd - hc)
	if fx + fz <= 1.0:                                    # triangles (a, b, c) and (b, d, c)
		return ha + fx * (hb - ha) + fz * (hc - ha)
	return hd + (1.0 - fx) * (hc - hd) + (1.0 - fz) * (hb - hd)


## The height of grid point (i, j) of a square as `build` stores it (a 32-bit float in its PackedFloat32Array: the same diagonal ties).
static func _grid_h(x0: float, z0: float, cell: float, i: int, j: int) -> float:
	return PackedFloat32Array([TerrainHeight.height_at(x0 + float(i) * cell, z0 + float(j) * cell)])[0]


## `_orient` for `surface_y`: the same rule, with the corner heights read from TerrainHeight instead of the square's height array.
static func _orient_at(x0: float, z0: float, cell: float, cells: int, i0: int, j0: int, st: int, anc: Array[int]) -> bool:
	var ha := _grid_h(x0, z0, cell, i0, j0)
	var hb := _grid_h(x0, z0, cell, i0 + st, j0)
	var hc := _grid_h(x0, z0, cell, i0, j0 + st)
	var hd := _grid_h(x0, z0, cell, i0 + st, j0 + st)
	var own := absf(ha - hd) <= absf(hb - hc)
	var big := -1
	for a in anc:
		if a == st * 2:
			big = a
	if big < 0 or big > cells:
		return own
	var p0 := mini((i0 / big) * big, cells - big)
	var q0 := mini((j0 / big) * big, cells - big)
	var pm := _orient_at(x0, z0, cell, cells, p0, q0, big, anc)
	var li := (i0 - p0) / st
	var lj := (j0 - q0) / st
	if pm and li == lj:
		return true
	if not pm and li != lj:
		return false
	return own


## w133-popin (GEOMORPH): for every vertex the height the same spot has on the grid `steps.x` times coarser (the next detail level) and `steps.y` times coarser
## (the far tiles), each interpolated over the coarse cell's own two triangles (the same shorter-diagonal rule as above), so a vertex shader can slide a chunk
## into exactly the shape of the level that replaces it before the swap (assets/shaders/terrain.gdshader). Skirt vertices follow their border vertex.
static func _morph_targets(hs: PackedFloat32Array, n3: int, cells: int, nverts: int, steps: Vector2i, skirt: float) -> PackedVector2Array:
	var n1 := cells + 1
	var anc := _ancestors(steps)
	var uv2 := PackedVector2Array()
	uv2.resize(nverts)
	for j in n1:
		for i in n1:
			uv2[j * n1 + i] = Vector2(_coarse_h(hs, n3, cells, i, j, steps.x, anc), _coarse_h(hs, n3, cells, i, j, steps.y, anc))
	if nverts > n1 * n1:                                   # the skirt ring, in the order it was appended
		var ring: Array[int] = []
		for i in n1:
			ring.append(i)
		for j in range(1, n1):
			ring.append(j * n1 + cells)
		for i in range(cells - 1, -1, -1):
			ring.append(cells * n1 + i)
		for j in range(cells - 1, 0, -1):
			ring.append(j * n1)
		for r in ring.size():
			uv2[n1 * n1 + r] = uv2[ring[r]] - Vector2(skirt, skirt)
	return uv2


## The coarser grids above a cell of step 1 (2, 4 ...), from the morph steps (x: next level, y: far tiles).
static func _ancestors(steps: Vector2i) -> Array[int]:
	var out: Array[int] = []
	var s := 2
	while s <= maxi(steps.x, steps.y):
		out.append(s)
		s *= 2
	return out


## True when the cell of step `st` at (i0, j0) is split along a-d (the main diagonal). A cell on its parent's diagonal follows the parent (recursively up `anc`), any
## other cell takes the shorter diagonal of its own corners (the rule of the far tiles, the top level).
static func _orient(hs: PackedFloat32Array, n3: int, cells: int, i0: int, j0: int, st: int, anc: Array[int]) -> bool:
	var ha := hs[(j0 + 1) * n3 + i0 + 1]
	var hb := hs[(j0 + 1) * n3 + i0 + st + 1]
	var hc := hs[(j0 + st + 1) * n3 + i0 + 1]
	var hd := hs[(j0 + st + 1) * n3 + i0 + st + 1]
	var own := absf(ha - hd) <= absf(hb - hc)
	var big := -1
	for a in anc:
		if a == st * 2:
			big = a
	if big < 0 or big > cells:
		return own
	var p0 := mini((i0 / big) * big, cells - big)
	var q0 := mini((j0 / big) * big, cells - big)
	var pm := _orient(hs, n3, cells, p0, q0, big, anc)
	var li := (i0 - p0) / st
	var lj := (j0 - q0) / st
	if pm and li == lj:
		return true
	if not pm and li != lj:
		return false
	return own


static func _coarse_h(hs: PackedFloat32Array, n3: int, cells: int, i: int, j: int, st: int, anc: Array[int] = []) -> float:
	if st <= 1:
		return hs[(j + 1) * n3 + i + 1]
	var i0 := mini((i / st) * st, cells - st)
	var j0 := mini((j / st) * st, cells - st)
	var fx := float(i - i0) / float(st)
	var fz := float(j - j0) / float(st)
	var ha: float = hs[(j0 + 1) * n3 + i0 + 1]
	var hb: float = hs[(j0 + 1) * n3 + i0 + st + 1]
	var hc: float = hs[(j0 + st + 1) * n3 + i0 + 1]
	var hd: float = hs[(j0 + st + 1) * n3 + i0 + st + 1]
	if _orient(hs, n3, cells, i0, j0, st, anc):
		if fx >= fz:
			return ha + fx * (hb - ha) + fz * (hd - hb)
		return ha + fz * (hc - ha) + fx * (hd - hc)
	if fx + fz <= 1.0:
		return ha + fx * (hb - ha) + fz * (hc - ha)
	return hd + (1.0 - fx) * (hc - hd) + (1.0 - fz) * (hb - hd)


## An ArrayMesh from `build` output (main thread).
static func to_mesh(d: Dictionary) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = d["verts"]
	arr[Mesh.ARRAY_NORMAL] = d["norms"]
	arr[Mesh.ARRAY_COLOR] = d["colors"]
	arr[Mesh.ARRAY_INDEX] = d["idx"]
	if d.has("morph"):                                      # w133-popin: UV2 = the coarse heights, UV.x = 1 marks a morphing chunk
		arr[Mesh.ARRAY_TEX_UV2] = d["morph"]
		var flag := PackedVector2Array()
		flag.resize((d["verts"] as PackedVector3Array).size())
		flag.fill(Vector2(1.0, 0.0))
		arr[Mesh.ARRAY_TEX_UV] = flag
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
