extends RefCounted
## w130-hunters, plan line 130 "ENEMIES THAT FIND YOU", part B: THE CITY. Real scene, real fingers (tests/hunters_w130_lib.gd). In the city streets the hero is wanted at level 1 to 5 in
## turn and runs off down the street with the left thumb; the hunters must find him within FIND_S game seconds at every level. While they have lost him they must search where he was LAST
## SEEN (their steps point at that spot, not through the walls at where he really is), none may appear in view, none may stand stuck.
## Every check marked [old fails] fails with W130H_OLD=1 (the old code: an aware enemy always walked straight at the hero's real position, and reinforcements popped up wherever the road
## grid gave a point, in view or not).
## Run: tools/test.sh tests/test_hunters_w130_b.gd
const Lib := preload("res://tests/hunters_w130_lib.gd")
const TIMEOUT_SECONDS := 140
const FIND_S := 30.0
const STARTS := [Vector3(-30.0, 0.0, 4.0), Vector3(150.0, 0.0, -80.0), Vector3(-160.0, 0.0, 150.0), Vector3(240.0, 0.0, 160.0), Vector3(-80.0, 0.0, -240.0)]

var L: Lib
var to_lkp := 0.0                         ## summed cosines of the lost hunters' steps with the way to the last-seen spot ...
var to_hero := 0.0                        ## ... and with the way to the hero
var samples := 0
var _last_seen := Vector3.INF
var _lost_at := 0.0
var _prev := {}
var regain_checked := false              ## the lose-and-regain check ran at one of the corners (test_hunters_w130_d)
var _hold := 0.0                          ## heat held at this level while > 0 (lose-and-regain: with the hunter > 70 m away the heat decayed to 0 in 23 s and the search stopped)


func run(h: Node) -> void:
	L = Lib.new()
	await L.setup(h)
	var city := Game.world as City
	var times := []
	for lv in range(1, 6):
		var at: Vector3 = city.road_point_near(STARTS[lv - 1], 0.0, 30.0)
		if not at.is_finite():
			at = STARTS[lv - 1]
		await L.place(Vector3(at.x, 0.0, at.z), float(lv) * 1.3)
		Game.heat = float(lv) - 0.2
		_last_seen = Vector3.INF
		_prev.clear()
		await _run_for(1.0)
		L.fg.stick(Vector2(0.0, -1.0))                   # he runs off down the street to hide
		await _run_for(5.0)
		L.fg.stick(Vector2.ZERO)
		var t0 := L.t
		var found := false
		while L.t - t0 < FIND_S:
			await _tick()
			if L.seers() > 0 and L.t - t0 > 0.1:
				found = true
				break
		times.append("L%d %s" % [lv, ("%.1f s" % (L.t - t0)) if found else "never"])
		TestLib.check(found, ("[old fails] " if lv == 1 else "") + "level %d in the city: a hunter finds the hidden hero within %.0f s (%s, %d enemies alive)" % [lv, FIND_S, times[-1], L.hunters_alive()])
		await _run_for(4.0)                              # the fight goes on a little: more lost / found phases to sample
	# the lose-and-regain part runs in tests/test_hunters_w130_d.gd (w130-integrator: together the file took 130 s of its 140 s alone and timed out under any load)
	print("city find times: ", times, "  spawns ", L.spawns, "  lost-search samples ", samples, " to last-seen ", snappedf(to_lkp / maxf(samples, 1), 0.01), " to hero ", snappedf(to_hero / maxf(samples, 1), 0.01))
	# w130-ci-apk: the "go where he was last seen" check moved to tests/test_hunters_w130_d.gd, the corner scenario built for it. Here the hero runs straight down the street
	# away from hunters behind him on the same line, so the last-seen spot and the hero lie in one direction from them (0 to 5 degrees apart) and a lost phase gave no sample
	# at all in 4 of 13 local runs (CI shard 3, attempt 1: 6 samples). The street figures above stay printed.
	TestLib.check(L.spawns >= 10 and L.in_view.is_empty(), "[old fails] no hunter appeared in view (%d of %d: %s)" % [L.in_view.size(), L.spawns, L.in_view.slice(0, 4)])
	TestLib.check(L.stuck.is_empty(), "no hunter stood stuck (%s)" % [L.stuck.slice(0, 4)])
	await L.teardown()


func _run_for(secs: float) -> void:
	var t0 := L.t
	while L.t - t0 < secs:
		await _tick()


## One tick plus the search sampling: while nobody has seen him for 0.8 to 3 s, every aware hunter that steps compares its step with the way to the last-seen spot and the way to the hero
## (only where those two ways differ by more than 35 degrees, else the sample says nothing).
func _tick() -> void:
	await L.step()
	if _hold > 0.0:
		Game.heat = maxf(Game.heat, _hold)              # set-up (lib: the heat is the level under test): the hunt is measured, not the heat decay
	var hp := L.p.global_position
	if L.seers() > 0:
		_last_seen = hp
		_lost_at = L.t
		_prev.clear()
		return
	if not _last_seen.is_finite():
		return
	# w130-integrator: "lost" is the hunters' SHARED knowledge (Hunters.seen / lkp / lost_t), not this test's own line-of-sight count: a hunter within SENSE_R or the
	# helicopter's eye (level 3+) keeps the hero known, and then going at him is right. Measured against our own count, those phases read as "lost but heading for the hero"
	# (the check passed or failed by whether the helicopter had a line: cos to last-seen 0.21-0.82 with and without the integrator's change).
	var hk := Hunters.current
	var lkp: Vector3 = hk.lkp if hk != null else Vector3.INF
	var lost := hk.lost_t if hk != null and not hk.seen else -1.0
	for e in L.em.list:
		if not e.active or e.dead or not e.aware:
			continue
		var cur := Vector2(e.global_position.x, e.global_position.z)
		if _prev.has(e) and lkp.is_finite() and lost > 0.8 and lost < 3.0:
			var stp: Vector2 = cur - (_prev[e] as Vector2)
			var a := Vector2(lkp.x, lkp.z) - cur
			var b := Vector2(hp.x, hp.z) - cur
			if stp.length() > 0.02 and a.length() > 4.0 and b.length() > 4.0 and absf(a.angle_to(b)) > deg_to_rad(25.0):
				to_lkp += stp.normalized().dot(a.normalized())
				to_hero += stp.normalized().dot(b.normalized())
				samples += 1
		_prev[e] = cur


## One hunter down a side street sees the hero at a crossing; the hero runs round the corner with the left thumb and on along the cross street. While the hunter has lost him it must
## head for the corner where it last saw him (sampled in _tick); then it must find him again. The street's other responses are held off for this part (set-up) so the one hunter is measured.
func _lose_and_regain() -> void:
	var em := L.em
	for c: Vector3 in [Vector3(-30.0, 0.0, 4.0), Vector3(200.0, 0.0, -120.0), Vector3(-220.0, 0.0, 200.0)]:
		var rx := roundi((c.x + Game.HALF) / CityLayout.PITCH)
		var rz := roundi((c.z + Game.HALF) / CityLayout.PITCH)
		var j := Vector3(CityLayout.road_center(rx), 0.0, CityLayout.road_center(rz))
		await L.place(j, PI * 0.5)                        # facing -x: forward runs along the cross street
		Game.heat = 1.9
		_hold = 1.9
		em._spawn_t = 1.0e9
		if Wanted.current != null:
			Wanted.current._dispatch_t = 1.0e9
		var hunter := em.spawn(&"operative", j + Vector3(0.0, 0.0, 30.0), true, true)
		L.forget_spawns()
		if hunter == null:
			continue
		_last_seen = Vector3.INF
		_prev.clear()
		var s0 := samples
		var saw := false
		for i in 600:
			await _tick()
			if L.seers() > 0:
				saw = true
				break
		if not saw:
			em.release(hunter)
			continue
		L.fg.stick(Vector2(0.0, -1.0))
		await _run_for(6.0)
		L.fg.stick(Vector2.ZERO)
		var t0 := L.t
		var again := false
		while L.t - t0 < FIND_S:
			await _tick()
			if L.seers() > 0:
				again = true
				break
		print("lose/regain at ", j, ": samples ", samples - s0, " found again ", again, " after ", snappedf(L.t - t0, 0.1))
		em._spawn_t = 0.0
		if Wanted.current != null:
			Wanted.current._dispatch_t = 1.0
		if samples - s0 >= 4:
			TestLib.check(again, "a lost hunter finds the hero again within %.0f s (%.1f s)" % [FIND_S, L.t - t0])
			_hold = 0.0
			regain_checked = true
			return
	_hold = 0.0
