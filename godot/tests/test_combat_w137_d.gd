extends RefCounted
## WAVE 137 (w137-combat, checker): row 13 made aliens and roster foes LOSE the hero (hero_pos() is not finite while a FLASH / PHASE SHROUD holds). Every mechanic of every species
## must survive that at any moment of its attack: no position, heading or aim may turn into NaN / INF (a foe blinded in the middle of a burst, a leap or a steer would vanish from the
## world or throw script errors every frame). Each species fights the hero, is blinded again and again at shifting moments, and must stay a finite, living body.
## Run: tools/test.sh tests/test_combat_w137_d.gd
const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const ARENA := Vector3(-1500.0, 0.0, -900.0)
const BATCH := 8

var a: Audit
var p: Player
var aw: AlienWorld


func run(h: Node) -> void:
	Sfx.muted = true
	a = Audit.new()
	TestLib.check(await a.boot(h, "w137cd"), "the main scene boots as a phone")
	p = Game.player as Player
	var city := Game.world as City
	aw = city.aliens as AlienWorld if city != null else null
	TestLib.check(p != null and aw != null and aw.enabled, "the real city has its alien world")
	if p == null or aw == null:
		await a.shutdown()
		return
	p.max_hp = 1.0e9
	p.hp = p.max_hp
	if Encounters.current != null:
		Encounters.current.enabled = false
	var hunt0 := Hunters.on
	Hunters.on = false
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
	(Game.enemies as EnemyManager).clear()
	aw.ambient_enabled = false
	var gy := TerrainHeight.height_at(ARENA.x, ARENA.z)
	p.teleport_to(Vector3(ARENA.x, gy + 0.2, ARENA.z))
	await a.pframes(30)
	var ids: Array = AlienSpecies.ids().duplicate()
	for rid in RosterSpecies.IDS:
		if not ids.has(rid):
			ids.append(rid)
	var bad := {}
	var tried := 0
	var blinds := 0
	var i := 0
	while i < ids.size():
		aw.clear_all()
		var batch: Array[AlienCreature] = []
		for k in BATCH:
			if i + k >= ids.size():
				break
			var id: StringName = ids[i + k]
			if AlienSpecies.family_of(id) == AlienSpecies.BOSS:
				continue                                      # bosses are not fooled (lose_target returns at once)
			var ang := TAU * float(k) / float(BATCH)
			var at := p.global_position + Vector3(cos(ang), 0.0, sin(ang)) * (6.0 + 2.0 * float(k % 3))
			at.y = TerrainHeight.height_at(at.x, at.z)
			var c := aw.spawn_one(id, at, &"", true)
			if c != null:
				batch.append(c)
				tried += 1
		i += BATCH
		var f := 0
		var total := int(5.0 * Engine.physics_ticks_per_second)
		while f < total:
			await a.pframes(1)
			f += 1
			p.hp = p.max_hp
			for n in batch.size():
				var c := batch[n]
				if not is_instance_valid(c):
					continue
				if f > 40 and (f + n * 7) % 23 == 0:          # blinded at a moment that shifts through each attack's phases
					c.lose_target(2.5 if blinds % 4 == 3 else 0.25)       # short blinks and long blinds
					blinds += 1
				if not (c.global_position.is_finite() and is_finite(c.heading) and c.global_transform.basis.x.is_finite()):
					bad[c.id] = "pos %s heading %s state %s" % [str(c.global_position), str(c.heading), str(c.state)]
		for pr in aw._proj:
			if bool(pr.get("on", false)) and not ((pr["pos"] as Vector3).is_finite() and (pr["vel"] as Vector3).is_finite()):
				bad[&"shot"] = "a projectile of batch %d is not finite (%s, %s)" % [i / BATCH, str(pr["pos"]), str(pr["vel"])]
				pr["on"] = false
		for c in batch:
			if is_instance_valid(c) and c.get(&"_aim") is Vector3 and not c.blinded() and not (c.get(&"_aim") as Vector3).is_finite():
				bad[c.id] = "aim %s state %s" % [str(c.get(&"_aim")), str(c.state)]
	TestLib.check(tried >= 10 and blinds > 100, "every alien and roster species fought and was blinded mid-fight (%d species, %d blinds)" % [tried, blinds])
	TestLib.check(bad.is_empty(), "row 13: a foe that loses the hero mid-attack stays a finite body (bad: %s)" % str(bad))
	TestLib.check(p.global_position.is_finite(), "the hero stays finite too (%s)" % str(p.global_position))
	aw.clear_all()
	Hunters.on = hunt0
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = true
	await a.shutdown()
