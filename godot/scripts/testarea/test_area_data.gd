class_name TestAreaData
extends RefCounted
## THE TEST GROUNDS (wave 131, plan line 131 "a real TEST AREA: ranges, vehicle track, air course, snake course"). Pure data and the ground: no nodes. The grounds are an ISLAND in the south-west
## sea (no flat dry site exists anywhere on the 9 km island: tests/dev_w131_site.gd found every 800 x 640 m window of land 120 m+ high to low), raised from the sea floor (-50 m) to DECK_Y by
## `carve`, the outermost link of TerrainHeight.height_at: a flat deck, a sand beach round it and a steep shelf down to the old floor. One box test per sample away from it.
## Layout in LOCAL metres (x east, z south, origin CENTRE): the landing strip on the north side, the hub (QUANTUM PAD, station board, spawn yard) south of it, the weapons range and the blast pad
## in the west, the snake course in the south-west, the vehicle track (a stadium oval with two jumps) and the tank course in its infield in the east; the air course rings over all of it.
## W131T_OLD=1: no test grounds at all (the island, the pad, the menu entries and the stations are gone: the old game).

static var on := OS.get_environment("W131T_OLD") != "1"

const CENTRE := Vector2(-2200.0, 3150.0)
const DECK_Y := 1.2
const HX := 520.0                     ## half size of the flat deck (x)
const HZ := 400.0                     ## half size of the flat deck (z)
const CORNER := 110.0                 ## corner radius of the deck
const BEACH := 34.0                   ## m of sand from the deck edge down to BEACH_Y
const BEACH_Y := -3.4
const SHELF := 80.0                   ## m from the foot of the beach down to the old sea floor
const REACH := BEACH + SHELF + 4.0

# --- stations (local x, z) -------------------------------------------------------------------------------------------------------------
const PAD := Vector2(0.0, -232.0)                       ## the QUANTUM PAD (fast travel) at the hub
const HUB := Vector2(14.0, -246.0)                      ## the station board (GO TO a station, LEAVE THE GROUNDS)
const SPAWN_KIOSK := Vector2(-92.0, -236.0)
const SPAWN_YARD := Vector2(-110.0, -186.0)             ## where the spawn panel puts what it spawns (70 x 50 m of concrete)
const SPAWN_YARD_SIZE := Vector2(76.0, 56.0)
const RANGE_LINE := Vector2(-330.0, -170.0)             ## the firing line, the range runs to +z
const RANGE_KIOSK := Vector2(-344.0, -178.0)
const RANGE_DISTS: Array[float] = [10.0, 25.0, 50.0, 100.0, 200.0]
const RANGE_OFFX: Array[float] = [-5.0, 5.0, -9.0, 11.0, 0.0]
const MOVERS: Array[Dictionary] = [{"d": 35.0, "amp": 9.0, "speed": 0.55}, {"d": 75.0, "amp": 14.0, "speed": 0.35}]
const BLAST_PAD := Vector2(-330.0, 190.0)
const BLAST_R := 30.0
const BLAST_KIOSK := Vector2(-330.0, 128.0)              ## 62 m from the centre of the pad
const BLAST_DUMMIES: Array[float] = [3.0, 6.0, 10.0, 15.0, 22.0]
const SNAKE_KIOSK := Vector2(-232.0, 300.0)
const SNAKE_START := Vector2(-212.0, 300.0)
const TRACK_C := Vector2(250.0, 40.0)                     ## the stadium oval: two straights of 2 * TRACK_A along x, semicircles of TRACK_R
const TRACK_A := 110.0
const TRACK_R := 120.0
const TRACK_W := 16.0
const TRACK_KIOSK := Vector2(250.0, -104.0)             ## north of the start line
const TANK_KIOSK := Vector2(250.0, -40.0)               ## in the infield
const AIR_KIOSK := Vector2(96.0, -292.0)
const HELI_PAD := Vector2(120.0, -270.0)
const STRIP_C := Vector2(0.0, -336.0)                   ## the landing strip along x
const STRIP_LEN := 860.0
const STRIP_W := 40.0
const KIOSK_R := 5.0                                     ## on foot within this of a kiosk: its panel opens
const KIOSK_LEAVE := 7.5                                 ## a panel closes, and a LEAVE / END quiet ends, this far from the kiosk

const STATIONS: Array[StringName] = [&"hub", &"range", &"blast", &"track", &"tank", &"air", &"snake", &"spawn"]
const TITLES := {&"hub": "TEST GROUNDS", &"range": "WEAPONS RANGE", &"blast": "BLAST PAD", &"track": "VEHICLE TRACK", &"tank": "TANK COURSE", &"air": "AIR COURSE",
	&"snake": "SNAKE COURSE", &"spawn": "SPAWN YARD"}


static func kiosk(id: StringName) -> Vector2:
	match id:
		&"hub":
			return HUB
		&"range":
			return RANGE_KIOSK
		&"blast":
			return BLAST_KIOSK
		&"track":
			return TRACK_KIOSK
		&"tank":
			return TANK_KIOSK
		&"air":
			return AIR_KIOSK
		&"snake":
			return SNAKE_KIOSK
		&"spawn":
			return SPAWN_KIOSK
	return HUB


## The way a kiosk faces (the side the hero stands on): yaw of its front, and the unit vector of it (local x, z).
const KIOSK_YAWS := {&"hub": PI, &"range": PI, &"blast": 0.0, &"track": PI, &"tank": PI, &"air": PI, &"snake": PI * 0.5, &"spawn": PI}


static func kiosk_yaw(id: StringName) -> float:
	return float(KIOSK_YAWS.get(id, PI))


static func kiosk_front(id: StringName) -> Vector2:
	var y := kiosk_yaw(id)
	return Vector2(sin(y), cos(y))


## local (x, z) -> world position on the deck.
static func world(l: Vector2, up := 0.0) -> Vector3:
	return Vector3(CENTRE.x + l.x, DECK_Y + up + bump(l.x, l.y), CENTRE.y + l.y)


static func local(p: Vector3) -> Vector2:
	return Vector2(p.x - CENTRE.x, p.z - CENTRE.y)


## Signed distance from the deck's rounded rectangle (negative inside).
static func deck_sd(lx: float, lz: float) -> float:
	var qx := absf(lx) - (HX - CORNER)
	var qz := absf(lz) - (HZ - CORNER)
	var out := Vector2(maxf(qx, 0.0), maxf(qz, 0.0)).length()
	return out + minf(maxf(qx, qz), 0.0) - CORNER


## True on the deck (plus margin m).
static func inside(x: float, z: float, margin := 0.0) -> bool:
	if not on:
		return false
	var lx := x - CENTRE.x
	var lz := z - CENTRE.y
	if absf(lx) > HX + margin or absf(lz) > HZ + margin:
		return false
	return deck_sd(lx, lz) <= margin


## True anywhere the island changes the ground (deck, beach, shelf) plus margin.
static func near(x: float, z: float, margin := 0.0) -> bool:
	return on and absf(x - CENTRE.x) < HX + REACH + margin and absf(z - CENTRE.y) < HZ + REACH + margin


# --- the tank course mounds (real ground: the hull rides them) --------------------------------------------------------------------
const MOUNDS: Array[Vector3] = [Vector3(190.0, 10.0, 2.2), Vector3(250.0, 70.0, 2.6), Vector3(320.0, 20.0, 1.8)]     ## local x, z, height (radius MOUND_R)
const MOUND_R := 14.0


static func bump(lx: float, lz: float) -> float:
	var h := 0.0
	for m in MOUNDS:
		var d := Vector2(lx - m.x, lz - m.y).length()
		if d < MOUND_R:
			var k := 0.5 + 0.5 * cos(PI * d / MOUND_R)
			h = maxf(h, m.z * k)
	return h


## The ground with the island: the outermost link of TerrainHeight.height_at.
static func carve(x: float, z: float, h: float) -> float:
	if not on:
		return h
	var lx := x - CENTRE.x
	var lz := z - CENTRE.y
	if absf(lx) > HX + REACH or absf(lz) > HZ + REACH:
		return h
	var sd := deck_sd(lx, lz)
	if sd <= 0.0:
		return DECK_Y + bump(lx, lz)
	if sd < BEACH:
		var k := sd / BEACH
		return maxf(lerpf(DECK_Y, BEACH_Y, k * k * (3.0 - 2.0 * k)), h)
	if sd < BEACH + SHELF:
		var k2 := (sd - BEACH) / SHELF
		var s := k2 * k2 * (3.0 - 2.0 * k2)
		return maxf(lerpf(BEACH_Y, h, s), h)
	return h


# --- the vehicle track ------------------------------------------------------------------------------------------------------------
## Point on the centre line of the stadium oval at u in [0, 1) (clockwise seen from above: east along the north straight first), local.
static func track_point(u: float) -> Vector2:
	var straight := 2.0 * TRACK_A
	var arc := PI * TRACK_R
	var total := 2.0 * straight + 2.0 * arc
	var s := fposmod(u, 1.0) * total
	if s < straight:
		return TRACK_C + Vector2(-TRACK_A + s, -TRACK_R)
	s -= straight
	if s < arc:
		var a := -PI * 0.5 + s / TRACK_R
		return TRACK_C + Vector2(TRACK_A + cos(a) * TRACK_R, sin(a) * TRACK_R)
	s -= arc
	if s < straight:
		return TRACK_C + Vector2(TRACK_A - s, TRACK_R)
	s -= straight
	var b := PI * 0.5 + s / TRACK_R
	return TRACK_C + Vector2(-TRACK_A + cos(b) * TRACK_R, sin(b) * TRACK_R)


static func track_length() -> float:
	return 4.0 * TRACK_A + 2.0 * PI * TRACK_R


## Distance from the track's centre line (local).
static func track_dist(l: Vector2) -> float:
	var q := l - TRACK_C
	var cx := clampf(q.x, -TRACK_A, TRACK_A)
	return absf(Vector2(q.x - cx, q.y).length() - TRACK_R)


## Lap gates: u along the oval (start line first).
const START_U := 0.03                   ## the start / finish line, 36 m into the north straight (the grid stands on the straight before it)
const TRACK_GATES: Array[float] = [0.03, 0.28, 0.53, 0.78]
## Jumps: u of the ramp start (cars go up a RAMP_LEN ramp, fly JUMP_DIST)
const TRACK_JUMPS: Array[float] = [0.11, 0.61]
const RAMP_LEN := 9.0
const RAMP_W := 9.0
const RAMP_H := 1.6
const JUMP_DIST := 30.0
const JUMP_APEX := 3.4
const JUMP_MIN_SPEED := 12.0

# --- the tank course: flags in order (local), targets (hulks) ------------------------------------------------------------------------
const TANK_FLAGS: Array[Vector2] = [Vector2(200.0, -30.0), Vector2(170.0, 40.0), Vector2(220.0, 100.0), Vector2(300.0, 90.0), Vector2(340.0, 30.0), Vector2(300.0, -30.0)]
const TANK_BLOCKS: Array[Vector2] = [Vector2(230.0, -10.0), Vector2(262.0, 0.0), Vector2(290.0, -12.0), Vector2(200.0, 70.0), Vector2(280.0, 50.0)]
const TANK_HULKS: Array[Vector2] = [Vector2(150.0, 100.0), Vector2(360.0, 80.0), Vector2(350.0, -20.0)]
const FLAG_R := 9.0

# --- the air course: rings (local x, z, height above the deck, radius) -------------------------------------------------------------
static func heli_rings() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for i in 10:
		var a := TAU * float(i) / 10.0 - PI * 0.5
		var h := 18.0 + 14.0 * (0.5 + 0.5 * sin(float(i) * 1.3))
		out.append(Vector4(30.0 + cos(a) * 300.0, 0.0 + sin(a) * 230.0, h, 8.0))
	return out


static func plane_rings() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for i in 10:
		var a := TAU * float(i) / 10.0 - PI * 0.5
		var h := 80.0 + 40.0 * (0.5 + 0.5 * sin(float(i) * 0.9))
		out.append(Vector4(cos(a) * 900.0, sin(a) * 700.0, h, 24.0))
	return out


# --- the snake course: pylons (local x, z, height) and gates (local x, z, height above the deck, radius) ------------------------------------
const PYLONS: Array[Vector3] = [Vector3(-190.0, 270.0, 30.0), Vector3(-150.0, 330.0, 34.0), Vector3(-110.0, 270.0, 38.0), Vector3(-70.0, 330.0, 34.0), Vector3(-30.0, 270.0, 40.0),
	Vector3(10.0, 330.0, 36.0), Vector3(50.0, 280.0, 42.0)]
static func snake_gates() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for i in PYLONS.size() - 1:
		var a := PYLONS[i]
		var b := PYLONS[i + 1]
		out.append(Vector4((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, minf(a.z, b.z) * 0.5, 6.0))
	return out
