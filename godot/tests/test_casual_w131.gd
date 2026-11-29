extends RefCounted
## WAVE 131 CASUAL PLAY AND HERO MODE (agent w131-casual). The real main scene as a phone (touch forced, reward cards on, 844x390) and a REAL finger (InputEventScreenTouch /
## InputEventScreenDrag through Input.parse_input_event in window coordinates, tests/touch_audit_lib.gd):
##   1. HERO MODE is a card on the EXTRAS page of the title and of the pause menu: a finger turns it on (every weapon open, the hero takes a quarter of the damage), it is saved, a finger turns it off again.
##   2. SAVE ANYWHERE: a finger on PAUSE out in the open world saves where the hero stands; ABORT TO MENU and CONTINUE by finger put him back there.
##   Parts 3-5 (RELOAD swap, the Arsenal bar, the CARRIED ring) are in tests/test_casual_w131_b.gd (one file did not fit the 150 s limit).
## Fail-first: W131_OLD=1 tools/test.sh tests/test_casual_w131.gd (each part fails).
## Run: tools/test.sh tests/test_casual_w131.gd

const TIMEOUT_SECONDS := 150
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit
var pw: PlayerWeapon


func run(h: Node) -> void:
	A = Audit.new()
	A.shot_dir = OS.get_environment("W131_SHOTS")                 # frames to look at (empty: none)
	Sfx.muted = true
	var ok := await A.boot(h, "w131c")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	pw = (Game.player as Player).weapon
	var prog := Game.progress as Progress
	await _hero_mode(prog)
	await _save_anywhere(prog)
	CasualW131.set_hero(false)
	await A.shutdown()


func _hud_btn(id: StringName) -> Dictionary:
	A.hud._ensure_layout()
	for b: Dictionary in A.hud.buttons:
		if b["id"] == id:
			return b
	return {}


## The real pixels a menu button answers on, measured with the HUD's own hit test and cut to the screen (a finger cannot press below the glass).
func _answer_px(b: Dictionary) -> Vector2:
	var c := {"src": "hud", "id": String(b["id"]), "rect": b["rect"], "label": str(b.get("label", ""))}
	var t: Rect2 = A.hud_target(c).intersection(Rect2(Vector2.ZERO, A.vp()))
	return Vector2(A.px(t.size.x), A.px(t.size.y))


# --- 1. HERO MODE ---------------------------------------------------------------------------------------------------

func _hero_mode(prog: Progress) -> void:
	CasualW131.set_hero(false)
	WeaponDefs.reset_unlocked()                                    # set-up: a new player's arsenal
	var locked: StringName = &""
	for id: StringName in WeaponDefs.IDS:
		if not WeaponDefs.is_unlocked(id):
			locked = id
			break
	var taken0 := HeroPower.f("taken")
	await A.to_root(&"menu")
	var ex := _hud_btn(&"menu_gear")
	if not ex.is_empty():
		await A.tap((ex["rect"] as Rect2).get_center())                # the title's EXTRAS
	var card := _hud_btn(&"hero_mode")
	TestLib.check(not card.is_empty(), "a finger on EXTRAS on the title shows a HERO MODE card (%s)" % str(card.get("label", "none")))
	if not card.is_empty():
		var sz := _answer_px(card)
		TestLib.check(minf(sz.x, sz.y) >= 43.5, "the HERO MODE card answers on %.0f x %.0f px (44 px or more)" % [sz.x, sz.y])
		var bad := A.geometry("title", A.hud_controls())
		TestLib.check(bad.is_empty(), "the title's EXTRAS page stays clean with the card (no overlap, nothing small or off screen: %s)" % str(bad))
		await A.shot("title_w131")
		await A.tap((card["rect"] as Rect2).get_center())
		await A.shot("title_hero_on_w131")
	TestLib.check(CasualW131.hero_on() and locked != &"" and WeaponDefs.is_unlocked(locked), "a finger on HERO MODE on the title turns it on: every weapon is open (%s was locked)" % locked)
	TestLib.check(HeroPower.f("taken") <= 0.25 and HeroPower.f("taken") < taken0 and HeroPower.f("dmg") >= 2.0, "HERO MODE makes the hero strong (damage taken x%.2f was x%.2f, damage x%.2f)" % [HeroPower.f("taken"), taken0, HeroPower.f("dmg")])
	var cf := ConfigFile.new()
	TestLib.check(cf.load(A.hud.settings.path) == OK and bool(cf.get_value("gameplay", "hero_mode", false)), "HERO MODE is saved in the settings")
	# strong hero, measured in play: one 40 hp hit
	Game.state = &"play"
	await A.pframes(3)
	var pl := Game.player as Player
	pl.invuln = 0.0
	var hp0 := pl.hp
	pl.damage(40.0, pl.global_position + Vector3(0, 0, 5))
	TestLib.check(hp0 - pl.hp <= 40.0 * 0.3, "in HERO MODE a 40 hp hit costs the hero %.1f hp" % (hp0 - pl.hp))
	pl.hp = pl.max_hp
	# the pause menu: the card is there and a finger turns it off
	var pb := A.hud_button("pause")
	if not pb.is_empty():
		await A.tap(A.centre_of(pb))
		await A.frames(3)
	TestLib.check(Game.state == &"paused", "a finger on PAUSE pauses the game")
	var pex := _hud_btn(&"menu_gear")
	if not pex.is_empty():
		await A.tap((pex["rect"] as Rect2).get_center())               # the pause menu's EXTRAS
	var pcard := _hud_btn(&"hero_mode")
	TestLib.check(not pcard.is_empty() and str(pcard["label"]).contains("ON"), "the pause menu's EXTRAS shows the HERO MODE card, reading ON (%s)" % str(pcard.get("label", "none")))
	if not pcard.is_empty():
		var bad2 := A.geometry("pause", A.hud_controls())
		TestLib.check(bad2.is_empty(), "the pause EXTRAS page stays clean with the cards (%s)" % str(bad2))
		await A.shot("pause_w131")
		await A.tap((pcard["rect"] as Rect2).get_center())
	TestLib.check(not CasualW131.hero_on() and not WeaponDefs.is_unlocked(locked) and is_equal_approx(HeroPower.f("taken"), taken0), "a finger on HERO MODE in the pause menu turns it off (weapons and power as before)")
	await A.to_root(&"play")


# --- 2. SAVE ANYWHERE -----------------------------------------------------------------------------------------------

func _save_anywhere(prog: Progress) -> void:
	var path := "user://touch_audit_w131c_save.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	prog.path = path
	prog.autosave_enabled = true
	prog.save_gap_ms = 0
	prog.credits = maxi(prog.credits, 500)                         # set-up: a player who has played (the title offers CONTINUE only then)
	await A.to_root(&"play")
	var pl := Game.player as Player
	var start := pl.global_position
	pl.teleport_to(start + Vector3(46.0, 0.0, 38.0))
	await A.pframes(20)
	var spot := pl.global_position
	TestLib.check(spot.distance_to(start) > 20.0, "set-up: the hero stands %.0f m from the start" % spot.distance_to(start))
	var pb := A.hud_button("pause")
	if not pb.is_empty():
		await A.tap(A.centre_of(pb))
		await A.frames(3)
	var cf := ConfigFile.new()
	var saved: Variant = cf.get_value("roam", "pos", null) if cf.load(path) == OK else null
	TestLib.check(saved is Vector3 and (saved as Vector3).distance_to(spot) < 1.0, "a finger on PAUSE saves where the hero stands (%s)" % str(saved))
	# ABORT TO MENU (EXTRAS), then CONTINUE, all by finger
	var ok := await A.goto(&"paused", ["menu_gear"])
	var ab := _hud_btn(&"menu")
	if ok and not ab.is_empty():
		await A.tap((ab["rect"] as Rect2).get_center())
		await A.frames(3)
		if Game.state != &"menu" and not _hud_btn(&"menu").is_empty():
			await A.tap((_hud_btn(&"menu")["rect"] as Rect2).get_center())         # a confirm tap, when the menu asks for one
			await A.frames(3)
	TestLib.check(Game.state == &"menu", "a finger on EXTRAS then ABORT TO MENU reaches the title (%s)" % Game.state)
	await A.frames(4)
	var cont := _hud_btn(&"continue")
	TestLib.check(not cont.is_empty(), "the title offers CONTINUE")
	if not cont.is_empty():
		await A.tap((cont["rect"] as Rect2).get_center())
		await A.until(func() -> bool: return Game.state == &"play", 240)
		await A.pframes(10)
	var d := (Game.player as Player).global_position.distance_to(spot)
	TestLib.check(Game.state == &"play" and d < 4.0, "CONTINUE puts the hero back where the game was left (%.1f m off; the start is %.0f m away)" % [d, spot.distance_to(start)])
	prog.autosave_enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
