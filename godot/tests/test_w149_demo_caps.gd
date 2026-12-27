extends RefCounted
## w149-freedom: THE CAPABILITIES PAGE of the demo, by REAL FINGERS on an 844x390 phone (tests/touch_audit_lib.gd): every setting changes the live game, unlimited covers everything (throwables,
## charges, snake energy and BLAST charges, gadgets, verbs, ultimates, PULSE and WARP, the guns of a car, a tank and a helicopter, the boost tank), the new pages POWERS, SONGS and PLACES work entry
## by entry, a loadout is saved and comes back, and QUIT DEMO leaves the normal game and the real save as they were.
## Fail first: W149D_OLD=1 (no page, no unlimited beyond the magazines). Run: tools/test.sh tests/test_w149_demo_caps.gd
const TIMEOUT_SECONDS := 140.0
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit
var p: Player
var dp: DemoPanel
var prog: Progress


func _ck(ok: bool, text: String) -> bool:
	TestLib.check(ok, text)
	return ok


## A finger on the cell whose text starts with `name`: the right half (+1) or the left one (-1); the page is dragged there by a finger first when the cell is out of sight.
func _press(name: String, dir := 1) -> bool:
	dp.layout()
	for it in dp.items:
		if it.get("head", false) or not String(it.get("name", it["label"])).begins_with(name):
			continue
		var r: Rect2 = it["rect"]
		for k in 20:
			var y := r.get_center().y - dp.scroll + dp._top()
			var vp := a.vp()
			if y > dp._top() + 4.0 and y < vp.y - 6.0:
				break
			var from := Vector2(vp.x * 0.5, (dp._top() + vp.y) * 0.5)
			var dy := clampf(y - from.y, -90.0, 90.0)
			await a.drag(from, from - Vector2(0.0, dy), 4)
			await a.frames(2)
		var pt := Vector2(r.get_center().x + float(dir) * r.size.x * 0.3, r.get_center().y - dp.scroll + dp._top())
		await a.tap(pt)
		await a.frames(2)
		return true
	_ck(false, "the page has %s" % name)
	return false


func _open(tab: String) -> void:
	if not dp.is_open:
		await a.tap(dp.entry_rect().get_center())
		await a.frames(3)
	await a.tap(dp._tab_rects()[DemoPanel.TABS.find(tab)].get_center())
	await a.frames(3)


func _close() -> void:
	await a.tap(dp._close_rect().get_center())
	await a.frames(3)


func run(h: Node) -> void:
	a = Audit.new()
	a.quiet = true
	if not _ck(await a.boot(h, "w149caps"), "main.tscn boots as a phone"):
		return
	prog = Game.progress as Progress
	var real := "user://test_w149_caps_%d.cfg" % OS.get_process_id()
	prog.path = real
	prog.new_campaign()
	prog.credits = 777
	prog.save_file()
	var md5 := FileAccess.get_md5(real)
	Game.state = &"menu"
	await a.frames(3)
	_ck(DemoMode.enter(), "the demo starts")
	await a.frames(20)
	p = Game.player as Player
	dp = h.get_tree().get_first_node_in_group(&"demo_panel") as DemoPanel
	if not _ck(DemoPanel.TABS.has("CAPABILITIES"), "the demo has a CAPABILITIES page [old fails]"):
		DemoMode.quit()
		await a.shutdown()
		return
	await _page()
	await _unlimited()
	await _pages()
	await _loadout()
	# w149 checker: leaving the demo must not compile scripts again in the running game (OutskirtsSites.reload() was Godot's Script.reload(): its tables were empty after it, and the vegetation
	# thread got hundreds of "Nonexistent function 'carve'")
	OutskirtsSites.ensure()
	var sites := OutskirtsSites.list
	DemoMode.quit()
	_ck(not sites.is_empty() and is_same(sites, OutskirtsSites.list), "QUIT DEMO keeps the site tables of the running game (%d sites)" % OutskirtsSites.list.size())
	await a.frames(5)
	_ck(not DemoCaps.live and HeroPower.f("jump") == HeroPower.f("jump", Difficulty.current) and not TestMode.no_heat and not SnakePower.unlimited() and Sfx.demo_track == &"", "QUIT DEMO: the normal game again")
	_ck(FileAccess.get_md5(real) == md5, "the real save is byte for byte untouched")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(real))
	prog.path = Progress.DEFAULT_PATH
	await a.shutdown()


## Phone, tablet and square screens: the tabs leave a third of the height to the page (a square one: two rows of cells), stay finger sized, in the screen and off CLOSE.
func _shapes() -> void:
	var root := dp.get_tree().root
	var keep := root.size
	var bad: PackedStringArray = []
	for v: Vector2i in [Vector2i(844, 390), Vector2i(1024, 768), Vector2i(960, 720), Vector2i(1000, 1000)]:
		root.size = v
		await a.frames(3)
		var vp := dp._vp()
		var left_h := (vp.y - dp._top()) / vp.y
		for t in dp._tab_rects():
			if t.size.x < 63.9 * dp._s() or t.size.y < 63.9 * dp._s():
				bad.append("%s small tab" % v)
				break
			if t.intersects(dp._close_rect()) or t.end.x > vp.x or t.end.y > dp._top():
				bad.append("%s tab out of place" % v)
				break
		if left_h < (0.33 if vp.x > vp.y * 1.2 else 0.18):
			bad.append("%s page %.0f%%" % [v, left_h * 100.0])
	root.size = keep
	await a.frames(3)
	_ck(bad.is_empty(), "the tabs leave room for the page on every screen shape (%s)" % ", ".join(bad))


func _page() -> void:
	await _open("CAPABILITIES")
	await _shapes()
	var small := 0
	var s := dp._s()
	for r in dp.hit_rects():
		if r.size.y < 63.9 * s or r.size.x < 63.9 * s:
			small += 1
	_ck(small == 0, "every cell is finger sized (%d too small)" % small)
	await a.frames(3)
	var m0 := dp.measured
	await a.frames(10)
	_ck(dp.measured == m0, "a menu that stands still measures no text again (%d in 10 frames) [W149FIT_OLD=1 fails]" % (dp.measured - m0))
	await _press("GOD MODE")
	_ck(not TestMode.god, "GOD MODE switches off by finger")
	await _press("GOD MODE")
	var j0 := HeroPower.f("jump")
	await _press("JUMP")
	_ck(HeroPower.f("jump") > j0 * 1.4, "JUMP: %.2f -> %.2f" % [j0, HeroPower.f("jump")])
	await _press("JUMP", -1)
	_ck(is_equal_approx(HeroPower.f("jump"), j0), "the left half steps back")
	var d0 := HeroPower.f("dmg")
	await _press("DAMAGE")
	_ck(is_equal_approx(HeroPower.f("dmg"), d0 * 2.0), "DAMAGE x2")
	await _press("SPEED")
	_ck(DemoCaps.speed_k() == 1.5, "SPEED x1.5")
	await _press("BLAST SIZE")
	_ck(DemoCaps.blast_k() == 1.5, "BLAST SIZE x1.5")
	BlastTable.explode(p.global_position + Vector3(0.0, 0.0, 80.0), 4.0, {"source": p, "enemy_dmg": 0.0, "car_dmg": 0.0, "player_dmg": 0.0, "quiet": true})
	_ck(is_equal_approx(float(BlastTable.last["radius"]), 6.0), "a blast of 4 m of the hero reaches 6 m (%.1f)" % float(BlastTable.last["radius"]))
	var t0 := SnakeSpecies.current()
	await _press("TYPE")
	_ck(SnakeSpecies.current() != t0, "the snake type changes (%s)" % SnakeSpecies.current())
	var w0 := p.weapon.current
	await _press("WEAPON")
	_ck(p.weapon.current != w0, "WEAPON steps to the next gun (%s)" % p.weapon.current)
	await _press("WEAPON", -1)
	_ck(p.weapon.current == w0, "and back")
	var slots := Attachments.slots_for_weapon(w0)
	if _ck(not slots.is_empty(), "%s takes parts" % w0):
		var part0 := Attachments.part_in(w0, slots[0])
		await _press(Attachments.slot_label(slots[0]))
		_ck(Attachments.part_in(w0, slots[0]) != part0, "a part is fitted by finger (%s)" % Attachments.part_in(w0, slots[0]))
	await _press("HEAT")
	Game.heat = 3.0
	_ck(Game.heat == 0.0 and DemoCaps.heat == -1, "HEAT off")
	await _press("HEAT")
	await _press("HEAT")
	_ck(DemoCaps.heat == 2 and Game.heat == 2.0, "HEAT stays at 2")
	await _press("HEAT", -1)
	await _press("HEAT", -1)
	await _press("HEAT", -1)
	var hp0 := Difficulty.mult("hp")
	await _press("ENEMIES")
	_ck(is_equal_approx(Difficulty.mult("hp"), hp0 * 2.0), "ENEMIES x2")
	var amb := (Game.world as City).ambient
	var s0: Dictionary = amb.call(&"stats")
	var t_full := int(s0["traffic"])
	var c_full := int(s0["crowd"])
	await _press("TRAFFIC")
	var s1: Dictionary = amb.call(&"stats")
	_ck(int(s1["traffic"]) == 0 and int(s1["near_cars"]) == 0 and int(s1["road_cars"]) == 0 and int(s1["crowd"]) == c_full, "TRAFFIC wraps to 0%% (%d -> %d, near %d, road %d)" % [t_full, int(s1["traffic"]), int(s1["near_cars"]), int(s1["road_cars"])])
	await _press("PEOPLE")
	s1 = amb.call(&"stats")
	_ck(int(s1["crowd"]) == 0, "PEOPLE 0%% (%d -> %d)" % [c_full, int(s1["crowd"])])
	await _press("TRAFFIC", -1)
	await _press("PEOPLE", -1)
	s1 = amb.call(&"stats")
	_ck(int(s1["traffic"]) == t_full and int(s1["crowd"]) == c_full, "back at 100%%: never more than the tier allows")
	await _press("TIME")
	_ck(DayNight.current.frozen and absf(DayNight.hour_now() - 6.0) < 0.05, "TIME stands at dawn (%.1f)" % DayNight.hour_now())
	await _press("WEATHER")
	await _press("WEATHER")
	_ck(DemoCaps.weather == "OVERCAST", "WEATHER %s" % DemoCaps.weather)
	await _press("START SETTINGS")
	_ck(DemoCaps.damage == 1.0 and DemoCaps.heat == -2 and DemoCaps.hour < 0.0 and not DayNight.current.frozen and DemoCaps.energy, "START SETTINGS puts it all back")
	await _close()


func _unlimited() -> void:
	# throwables, one after the other
	var thrown := 0
	for k in 12:
		if p.throwables.live_count() >= 5:
			p.throwables.clear()
		if p.throwables.throw(&"emp"):
			thrown += 1
		await a.pframes(10)
	_ck(thrown == 12, "twelve grenades without an empty pouch (%d)" % thrown)
	p.throwables.clear()
	# the snakes
	var sb := SnakeBlasts.instance
	var casts := 0
	for k in 8:
		if sb.throw():
			casts += 1
		await a.pframes(4)
	_ck(casts == 8 and sb.charges == SnakeBlasts.CHARGES, "eight snake blasts in a row, the charges stay full (%d)" % casts)
	_ck(SnakePower.unlimited() and SnakePower.cost(30.0) == 0.0 and p.snake.energy >= SnakePower.max_energy(), "snake energy is unlimited")
	# gadgets, verbs, ultimates, pulse
	p.gadgets.use(&"scanner")
	await a.pframes(3)
	_ck(p.gadgets.cooldown(&"scanner") == 0.0, "a gadget is ready again at once")
	var ops := BlastOps.shared(p.get_tree())
	var ults := BlastTable.ids_in(&"ultimate")
	_ck(ops.unlocked(ults[ults.size() - 1]), "every ultimate is open")
	ops.cast(ults[0], p)
	await a.pframes(3)
	_ck(ops.ult_cooldown(ults[0]) <= 0.5, "an ultimate is ready again (%.1f s)" % ops.ult_cooldown(ults[0]))
	p.pulse.cast()
	await a.pframes(3)
	_ck(p.pulse.cool <= 0.25, "PULSE is ready again (%.2f s)" % p.pulse.cool)
	# the guns of a car, a tank, a helicopter
	var vm := Game.vehicles as VehicleManager
	for kind: StringName in [&"sport", &"tank", &"heli"]:
		var st := DemoMode.spawn_any(kind)
		var v: Vehicle = null
		for k: Vehicle in vm.list:
			if is_instance_valid(k) and k.has_meta(&"demo_v"):
				v = k
		if not _ck(v != null and v.weapons != null, "%s stands beside him (%s)" % [kind, st]):
			continue
		vm.enter(v)
		await a.pframes(3)
		v.weapons.ammo = 0
		v.weapons.locked = true
		v.weapons.heat = 1.0
		v.nitro = 0.0
		if v.weapons.arms != null:
			for k: Variant in v.weapons.arms.ammo.keys():
				v.weapons.arms.ammo[k] = 0
		if v.weapons.tarms != null:
			for k: Variant in v.weapons.tarms.ammo.keys():
				v.weapons.tarms.ammo[k] = 0
		await a.pframes(3)
		var full := v.weapons.ammo > 0 and not v.weapons.locked and v.nitro > 0.9
		for arms: Variant in [v.weapons.arms, v.weapons.tarms]:
			if arms != null:
				for k: Variant in arms.ammo.keys():
					full = full and int(arms.ammo[k]) > 0
		_ck(full, "%s: every gun, rocket and flare is full again, the barrel is cold, the boost tank is full" % kind)
		vm.exit_vehicle()
		await a.pframes(3)


func _pages() -> void:
	var bad: PackedStringArray = []
	var n := 0
	for g: Dictionary in DemoMode.catalog():
		if not g["kind"] in [&"power", &"song", &"place"]:
			continue
		for it: Dictionary in g["items"]:
			n += 1
			Game.state = &"play"
			var war := SnakeWar.of(p)
			var c0 := war.casts
			var st := DemoMode.launch(g["kind"], it["id"])
			if str(it["id"]).begins_with("snake:"):
				await a.until(func() -> bool: return war.casts > c0, 70)
			await a.pframes(4)
			var ok := st != ""
			match StringName(str(it["id"]).get_slice(":", 0)):
				&"track": ok = ok and Sfx.music_track == StringName(str(it["id"]).get_slice(":", 1))
				&"radio": ok = ok and is_instance_valid(p.vehicle) and String((Game.vehicles as VehicleManager).radio.segment.get("name", "")) == String(it["label"])
				&"snake": ok = ok and war.casts > c0
				&"warp": ok = ok and p.pulse.warps > 0
				&"row": ok = ok and Sfx.district_at(p.global_position) == int(str(it["id"]).get_slice(":", 1))
			if not ok:
				bad.append("%s: %s" % [it["id"], st])
	_ck(bad.is_empty(), "every power, song and place works (%d entries; dead: %s)" % [n, ", ".join(bad)])


func _loadout() -> void:
	if is_instance_valid(p.vehicle):
		(Game.vehicles as VehicleManager).exit_vehicle()
	DemoMode._prepare(true, true)
	Game.state = &"play"
	await a.frames(20)
	SnakeBlasts.instance.select(&"sp_void")
	DemoMode.equip_weapon(&"scatter" if WeaponDefs.DEFS.has(&"scatter") else &"carbine")
	var w := p.weapon.current
	await _open("CAPABILITIES")
	await _press("JUMP")
	var j := DemoCaps.jump
	await _press("SAVE 2")
	await _press("START SETTINGS")
	SnakeBlasts.instance.select(&"sp_fire")
	DemoMode.equip_weapon(&"carbine")
	await _press("LOAD 2")
	_ck(p.weapon.current == w and SnakeSpecies.current() == &"sp_void" and DemoCaps.jump == j, "a loadout comes back: %s, %s, jump x%.1f" % [p.weapon.current, SnakeSpecies.current(), DemoCaps.jump])
	await _close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DemoCaps.FILE))
