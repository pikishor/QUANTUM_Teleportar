extends RefCounted
## WAVE 144 AUDIO CAPTURE (score_w143 gap 2: "audio not heard (dummy driver), so Audio is scored from tests only"). The real main scene as a phone (844x390). The Dummy audio driver
## still MIXES (AudioServer runs its buses; tests/test_w144_audio_capture.gd reads them), so the loudness of each blast is RECORDED off the buses, not inferred from the code:
## music, ambience and the radio are muted at their buses, then each event goes off 18 m in front of the hero through the real game path (BlastTable.apply, the same call a weapon makes)
## and, for EVENT_SEC seconds of real time, the test samples every frame:
##   peak    the highest peak of the SFX bus and of the Master bus (dB, AudioServer.get_bus_peak_volume_*_db)
##   energy  the sum over the window of (linear SFX peak)^2 x seconds: how much sound the event made (a long rolling blast scores more than a short pop at the same peak)
## Each event runs REPEATS times (averaged: the size files have random variants) and each run is preceded by silence on the SFX bus (the last one rang out). One row per event is printed (and saved to C_AUDIO_LOG when set) for a scorer.
##   AC1 every event is heard: SFX peak above -40 dB
##   AC2 [old fails] a HUGE blast (quantum bomb, aircraft bomb) measures LOUDER than a frag grenade: peak at least HUGE_DB_OVER dB over it AND energy at least HUGE_ENERGY_X times it
##   AC3 the order holds by energy: a grenade and a tank shell (r 9 / 10.5, close in size: their order is left to chance) are each under the biggest bomb
##   AC4 the Master bus is not clipping (peak at or under 0.5 dBFS: the limiter holds)
## Fail-first, recorded: on origin/main (w143) the aircraft bomb (r 18) measured only +0.8 to +2.0 dB over a frag grenade (r 9) on the SFX bus with x1.98 its energy (AC2 fails): the size
## voices are positional (a 3D voice tops out at max_db and rolls off with distance like a pistol) and the w143 shock wave is the same explosion_small thump a grenade gets. w144
## (scripts/audio/weapon_audio.gd huge_gain_db) adds a flat, deep body to every blast of 15 m or more: about +4 dB and x4 energy over a grenade. Numbers in docs/sprint/progress/w144-prove-play.md.
## Note: the SFX bus compressor holds the loudest peaks near -10 dB, so the energy (how long and how much it roars) separates a huge blast from a grenade more than the peak does.
## Run: tools/test.sh tests/test_w144_audio_capture.gd

const TIMEOUT_SECONDS := 240
const Audit := preload("res://tests/touch_audit_lib.gd")
const EVENTS: Array[StringName] = [&"gr_frag", &"ord_tank_he", &"ord_bomb_dumb", &"ord_air_qbomb"]
const EVENT_SEC := 2.2
const REPEATS := 3
const HUGE_DB_OVER := 3.0
const HUGE_ENERGY_X := 3.0                 ## w144 checker: was 2.0. The old code measured x1.98 to x2.46 for the aircraft bomb (and +0.8 to +2.9 dB: one old run missed the 3 dB bar by 0.1), the new code x3.6 to x4.9, so 3.0 sits between them and AC2 fails on the old code on energy every run, not by luck of the peak
var A: Audit


func run(h: Node) -> void:
	A = Audit.new()
	var ok := await A.boot(h, "w144ac")
	TestLib.check(ok, "the phone scene boots")
	if not ok:
		await A.shutdown()
		return
	var p := Game.player as Player
	TestMode.god = true
	p.max_hp = 1.0e6
	p.hp = 1.0e6
	Game.state = &"play"
	(Game.enemies as EnemyManager).clear()
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
	if AlienWorld.instance != null:
		AlienWorld.instance.ambient_enabled = false
	AirArms.ensure_blast(&"ord_air_qbomb")
	Sfx.muted = false
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	var master := AudioServer.get_bus_index(&"Master")
	var muted_buses: Array[int] = []
	for nm: StringName in [&"Music", &"Ambient", &"Voice"]:
		var i := AudioServer.get_bus_index(nm)
		if i >= 0 and not AudioServer.is_bus_mute(i):
			AudioServer.set_bus_mute(i, true)
			muted_buses.append(i)
	TestLib.check(sfx_bus >= 0 and master >= 0, "the SFX and Master buses exist")
	await A.frames(4)
	var fwd := -Game.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var spot := p.global_position + fwd * 18.0
	spot.y = BlastFx.ground_y(spot + Vector3(0.0, 3.0, 0.0))
	var rec := {}
	var log_rows: Array[String] = []
	for id: StringName in EVENTS:
		var r := {}
		for k in REPEATS:                                 # each event REPEATS times, averaged: the size files have random variants and a pitch jitter
			await _quiet(sfx_bus)
			var one := await _record(id, spot, sfx_bus, master, p)
			if r.is_empty():
				r = one
			else:
				for key: String in ["sfx_db", "master_db", "energy"]:
					r[key] = float(r[key]) + float(one[key])
				r["n"] = int(r["n"]) + int(one["n"])
				r["sec"] = float(r["sec"]) + float(one["sec"])
		for key: String in ["sfx_db", "master_db", "energy"]:
			r[key] = float(r[key]) / float(REPEATS)
		rec[id] = r
		var row := "audio %-14s r %5.1f  SFX peak %6.1f dB  Master peak %6.1f dB  energy %.3f  (%d samples, %.1f s)" % [id, float(r["radius"]), float(r["sfx_db"]), float(r["master_db"]), float(r["energy"]), int(r["n"]), float(r["sec"])]
		log_rows.append(row)
		print("  w144 ", row)
		TestLib.check(float(r["sfx_db"]) > -40.0, "AC1 %s is heard on the SFX bus (%.1f dB)" % [id, float(r["sfx_db"])])
		TestLib.check(float(r["master_db"]) <= 0.5, "AC4 %s does not clip the Master bus (%.1f dB)" % [id, float(r["master_db"])])
	var g: Dictionary = rec[&"gr_frag"]
	for big: StringName in [&"ord_bomb_dumb", &"ord_air_qbomb"]:
		var b: Dictionary = rec[big]
		var over := float(b["sfx_db"]) - float(g["sfx_db"])
		var ex := float(b["energy"]) / maxf(float(g["energy"]), 1e-6)
		TestLib.check(over >= HUGE_DB_OVER and ex >= HUGE_ENERGY_X, "AC2 [old fails] the %s (r %.1f) measures louder than a frag grenade (r %.1f): peak +%.1f dB (want %.1f), energy x%.2f (want %.1f)" % [big, float(b["radius"]), float(g["radius"]), over, HUGE_DB_OVER, ex, HUGE_ENERGY_X])
	var e_g := float(g["energy"])
	var e_t := float((rec[&"ord_tank_he"] as Dictionary)["energy"])
	var e_b := maxf(float((rec[&"ord_bomb_dumb"] as Dictionary)["energy"]), float((rec[&"ord_air_qbomb"] as Dictionary)["energy"]))
	TestLib.check(e_g < e_b and e_t < e_b, "AC3 the order holds by energy: grenade %.3f and tank shell %.3f are each under the biggest bomb %.3f" % [e_g, e_t, e_b])
	var path := OS.get_environment("C_AUDIO_LOG")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			for s in log_rows:
				f.store_line(s)
			f.close()
	for i in muted_buses:
		AudioServer.set_bus_mute(i, false)
	await A.shutdown()


## Wait (up to 4 s of real time) until the SFX bus is silent, so each event is measured on its own.
func _quiet(bus: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		await A.frames(1)
		var bb := AudioServer.get_bus_index(&"Blast")       # w145: the BLAST bus has rung out too
		var bq := bb < 0 or maxf(AudioServer.get_bus_peak_volume_left_db(bb, 0), AudioServer.get_bus_peak_volume_right_db(bb, 0)) < -60.0
		if bq and maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0), AudioServer.get_bus_peak_volume_right_db(bus, 0)) < -60.0:
			return


func _record(id: StringName, spot: Vector3, sfx_bus: int, master: int, p: Player) -> Dictionary:
	var e := BlastTable.entry(id)
	var radius := float(e.get("radius", 0.0)) * BlastTable.radius_amp(e)
	(BlastOps.shared(A.tree) as BlastOps).reset()
	BlastTable.apply(id, spot, p, {"by_hero": true})
	var sfx_db := -200.0
	var master_db := -200.0
	var energy := 0.0
	var n := 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while float(Time.get_ticks_usec() - t0) / 1.0e6 < EVENT_SEC:
		await A.frames(1)
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1.0e6
		last = now
		var s := maxf(AudioServer.get_bus_peak_volume_left_db(sfx_bus, 0), AudioServer.get_bus_peak_volume_right_db(sfx_bus, 0))
		# w145: the body of a huge blast plays on the BLAST bus now (scripts/audio/weapon_audio.gd: straight to Master, past the SFX compressor), so the effects reading is the
		# louder of the two effect buses. Same bars as before (HUGE_DB_OVER, HUGE_ENERGY_X); without this the test heard a bomb without its body.
		var blast_bus := AudioServer.get_bus_index(&"Blast")
		if blast_bus >= 0:
			s = maxf(s, maxf(AudioServer.get_bus_peak_volume_left_db(blast_bus, 0), AudioServer.get_bus_peak_volume_right_db(blast_bus, 0)))
		var m := maxf(AudioServer.get_bus_peak_volume_left_db(master, 0), AudioServer.get_bus_peak_volume_right_db(master, 0))
		sfx_db = maxf(sfx_db, s)
		master_db = maxf(master_db, m)
		var lin := db_to_linear(s)
		energy += lin * lin * dt
		n += 1
	Game.heat = 0.0
	return {"radius": radius, "sfx_db": sfx_db, "master_db": master_db, "energy": energy, "n": n, "sec": float(Time.get_ticks_usec() - t0) / 1.0e6}
