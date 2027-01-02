extends InteriorPeople
## w150: the street's skinned people as passengers, drivers and waiting travellers: a child of a train car (or a station), placed in ITS space, so they ride along without being written again.

func _write(n: int, at: Vector3, yaw: float, size: float, clip: int, was: int, blend: float, ph: float, seed_v: float, amp: float, flags: float) -> void:
	if _eye != Vector3.INF and is_inside_tree():
		var e := global_transform.affine_inverse() * _eye
		if Vector2(at.x - e.x, at.z - e.z).length() < LENS_R and absf(e.y - at.y - 1.2) < 1.3:
			size = 0.0
	MB.write_instance(_buf, n, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at), true, Color(float(clip), float(was), blend * blend * (3.0 - 2.0 * blend), ph), true, Color(seed_v, ph * TAU, amp, flags))
