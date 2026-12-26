extends RefCounted
## WAVE 142 (the wave 141 score: the amped blasts and fires did not show in any frame at 844x390). The real main scene as a phone: a grenade, a rocket and a tank shell throw a fireball
## wider than the blast radius (ExplosionPool.VIS_AMP), flash the screen scaled by their size, shake the camera harder, leave a wide scorch; a quantum blast adds its own shell and ring; a burning
## field sets a car in it alight with a flame tongue and its flames are big and long lived.
## Fail-first: run against the scripts of origin/main (no VIS_AMP, blast_flash, flame_on): compile error / checks fail.
## Run: tools/test.sh tests/test_visible_amp_w142.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit
var _p: Player


func run(h: Node) -> void:
	A = Audit.new()
	var ok := await A.boot(h, "w142va")
	TestLib.check(ok, "the phone scene boots")
	if not ok:
		await A.shutdown()
		return
	Sfx.muted = true
	_p = Game.player as Player
	TestMode.god = true
	_p.max_hp = 1.0e6
	_p.hp = 1.0e6
	Game.state = &"play"
	(Game.enemies as EnemyManager).clear()
	await A.frames(4)
	var fwd := -Game.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var street := _p.global_position + fwd * 14.0
	street.y = BlastFx.ground_y(street + Vector3(0.0, 3.0, 0.0))
	var fx := BlastFx.shared()
	var sizes: Array[String] = []
	var wide := 0
	for id: StringName in [&"gr_frag", &"la_rocket", &"ord_tank_he"]:
		_clear()
		var e := BlastTable.entry(id)
		var r := float(e["radius"]) * BlastTable.RADIUS_AMP
		FX.shake_amount = 0.0
		var f0 := fx.flashes_made
		BlastTable.apply(id, street, _p, {})
		await A.frames(2)
		var s: Variant = _latest_slot()
		var diam: float = s.fire_size if s != null else 0.0
		sizes.append("%s r %.1f fire %.1f flashes +%d shake %.2f" % [id, r, diam, fx.flashes_made - f0, FX.shake_amount])
		if s != null and diam >= clampf(r, 0.6, 14.0) * 1.5 * 1.25 and fx.flashes_made > f0:
			wide += 1
	TestLib.check(wide == 3, "grenade, rocket and tank shell: the fireball is >= 1.25x the old size and the screen flashes (%s)" % "; ".join(sizes))
	# a small blast does not flash
	var f1 := fx.flashes_made
	fx.blast_flash(1.0, 5.0, &"fire")
	TestLib.check(fx.flashes_made == f1, "a blast under 3 m does not flash the screen")
	var near := fx.flashes_made
	fx.blast_flash(12.0, 6.0, &"fire")
	var far_a := fx.flash_alpha()
	fx.reset()
	fx.blast_flash(12.0, 90.0, &"fire")
	TestLib.check(fx.flashes_made == near + 1 and far_a > 0.2 and fx.flash_alpha() < far_a, "the flash scales with distance (near %.2f, far %.2f)" % [far_a, fx.flash_alpha()])
	# a quantum blast has a shell and a ring of its own on top of the pooled fireball
	_clear()
	await A.frames(1)
	var d0 := fx.domes_live()
	BlastTable.apply(&"gr_collapse", street, _p, {})
	await A.pframes(2)                                              # the charge pulls in first and BlastOps draws that on the physics step: two fast process frames can pass before one (w149 CI)
	await A.frames(1)
	TestLib.check(fx.domes_live() > d0 and FX.qvfx.live_rings() >= 1, "a quantum blast shows its own shell (%d domes) and ring (%d)" % [fx.domes_live(), FX.qvfx.live_rings()])
	# flames: bigger, and one on a car that stands in the fire
	_clear()
	await A.frames(1)
	fx.flames(street, 6.0, 8)
	TestLib.check(BlastFx.FLAME_AMP >= 1.5 and fx.cloud_live() > 0, "flame tongues are drawn %.1fx larger (%d puffs)" % [BlastFx.FLAME_AMP, fx.cloud_live()])
	var before := fx.cloud_live()
	fx.flame_on(street, 3.0)
	TestLib.check(fx.cloud_live() == before + 1, "a flame tongue stands on a car in a burning field")
	await A.shutdown()


func _clear() -> void:
	BlastFx.shared().reset()
	if FX.explosions != null:
		FX.explosions.call(&"clear")


func _latest_slot() -> Variant:
	var pool: Node = FX.explosions
	if pool == null:
		return null
	var best: Variant = null
	for s: Variant in pool.get(&"slots"):
		if s.active and (best == null or s.serial > best.serial):
			best = s
	return best
