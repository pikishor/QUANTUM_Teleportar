extends RefCounted
## w138-vehicles (docs/sprint/score_w137.md), part B: the combat and menu leftovers of the vehicle round. The real main scene as a phone (Game.force_touch, 844x390), REAL FINGERS
## (tests/w116_fingers.gd) for every aim swipe, FIRE and menu tap; the set-up (spawning the foe, the save) is by hand.
##  #4 test_w138_bulwark          the BULWARK, a carbine, a finger on FIRE: the shield is shot down and the boss loses health, and the boss bar on screen says the rule
##                                ("SHIELD 63%  SHOOT IT DOWN OR COLLAPSE") outside a mission too [old fails: 0 damage, no bar, only a voice line]
##  #5 test_w138_monster_spike    a SAND LEVIATHAN on the hero for 6 s: he loses at most HURT_CAP of his health per HURT_WINDOW [old fails: hundreds of hp in a few seconds]
##  #6 test_w138_new_game_unlocks NEW GAME tapped twice over a save with 3 chapters unlocked: chapter 1 only, the DEPOT safehouse closed [old fails: unlocked 3, DEPOT open]
## W138C_OLD=1 (combat) / W138N_OLD=1 (NEW GAME): the wave 137 code. Run: tools/test.sh tests/test_w138_vehicles_b.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const SAVE := "user://w138_vehicles_b_save.cfg"
const FINGER := 7

var L: Lib
var p: Player
var spot := Vector3(12.0, 0.5, 40.0)


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	p = L.p
	await _bulwark()
	await _monster_spike()
	await _new_game_unlocks()
	await L.finish()


func _clear() -> void:
	(Game.enemies as EnemyManager).clear()
	if AlienWorld.instance != null:
		AlienWorld.instance.clear_all()


## The right thumb swipes the view onto `at` (as the critic's probe aims).
func _aim(at: Vector3) -> void:
	for k in 4:
		var cam := p.camera_rig.camera
		var d := at - cam.global_position
		var ey := wrapf(atan2(-d.x, -d.z) - p.camera_rig.yaw, -PI, PI)
		var ep := atan2(d.y, Vector2(d.x, d.z).length()) - p.camera_rig.pitch
		if absf(ey) < 0.03 and absf(ep) < 0.04:
			return
		L.fg.look(-ey * 160.0, -ep * 160.0, 3)
		await L.f(2)


# --- #4 --------------------------------------------------------------------------------------------------------------------------

func _bulwark() -> void:
	_clear()
	await L.tp(spot, 0.0)
	p.weapon.switch_to(&"carbine", true)
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))
	var b := (Game.enemies as EnemyManager).spawn(&"bulwark", spot + fwd * 14.0, true) as VerbBoss
	TestLib.check(b != null, "[#4] a BULWARK 14 m in front of the hero")
	if b == null:
		return
	await L.f(4)
	var hp0 := b.hp
	var hint0 := ""
	var bar := VerbBoss.roam_bar()
	if not bar.is_empty():
		hint0 = str(bar.get("hint", ""))
	TestLib.check(hint0.begins_with("SHIELD") and hint0.contains("SHOOT IT DOWN"), "[#4] the boss bar on screen names the rule: '%s' [old fails]" % hint0)
	L.fg.press(6, &"fire")
	var t := 0.0
	while t < 10.0 and not b.dead:
		await _aim(b.center())
		await L.secs(0.15)
		t += 0.2
		if p.weapon.ammo <= 0:
			p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30))
	L.fg.up(6)
	TestLib.check(b.shield_cracks > 0, "[#4] a finger on FIRE shoots the shield down (%d times in %.0f s) [old fails]" % [b.shield_cracks, t])
	TestLib.check(b.dead or b.hp < hp0 - 100.0, "[#4] and the boss takes damage (hp %.0f -> %.0f) [old fails]" % [hp0, b.hp])
	_clear()


# --- #5 --------------------------------------------------------------------------------------------------------------------------

func _monster_spike() -> void:
	var w := AlienWorld.instance
	_clear()
	await L.tp(spot, 0.0)
	w.force_active = true
	w.ambient_enabled = false
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))
	var made: Array[AlienCreature] = w.spawn_group(&"sand_leviathan", spot + fwd * 16.0, 1, &"", 0.0, true)
	TestLib.check(made.size() == 1, "[#5] a SAND LEVIATHAN 16 m in front of the hero")
	if made.is_empty():
		return
	# w138 integration: only the creature may hurt him here. In the full suite (3 jobs) a city event's strikers came by in these 6 s and their bolts and a grenade (19.5 hp,
	# BlastTable) landed on top of the leviathan's capped 40 (worst 47-60 hp in 2 s, 2 of 2 attempts): the scheduler and the human foes rest while it is measured.
	var events := p.get_tree().get_first_node_in_group(&"city_events")
	if is_instance_valid(events):
		events.set_process(false)
	var em := Game.enemies as EnemyManager
	em.clear()
	em.set_physics_process(false)
	TestMode.god = false
	p.max_hp = 100000.0
	p.hp = 100000.0
	var t := 0.0
	var worst := 0.0
	var hist: Array[float] = []
	while t < 6.0:
		await L.secs(0.25)
		t += 0.25
		hist.append(100000.0 - p.hp)
		if hist.size() > 8:
			worst = maxf(worst, hist[hist.size() - 1] - hist[hist.size() - 9])
	var lost := 100000.0 - p.hp
	TestMode.god = true
	p.max_hp = Upgrades.max_hp()
	p.hp = p.max_hp
	var mult := Difficulty.damage_taken(Difficulty.story_chapter()) * Upgrades.damage_taken() * HeroPower.f("taken")
	var cap := Upgrades.max_hp() * AlienWorld.HURT_CAP * mult
	TestLib.check(lost > 0.0, "[#5] it does hurt the hero (%.0f hp in 6 s)" % lost)
	TestLib.check(worst <= cap + 1.0 and lost <= cap * 4.0 + 1.0, "[#5] never more than %.0f hp in 2 s (worst %.0f; %.0f in 6 s) [old fails]" % [cap, worst, lost])
	w.force_active = false
	if is_instance_valid(events):
		events.set_process(true)
	em.set_physics_process(true)
	_clear()


# --- #6 --------------------------------------------------------------------------------------------------------------------------

func _rect(hud: Hud, id: StringName) -> Rect2:
	hud._layout_key = ""
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			return b["rect"]
	return Rect2()


func _touch(hud: Hud, id: StringName) -> bool:
	var r := _rect(hud, id)
	if r.size == Vector2.ZERO:
		return false
	L.fg.down(FINGER, r.get_center())
	await L.f(4)
	L.fg.up(FINGER)
	await L.f(3)
	return true


func _rm(f: String) -> void:
	if FileAccess.file_exists(f):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _new_game_unlocks() -> void:
	var prog := Game.progress as Progress
	var hud := L.host.get_tree().root.find_child("Hud", true, false) as Hud
	TestLib.check(prog != null and hud != null, "[#6] progress and the phone HUD are up")
	if prog == null or hud == null:
		return
	for f: String in [SAVE, SAVE + ".bak", SAVE + ".old"]:
		_rm(f)
	prog.path = SAVE
	prog.autosave_enabled = true
	prog.save_gap_ms = 0
	ResultCard.enabled = false
	MenuFlags.all_extras = false
	prog.sector = 2
	prog.unlocked = 3                                       # three story chapters done: the DEPOT safehouse (chapter 2) is open
	prog.save_file()
	TestLib.check(Safehouses.chapter_ok(prog, &"depot"), "[#6] before: the DEPOT safehouse is open (unlocked %d)" % prog.unlocked)
	Game.state = &"menu"
	await L.f(4)
	TestLib.check(await _touch(hud, &"menu_gear"), "[#6] a finger on EXTRAS")
	TestLib.check(await _touch(hud, &"deploy"), "[#6] a finger on NEW GAME (asks again)")
	await _touch(hud, &"deploy")
	await L.f(6)
	TestLib.check(Game.state == &"play" and prog.sector == 0, "[#6] the second tap starts a fresh game (state %s, sector %d)" % [Game.state, prog.sector])
	TestLib.check(prog.unlocked == 1, "[#6] NEW GAME starts over at chapter 1 (unlocked %d) [old fails]" % prog.unlocked)
	TestLib.check(not Safehouses.chapter_ok(prog, &"depot"), "[#6] and the DEPOT safehouse is closed again [old fails]")
	prog.autosave_enabled = false
	prog.path = Progress.DEFAULT_PATH
	for f: String in [SAVE, SAVE + ".bak", SAVE + ".old"]:
		_rm(f)
