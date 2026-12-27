extends RefCounted
## w146-world-hero (score_w145 gap 1: "denser sidewalk life"): people sitting at the cafe terraces of the sidewalks (StreetDetail TERRACE, its `terrace_seats`), the way StreetLife
## seats them on benches: a pooled crowd slot pinned to a chair (AmbientCrowd.pin_sitter), facing the table. Nothing new is built or drawn (the crowd MultiMesh draws them); a sitter
## stays SIT_STAY s, runs from gunfire like everybody (the crowd's flee unpins him), and the chair is free for the next one. Two at a table when the pool allows: friends at a coffee.
## Never on a chair the camera looks at (AmbientCrowd.spot_seen: nobody pops into view). W146T_OLD=1: no terraces, nobody seated (the wave 145 sidewalk).

const CAPS: Array[int] = [4, 6, 8]       ## people seated at terraces at once per tier (crowd slots, LOW 48 / MED 84 / HIGH 96 in the pool)
const EVERY := 0.5
const SIT_STAY := Vector2(18.0, 50.0)
const REACH := 36.0                      ## terrace chairs within this of the hero get people

var crowd: RefCounted
var cap := 6
var pin_kind := 1                        ## w148: AmbientCrowd.pin_sitter's kind (1 seated; district_life.gd: 3 talks, 4 keeps a shop)
var sat := 0                             ## people seated so far (tests)
var _slot := PackedInt32Array()          ## per seat: the crowd slot on it (-1 none)
var _until := PackedFloat32Array()
var _t := 0.0
var _clock := 0.0
var _n := -1
var _rng := RandomNumberGenerator.new()


func setup(crowd_ref: RefCounted) -> void:
	crowd = crowd_ref
	_rng.seed = 14646
	reset()


func set_tier(level: int) -> void:
	cap = CAPS[clampi(level, 0, 2)]


func reset() -> void:
	_n = -1
	_slot.resize(0)
	_until.resize(0)
	_t = 0.0


static func seats() -> Array[Vector4]:
	if not StreetDetail.terrace_on or StreetDetail.instance == null or not StreetDetail.instance.built:
		return []
	return StreetDetail.instance.terrace_seats


## w148: the places this object fills.
func spots() -> Array[Vector4]:
	return seats()


func sitting_count() -> int:
	var n := 0
	for s in _slot:
		if s >= 0:
			n += 1
	return n


## Seated terrace people within `r` of `pos` (tests, the census).
func sitting_near(pos: Vector3, r: float) -> int:
	var st := spots()
	var n := 0
	for k in mini(_slot.size(), st.size()):
		if _slot[k] >= 0 and Vector2(st[k].x - pos.x, st[k].y - pos.z).length() <= r:
			n += 1
	return n


func step(delta: float, center: Vector3) -> void:
	_clock += delta
	_t -= delta
	if _t > 0.0 or crowd == null:
		return
	_t = EVERY
	var st := spots()
	if st.size() != _n:
		for k in _slot.size():
			if _slot[k] >= 0 and crowd.is_seated(_slot[k], pin_kind):
				crowd.stand_up(_slot[k])
		_n = st.size()
		_slot.resize(_n)
		_slot.fill(-1)
		_until.resize(_n)
	if _n <= 0:
		return
	var active := 0
	for k in _n:
		var sl := _slot[k]
		if sl < 0:
			continue
		var p: Vector3 = crowd.person_position(sl)
		if not crowd.is_seated(sl, pin_kind) or Vector2(p.x - st[k].x, p.z - st[k].y).length() > 1.0:
			_slot[k] = -1                                    # he ran (gunfire), was shot, or the slot went back to the walkers
		elif _clock > _until[k] or Vector2(st[k].x - center.x, st[k].y - center.z).length() > REACH * 1.6:
			crowd.stand_up(sl)
			_slot[k] = -1
		else:
			active += 1
	var r2 := REACH * REACH
	for k in _n:
		if active >= cap:
			break
		if _slot[k] >= 0:
			continue
		var s4 := st[k]
		if (s4.x - center.x) * (s4.x - center.x) + (s4.y - center.z) * (s4.y - center.z) > r2:
			continue
		if crowd.has_method(&"spot_seen") and crowd.spot_seen(Vector3(s4.x, 0.0, s4.y)):
			continue
		var slot: int = crowd.claim_slot(center)
		if slot < 0:
			break
		crowd.pin_sitter(slot, s4.x, s4.y, int(s4.w), int(s4.z), pin_kind)
		_slot[k] = slot
		_until[k] = _clock + _rng.randf_range(SIT_STAY.x, SIT_STAY.y)
		active += 1
		sat += 1
