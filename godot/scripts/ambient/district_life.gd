extends "res://scripts/ambient/terrace_life.gd"
## w148-world: the people of the DISTRICT ROWS (scripts/world/city_district_rows.gd): people at the tables, pairs who stand and talk round a fire drum, a radio barrel, a spice cart
## or a holo kiosk, and the keepers behind the counters of the shop rooms. As TerraceLife: pooled crowd slots pinned to a spot near the hero, nothing new is built or drawn,
## everybody runs from gunfire, nobody appears where the camera looks. One object per `role`. W148W_OLD=1: no rows, so nobody.

const SIT := 1                           ## the pin kinds of AmbientCrowd.pin_sitter
const TALK := 3
const KEEP := 4
const ROLE_CAPS := {SIT: [4, 6, 8], TALK: [4, 6, 8], KEEP: [2, 3, 4]}

var role := SIT


func _init(r := SIT) -> void:
	role = r
	pin_kind = r


func setup(crowd_ref: RefCounted) -> void:
	super.setup(crowd_ref)
	_rng.seed = 14800 + role


func set_tier(level: int) -> void:
	cap = int((ROLE_CAPS[role] as Array)[clampi(level, 0, 2)])


func spots() -> Array[Vector4]:
	var sd := StreetDetail.instance
	if sd == null or not sd.built:
		return []
	match role:
		SIT: return sd.district_rows.seats
		TALK: return sd.district_rows.talkers
	return sd.district_rows.keepers

