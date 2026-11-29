extends Node
## w130-critic: hides an enemy body that sits inside CriticW130.CAM_HIDE of the camera (on a phone a drone or trooper there covers the whole screen; at wanted level 5 that was
## 22% of the time). It runs after the camera rig (process_priority above CameraRig.RIG_PRIORITY), so it sees the camera where this frame draws it. A child of EnemyManager.

const PRIORITY := 200


func _ready() -> void:
	process_priority = PRIORITY


func _process(_delta: float) -> void:
	var em := get_parent() as EnemyManager
	var cam := Game.camera
	if em == null or not is_instance_valid(cam):
		return
	var on := CriticW130.fix("lens")
	var cpos := cam.global_position
	for e in em.list:
		if e.active:
			e.set_cam_near(on and cpos.distance_to(e.center()) < CriticW130.CAM_HIDE + (CriticW130.CAM_HIDE_GAP if e._cam_near else 0.0))
