class_name RideUse
extends RefCounted
## The one contextual USE of the railway and the ships (wave 106): "CLIMB TO ROOF", "SIT", "STAND UP", "TAKE HELM", "LEAVE HELM", "MAN GUN", "LEAVE GUN", "BOARD". The HUD hint and the touch USE
## button ask `prompt()`; the worlds (RailWorld, ShipWorld) handle the press themselves in their physics tick. "" when nothing is in reach (or a car is: the car's ENTER comes first).


static func prompt() -> String:
	if not Game.is_playing() or not is_instance_valid(Game.player):
		return ""
	if VehicleManager.W137:                           # w137 #12: the ride's word only when the ride is what a USE press does (UseRouter: one target per press)
		match UseRouter.target():
			&"lift":
				return TowerLift.instance.use_prompt() if TowerLift.instance != null else ""
			&"rail":
				return RailWorld.instance.use_prompt() if RailWorld.instance != null else ""
			&"ship":
				return ShipWorld.instance.use_prompt() if ShipWorld.instance != null else ""
		return ""
	var tl := TowerLift.instance                      # wave 121 (w121-lifts): LIFT at a lift call spot or inside the cabin (before the car check: the lift wins over a kerb car)
	if tl != null:
		var s3 := tl.use_prompt()
		if s3 != "":
			return s3
	if is_instance_valid(Game.vehicles) and Game.vehicles.has_method(&"nearest") and Game.player.get("vehicle") == null:
		if Game.vehicles.call(&"nearest", Game.player.global_position, 4.0) != null:
			return ""
	var rw := RailWorld.instance
	if rw != null:
		var s := rw.use_prompt()
		if s != "":
			return s
	var sw := ShipWorld.instance
	if sw != null:
		var s2 := sw.use_prompt()
		if s2 != "":
			return s2
	return ""
