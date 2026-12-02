extends "res://tests/bot_landscape.gd"
## w136-world audit bot (look-dev only, not a test): every view of tests/bot_landscape.gd plus
##   "map:mode[,x,z]"  the hero stands at (x, z) (default the city centre street), the map screen opens: mode city | region | world (everything discovered)
##   "mini:x,z,yaw"     the hero on the ground at (x, z) with the HUD and its minimap shown
## tools/bot.sh res://tests/bot_world_audit_w136.gd OUT EVERY COUNT with LS_VIEWS as bot_landscape.

func _apply(p: Player, v: String, k: int) -> void:
	var ms := Game.get_tree().root.find_child("MapScreen", true, false) as MapScreen
	if v.begins_with("map:"):
		var a := v.substr(4).split(",")
		if k == 0:
			var pos := Vector3(14.0, 0.0, 120.0) if a.size() < 3 else Vector3(float(a[1]), 0.0, float(a[2]))
			pos.y = TerrainHeight.height_at(pos.x, pos.z) + 1.0
			p.global_position = pos
			_settle(pos)
		if k == 2 and ms != null:
			if ms.is_open():
				ms.close_screen()
			ms.open()
			for x in range(-1100, 1101, 120):
				for z in range(-1100, 1101, 120):
					ms.discover(Vector3(x, 0, z), 200.0)
			if a[0] == "region":
				ms.set_region_mode()
			elif a[0] == "world":
				ms.set_world_mode(true)
		return
	if ms != null and ms.is_open() and k == 0:
		ms.close_screen()
	if v.begins_with("mini:"):
		if _hud != null:
			_hud.visible = true
		v = "hero:" + v.substr(5)
	super._apply(p, v, k)
