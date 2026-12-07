extends RefCounted
## OWNER ROUND 9 items 3-4 (wave 134, w134-weapons): "more damage in the guns" and four sci-fi energy weapons. Real main scene as a phone (touch forced, 844x390, reward cards and hints on),
## REAL finger events only (InputEventScreenTouch / InputEventScreenDrag through Input.parse_input_event in window coordinates; tests/touch_audit_lib.gd): never a mouse, never a press function.
##   damage table: the carbine round is 17.5 (was 14), no hitscan gun under 0.85 of the carbine's sustained dps (the weak ones were 0.63-0.71), every class drops a trooper faster than before,
##                 the bosses keep 14-52 s of carbine fire (they gained 10 % health), the four new weapons are in the table and the band
##   demo:   a finger on DEMO, WEAPONS, and on each new weapon's entry equips it (the armoury is how a phone player picks them)
##   world:  each has a crate on a city sidewalk (WeaponLadder.CRATES)
##   SOLAR BOLTCASTER: a finger held on FIRE fires bolts, the heat bar climbs, it OVERHEATS and VENTS (no shot while venting, the touch HUD says VENTING), then fires again
##   HEXCHARGE PISTOL: a quick tap fires a light bolt (the shield of a shield trooper stops it); a held finger charges, the release breaks the shield and wounds him, and hits a heavy harder
##   EMBERFANG BLADE:  a tap with a trooper 6 m ahead LUNGES to him (the hero moves) and the strike drops him
##   ZENITH LONGBEAM: a held finger charges, the release pierces four troopers in a line and stops before the fifth
## W134W_OLD=1 runs the tree as it was (no new weapons, the old damage): the checks fail. Run: tools/test.sh tests/test_energy_weapons_w134.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const NEW: Array[StringName] = [&"w_solar", &"w_hex", &"w_fang", &"w_zenith"]

var a: Audit
var host: Node
var p: Player
var em: EnemyManager
var dp: DemoPanel


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	_table()
	a = Audit.new()
	TestLib.check(await a.boot(h, "w134"), "the main scene boots as a phone")
	p = Game.player as Player
	em = Game.enemies as EnemyManager
	if p == null or em == null:
		await a.shutdown()
		return
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	em.clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	var hunt0 := Hunters.on
	Hunters.on = false                                      # no night hunter leaps into the firing line (the range is the street, not a fight)
	var heat0 := TestMode.no_heat
	TestMode.no_heat = true                                 # and no police car parks in it (the shots raise the wanted level)
	start = p.global_position
	await _demo()
	await _solar()
	await _hex()
	await _fang()
	await _zenith()
	Hunters.on = hunt0
	TestMode.no_heat = heat0
	await a.shutdown()


# ------------------------------------------------------------------------------------------------------------------------------ the damage table

func _table() -> void:
	var M := BalanceModel
	TestLib.check(is_equal_approx(float(WeaponDefs.def(&"carbine")["damage"]), 17.5 * WeaponPowerW134.AMP), "the carbine round hits for 17.5 (was 14): %.1f" % float(WeaponDefs.def(&"carbine")["damage"]))
	var base := M.weapon_dps(&"carbine")
	var weak: Array[String] = []
	for id: StringName in WeaponDefs.IDS:
		var d := WeaponDefs.def(id)
		if String(d["kind"]) == "hit" and not d.has("bid") and M.weapon_dps(id) / base < 0.85:
			weak.append("%s %.2f" % [id, M.weapon_dps(id) / base])
	TestLib.check(weak.is_empty(), "no hitscan gun is under 0.85 of the carbine's sustained dps (%s)" % str(weak.slice(0, 6)))
	# the trooper (80 hp) time-to-kill of every class, median, against the numbers before wave 134 (tools: tests/dev_w134_ttk.gd)
	var before := {&"pistol": 2.40, &"smg": 2.10, &"rifle": 1.97, &"shotgun": 1.88, &"sniper": 2.09, &"heavy": 1.91, &"melee": 1.88, &"quantum": 2.20, &"energy": 2.02, &"blast": 1.96}
	var slow: Array[String] = []
	for cls: StringName in before:
		var tt: Array = []
		for id: StringName in WeaponDefs.IDS:
			if WeaponDefs.CLASS_OF.get(id, &"") == cls:
				tt.append(M.ttk(id, 0, 1))
		tt.sort()
		var med := float(tt[tt.size() / 2]) if not tt.is_empty() else 99.0
		if med > float(before[cls]) * 0.9:
			slow.append("%s %.2f (was %.2f)" % [cls, med, before[cls]])
	TestLib.check(slow.is_empty(), "every class drops a trooper at least 10 %% faster than before (%s)" % str(slow))
	var bmin := 999.0
	var bmax := 0.0
	for ch in M.CHAPTERS:
		for b: Dictionary in M.bosses_at(ch):
			var t := float(M.boss_row(ch, 1, b["enemy"], b["hp_mult"])["ttk"])
			bmin = minf(bmin, t)
			bmax = maxf(bmax, t)
	TestLib.check(bmin >= M.BOSS_TTK_BAND.x and bmax <= M.BOSS_TTK_BAND.y and Difficulty.boss_hp(0) > 1.05, "bosses stay fair: %.0f-%.0f s of carbine fire on NORMAL, health x%.2f" % [bmin, bmax, Difficulty.boss_hp(0)])
	var missing: Array[String] = []
	for id in NEW:
		if not WeaponDefs.DEFS.has(id) or WeaponDefs.class_of(id) != &"energy" or not M.ACC.has(id):
			missing.append(String(id))
		elif M.weapon_dps(id) / base < M.WEAPON_BAND.x or M.weapon_dps(id) / base > M.WEAPON_BAND.y:
			missing.append("%s out of band" % id)
	TestLib.check(missing.is_empty(), "the four energy weapons are ENERGY weapons inside the balance band (%s)" % str(missing))
	TestLib.check(WeaponDefs.DEFS.has(&"w_zenith") and float(WeaponDefs.def(&"w_zenith")["damage"]) >= M.op_hp(0, 1, &"shield"), "the ZENITH's full beam drops an officer (shield trooper) in one hit")
	var crates := 0
	for c: Dictionary in WeaponLadder.CRATES:
		if NEW.has(StringName(c.get("weapon", &""))) and c.has("g"):
			crates += 1
	TestLib.check(crates == 4, "each new weapon has a crate on a city sidewalk (%d of 4)" % crates)


# ------------------------------------------------------------------------------------------------------------------------------ helpers

## The finger on FIRE and off it. The input buffer is flushed once a FRAME (several physics ticks can fit in one on a loaded machine), so each waits two whole frames.
func _down() -> void:
	a.finger_down(_fire_button())
	await a.frames(2)


func _up() -> void:
	a.finger_up()
	await a.frames(2)


func _fire_button() -> Vector2:
	var c := a.hud_button("fire")
	return a.centre_of(c) if not c.is_empty() else Vector2(-1.0, -1.0)


## A frozen enemy whose centre sits at `centre`, facing the hero.
func _foe(type: StringName, centre: Vector3) -> Drone:
	var d := em.spawn(type, centre - Vector3(0.0, 1.0, 0.0), false)
	if d == null:
		return null
	d.set_physics_process(false)
	await a.pframes(2)
	d.global_position += centre - d.center()
	var to := p.global_position - d.global_position
	d.set(&"yaw", atan2(-to.x, -to.z))
	await a.pframes(2)
	return d


var heading := Vector3.ZERO
var start := Vector3.ZERO


## The point `dist` metres ahead of the hero at chest height, along a heading with a clear line of fire (no wall, no parked car for 45 m).
func _ahead(dist: float) -> Vector3:
	return p.global_position + Vector3(0.0, 1.1, 0.0) + heading * dist


func _reset_hero() -> void:
	em.clear()
	Game.heat = 0.0
	p.global_position = start                               # every weapon is tried from the same open spot of the street (the lunge moved the hero)
	p.velocity = Vector3.ZERO
	p.weapon.fire_t = 0.0
	await a.pframes(4)
	var space := p.get_world_3d().direct_space_state
	heading = Vector3.ZERO
	for k in 24:
		var yaw := TAU * float(k) / 24.0
		var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var clear := true
		for hgt in [0.5, 1.1, 2.2, -1.0]:
			var a0 := p.global_position + Vector3(0.0, hgt, 0.0) - f * 4.0
			var a1 := p.global_position + Vector3(0.0, hgt, 0.0) + f * 45.0
			if hgt < 0.0:                                                     # the climbing line of the beam test
				a0 = p.global_position + Vector3(0.0, 2.0, 0.0) - f * 4.0
				a1 = p.global_position + Vector3(0.0, 9.0, 0.0) + f * 45.0
			var q := PhysicsRayQueryParameters3D.create(a0, a1, PlayerWeapon.MASK_SHOT)
			q.exclude = [p.get_rid()]
			if not space.intersect_ray(q).is_empty():
				clear = false
				break
		if clear:
			heading = f
			break
	if heading == Vector3.ZERO:
		heading = Vector3.FORWARD
	p.camera_rig.aim_at(_ahead(30.0))
	await a.pframes(6)


## Equips `id` through the demo armoury by finger (open, WEAPONS tab, the entry, close).
func _equip(id: StringName) -> bool:
	if dp == null:
		return false
	if not dp.is_open:
		await a.tap(dp.entry_rect().get_center())
	if not dp.is_open:
		return false
	var ti := DemoPanel.TABS.find("WEAPONS")
	if dp.page != ti:
		await a.tap((dp.call(&"_tab_rects") as Array)[ti].get_center())
	var it := _item(WeaponDefs.title(id))
	if it.is_empty():
		return false
	await _tap_item(it)
	await a.tap(dp.call(&"_close_rect").get_center())
	await a.frames(3)
	return p.weapon.current == id and not dp.is_open and Game.state == &"play"


func _item(label: String) -> Dictionary:
	dp.layout()
	for it in dp.items:
		if not it.get("head", false) and String(it["label"]) == label:
			return it
	return {}


func _tap_item(it: Dictionary) -> void:
	var r: Rect2 = it["rect"]
	var top := float(dp.call(&"_top"))
	var vis_h := dp._canvas.size.y - top - 20.0 if dp._canvas.size.y > 0.0 else 300.0
	var want := clampf(r.position.y - 10.0, 0.0, float(dp.call(&"_max_scroll")))
	var guard := 0
	while (r.position.y - dp.scroll < 0.0 or r.end.y - dp.scroll > vis_h) and guard < 40:
		guard += 1
		var step := clampf(dp.scroll - want, -vis_h * 0.6, vis_h * 0.6)
		if absf(step) < 20.0:
			step = 20.0 * signf(step) if step != 0.0 else -20.0
		var x := r.get_center().x
		var y0 := top + vis_h * 0.5 - step * 0.5
		await a.drag(Vector2(x, y0), Vector2(x, y0 + step))
	await a.tap(Vector2(r.get_center().x, r.get_center().y + top - dp.scroll))


# ------------------------------------------------------------------------------------------------------------------------------ the demo armoury

func _demo() -> void:
	Game.state = &"menu"
	await a.frames(2)
	TestLib.check(DemoMode.enter() and DemoMode.active, "demo mode is on")
	await a.frames(6)
	Game.state = &"play"
	await a.frames(4)
	var found := a.root.find_children("*", "DemoPanel", true, false)
	dp = found[0] as DemoPanel if not found.is_empty() else null
	TestMode.infinite_ammo = false
	var ok: Array[String] = []
	for id in NEW:
		if await _equip(id):
			ok.append(String(id))
	TestLib.check(ok.size() == 4, "a finger on each new weapon in the demo armoury equips it (%s)" % str(ok))
	p.hp = p.max_hp


# ------------------------------------------------------------------------------------------------------------------------------ SOLAR BOLTCASTER

func _solar() -> void:
	await _reset_hero()
	if not await _equip(&"w_solar"):
		TestLib.check(false, "SOLAR BOLTCASTER in hand")
		return
	await a.until(func() -> bool: return p.weapon.swap_t <= 0.0 and not p.weapon.is_reloading(), 120)
	var d := await _foe(&"operative", _ahead(12.0))
	if d != null:
		p.camera_rig.aim_at(d.center())
	var w := p.weapon
	var s0 := w.shots_fired
	var hp0 := d.hp if d != null else 0.0
	var v0 := EnergyW134.vents
	var peak := 0.0
	var label := ""
	await _down()
	var n := 0
	while n < 240 and not w.overheated:
		await a.pframes(1)
		peak = maxf(peak, w.heat)
		n += 1
	var s_hot := w.shots_fired
	await a.frames(2)
	label = EnergyW134.gauge_label(w)
	var bar := a.hud.weapon_charge()
	var tag_up := is_instance_valid(SnakeFx.current) and not SnakeFx.current.zip_mark.is_empty()
	var covers := tag_up and a.hud.gauge_rect.grow(2.0).intersects(SnakeFx.last_tag)
	await a.pframes(30)                                     # the finger stays on FIRE while it vents
	var s_vent := w.shots_fired
	await _up()
	TestLib.check(s_hot - s0 >= 10, "a finger held on FIRE pours out bolts (%d)" % (s_hot - s0))
	TestLib.check(d == null or d.hp < hp0 or PlayerWeapon._is_dead(d), "the bolts hit the trooper ahead")
	TestLib.check(w.overheated and peak >= 0.99 and EnergyW134.vents > v0, "held too long it OVERHEATS and vents (heat %.2f, %d frames)" % [peak, n])
	TestLib.check(label == "VENTING" and bar > 0.5, "the touch HUD shows the heat bar and VENTING (%s, %.2f)" % [label, bar])
	TestLib.check(a.hud.gauge_rect.size.x > 0.0 and not covers, "the heat bar is drawn and never covers the ZIP tag under the crosshair (tag up %s)" % str(tag_up))
	TestLib.check(s_vent == s_hot, "no bolt leaves while it vents, finger or not (%d -> %d)" % [s_hot, s_vent])
	await a.until(func() -> bool: return not w.overheated, 200)
	var s1 := w.shots_fired
	await _down()
	await a.pframes(12)
	await _up()
	TestLib.check(not w.overheated and w.shots_fired > s1, "vented, it fires again")


# ------------------------------------------------------------------------------------------------------------------------------ HEXCHARGE PISTOL

func _hex() -> void:
	await _reset_hero()
	if not await _equip(&"w_hex"):
		TestLib.check(false, "HEXCHARGE PISTOL in hand")
		return
	await a.until(func() -> bool: return p.weapon.swap_t <= 0.0 and not p.weapon.is_reloading(), 120)
	var w := p.weapon
	var d := await _foe(&"shield", _ahead(8.0))
	TestLib.check(d != null and d.has_method(&"shield_up") and bool(d.call(&"shield_up")), "a shield trooper stands 8 m ahead with his shield up")
	if d == null:
		return
	p.camera_rig.aim_at(d.center())
	await a.pframes(2)
	var hp0 := d.hp
	var t0 := EnergyW134.taps
	var s0 := w.shots_fired
	await a.tap(_fire_button())
	await a.pframes(4)
	TestLib.check(EnergyW134.taps == t0 + 1 and w.shots_fired == s0 + 1, "a quick tap fires one light bolt (taps %d -> %d)" % [t0, EnergyW134.taps])
	TestLib.check(bool(d.call(&"shield_up")) and is_equal_approx(d.hp, hp0), "the light bolt does not break the frontal shield")
	await a.pframes(int(ceil(float(w.def["interval"]) * 60.0)) + 2)
	var f0 := EnergyW134.full_shots
	var b0 := EnergyW134.breaks
	await _down()
	var held := 0
	while held < 120 and w.charge < 1.0:
		await a.pframes(1)
		held += 1
	var full := w.charge
	await a.pframes(3)
	await _up()
	await a.pframes(4)
	TestLib.check(full >= 0.99 and held >= 30, "a held finger charges it (%.2f after %d frames)" % [full, held])
	TestLib.check(EnergyW134.full_shots == f0 + 1 and EnergyW134.breaks == b0 + 1 and not bool(d.call(&"shield_up")), "the charged shot breaks the shield")
	TestLib.check(d.hp < hp0 - 50.0 or PlayerWeapon._is_dead(d), "and wounds the trooper behind it (%.0f -> %.0f)" % [hp0, d.hp])
	# against armour: a heavy
	em.clear()
	await a.pframes(2)
	var hv := await _foe(&"heavy", _ahead(8.0))
	if hv == null:
		return
	p.camera_rig.aim_at(hv.center())
	await a.pframes(int(ceil(float(w.def["interval"]) * 60.0)) + 2)
	var ah := EnergyW134.armour_hits
	var hh := hv.hp
	var fs := EnergyW134.full_shots
	await _down()
	var hold := 0
	while hold < 120 and w.charge < 1.0:
		await a.pframes(1)
		hold += 1
	await a.pframes(3)
	await _up()
	await a.pframes(4)
	TestLib.check(EnergyW134.armour_hits == ah + 1 and hh - hv.hp >= float(w.def["damage"]) * 1.5, "the charged shot hits a heavy's armour x%.0f (%.0f damage, full shots +%d, armour hits +%d)" % [float(w.def["armour_k"]), hh - hv.hp, EnergyW134.full_shots - fs, EnergyW134.armour_hits - ah])


# ------------------------------------------------------------------------------------------------------------------------------ EMBERFANG BLADE

func _fang() -> void:
	await _reset_hero()
	if not await _equip(&"w_fang"):
		TestLib.check(false, "EMBERFANG BLADE in hand")
		return
	await a.until(func() -> bool: return p.weapon.swap_t <= 0.0, 120)
	var d := await _foe(&"operative", _ahead(6.0))
	if d == null:
		TestLib.check(false, "a trooper 6 m ahead")
		return
	p.camera_rig.aim_at(d.center())
	await a.pframes(2)
	var from := p.global_position
	var gap0 := Vector2(d.center().x - from.x, d.center().z - from.z).length()
	var l0 := EnergyW134.lunges
	await a.tap(_fire_button())
	await a.pframes(3)
	var gap1 := Vector2(d.center().x - p.global_position.x, d.center().z - p.global_position.z).length()
	TestLib.check(EnergyW134.lunges == l0 + 1 and gap0 - gap1 >= 3.0, "a tap LUNGES the hero to the trooper (gap %.1f -> %.1f m)" % [gap0, gap1])
	TestLib.check(PlayerWeapon._is_dead(d), "the lunge strike drops him (hp %.0f)" % d.hp)
	# nobody in reach of the dash: a plain swing, the hero stays
	em.clear()
	await a.pframes(int(ceil(float(p.weapon.def["interval"]) * 1.8 * 60.0)) + 2)
	var pos := p.global_position
	var l1 := EnergyW134.lunges
	var c0 := p.weapon.combo_hits
	await a.tap(_fire_button())
	await a.pframes(3)
	TestLib.check(EnergyW134.lunges == l1 and p.weapon.combo_hits == c0 + 1 and p.global_position.distance_to(pos) < 1.0, "with nobody ahead a tap is a plain swing")


# ------------------------------------------------------------------------------------------------------------------------------ ZENITH LONGBEAM

func _zenith() -> void:
	await _reset_hero()
	if not await _equip(&"w_zenith"):
		TestLib.check(false, "ZENITH LONGBEAM in hand")
		return
	await a.until(func() -> bool: return p.weapon.swap_t <= 0.0 and not p.weapon.is_reloading(), 120)
	var cam := p.camera_rig.camera
	var w := p.weapon
	var space := p.get_world_3d().direct_space_state
	# a heading whose real line of fire (the camera ray through the crosshair) is clear for 40 m: the beam rifle is a long gun, the test wants an open street
	var aim := _ahead(40.0)
	for k in 24:
		var yaw := TAU * float(k) / 24.0
		aim = p.global_position + Vector3(0.0, 1.1, 0.0) + Vector3(-sin(yaw), 0.0, -cos(yaw)) * 40.0
		p.camera_rig.aim_at(aim)
		await a.pframes(6)
		p.camera_rig.aim_at(aim)
		await a.pframes(2)
		var r0: Array = w._aim_ray(0.0)
		var q0 := PhysicsRayQueryParameters3D.create(r0[0], (r0[0] as Vector3) + (r0[1] as Vector3) * 42.0, Game.L_WORLD | Game.L_VEHICLE)
		q0.exclude = [p.get_rid()]
		if space.intersect_ray(q0).is_empty():
			break
	await _down()
	var held := 0
	while held < 150 and w.charge < 1.0:
		p.camera_rig.aim_at(aim)
		await a.pframes(1)
		held += 1
	# the line of five on the crosshair's ray while the finger holds the full charge
	p.camera_rig.aim_at(aim)
	await a.pframes(1)
	var ar: Array = w._aim_ray(0.0)
	var o: Vector3 = ar[0]
	var dir: Vector3 = ar[1]
	var foes: Array[Drone] = []
	for k in 5:
		var f := em.spawn(&"operative", o + dir * (16.0 + 5.0 * float(k)), false)
		if f != null:
			f.set_physics_process(false)
			foes.append(f)
	await a.pframes(1)
	for k in foes.size():
		var f := foes[k]
		f.global_position += o + dir * (16.0 + 5.0 * float(k)) - f.center()
	var hp := []
	for f in foes:
		hp.append(f.hp)
	var waited := 0
	while waited < 240:                                          # the finger keeps the full charge while a car of the traffic crosses the line (it would stop the beam, as in the game)
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * 40.0, Game.L_WORLD | Game.L_VEHICLE)
		q.exclude = [p.get_rid()]
		if space.intersect_ray(q).is_empty():
			break
		await a.pframes(1)
		waited += 1
	await _up()
	await a.pframes(4)
	var hit := 0
	for i in foes.size():
		if foes[i].hp < float(hp[i]) or PlayerWeapon._is_dead(foes[i]):
			hit += 1
	TestLib.check(foes.size() == 5 and held >= 40, "five troopers in a line, the finger held %d frames to charge" % held)
	TestLib.check(EnergyW134.last_pierce == 4 and hit == 4, "the charged beam pierces four of them (%d hit, beam %d, reach %.0f m, stopped by %s, waited %d)" % [hit, EnergyW134.last_pierce, EnergyW134.last_reach, EnergyW134.last_block.get_file(), waited])
	TestLib.check(foes.size() == 5 and is_equal_approx(foes[4].hp, float(hp[4])), "and stops before the fifth")
	var dead := 0
	for i in mini(4, foes.size()):
		if PlayerWeapon._is_dead(foes[i]):
			dead += 1
	TestLib.check(dead == 4, "heavy damage: each pierced trooper drops (%d of 4)" % dead)
