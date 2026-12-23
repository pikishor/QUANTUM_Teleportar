extends "res://tests/w145_mission_lib.gd"
## w148-play: the wave 145 finger player with the sense a person has on an escort: stay beside the one being walked (a few metres ahead of her), and fight whoever is hunting her,
## not only the step's own guards.
const STAY := 5.0


func _escorting() -> bool:
	var k := _camp()
	return k.state == &"active" and k.kind == &"escort" and is_instance_valid(k.escortee)


func _goal() -> Vector3:
	if not _escorting():
		return super._goal()
	var k := _camp()
	var at: Vector3 = k.escortee.global_position
	var to := Vector3(k.pos.x - at.x, 0.0, k.pos.z - at.z)
	var p: Vector3 = pr.L.p.global_position
	var g := at + to.normalized() * STAY if not k.escort_hold else at
	return g if Vector2(g.x - p.x, g.z - p.z).length() > 2.5 else Vector3.INF


func _foe(rad: float) -> Node3D:
	var best: Node3D = null
	var bd := INF
	var p: Vector3 = pr.L.p.global_position
	for e in (Game.enemies as EnemyManager).list:                    # whoever is hunting nearby is shot (they shoot him)
		if not _alive(e) or not e.aware or e.friendly:
			continue
		var d: float = e.global_position.distance_to(p)
		if d < bd and d <= rad and _sees(e.global_position + Vector3(0.0, 1.1, 0.0)):
			bd = d
			best = e
	return best if best != null else super._foe(rad)
