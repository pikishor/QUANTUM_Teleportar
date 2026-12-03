extends RefCounted
## WAVE 137 STABILITY, part B (docs/sprint/audit_w137/stability.md rows 6, 7, 9, 10, 11). The real main scene as a phone (tests/touch_audit_lib.gd); the BACK key is the
## platform's own go-back request (the window notification Android sends), the photo controls are pressed by a real finger.
##   6. BACK answers the death screen (RESPAWN), the win screen (NEXT) and a cutscene (SKIP); in play it closes the CALL IN list and the lift's floor panel before it pauses.
##   7. A howitzer shell, an enemy flush grenade and a snake verb's delayed step do not go off under the pause menu (the tree is never paused); they do after RESUME.
##   9. The quality apply never asks the Mobile renderer for FSR 1.0 (Godot 4.6: Forward+ only; it logged a warning every time and fell back to bilinear).
##  10. Battery: the pause menu and the title cap the frame rate at 30 once no finger is on the screen (a touch gets the full rate back); the screen may sleep after two
##      minutes; play puts the player's cap back.
##  11. Photos: at most MAX_PHOTOS kept, the oldest deleted; SHARE is not offered without a share layer.
## Fail-first: W137S_OLD=1 tools/test.sh tests/test_stability_w137_b.gd
## Run: tools/test.sh tests/test_stability_w137_b.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const PHOTO_DIR := "user://touch_audit_w137b_photos"
var A: Audit
var vm: VehicleManager


func run(h: Node) -> void:
	A = Audit.new()
	Sfx.muted = true
	var ok := await A.boot(h, "w137b")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	vm = Game.vehicles as VehicleManager
	await _back()
	await _shell_pause()
	_fsr()
	await _battery()
	await _photos()
	await A.shutdown()


# --- 6: BACK ----------------------------------------------------------------------------------------------------------------------

func _back() -> void:
	await A.to_root(&"play")
	Game.state = &"dead"
	A.hud.screen_age = 5.0
	await A.frames(2)
	await A.back_key()
	TestLib.check(BackKey.last != &"" and Game.state != &"dead", "BACK on the death screen respawns (did '%s', state %s)" % [BackKey.last, Game.state])
	await A.to_root(&"play")
	Game.state = &"win"
	A.hud.screen_age = 5.0
	await A.frames(2)
	await A.back_key()
	TestLib.check(BackKey.last != &"" and Game.state != &"win", "BACK on the win screen goes on (did '%s', state %s)" % [BackKey.last, Game.state])
	await A.to_root(&"play")
	await A.frames(4)
	var cine := Cinematics.instance
	TestLib.check(cine != null and cine.play(&"chapter") and Game.state == &"cutscene", "a cutscene runs (state %s)" % Game.state)
	if cine != null and cine.active:
		var t0 := Time.get_ticks_msec()
		while cine.t < Cinematics.MIN_SKIP_AGE + 0.1 and Time.get_ticks_msec() - t0 < 4000:
			await A.frames(1)
		await A.back_key()
		await A.frames(3)
		TestLib.check(BackKey.last != &"" and not cine.active, "BACK skips the cutscene (did '%s', still on %s)" % [BackKey.last, str(cine.active)])
	await A.to_root(&"play")
	CallIn.toggle()
	await A.frames(2)
	TestLib.check(CallIn.is_open(), "the CALL IN list is open")
	await A.back_key()
	TestLib.check(BackKey.last == &"callin" and not CallIn.is_open() and Game.state == &"play", "BACK closes the CALL IN list and does not pause (did '%s', state %s)" % [BackKey.last, Game.state])
	CallIn.close()
	await A.to_root(&"play")
	var tl := TowerLift.instance
	TestLib.check(tl != null, "the tower lift module is in the game")
	if tl == null:
		return
	var best := -1
	var bd := 1.0e9
	var lay := TowerLift._layout()
	for i in TowerLift.tall_lots():
		var lot: CityLayout.Lot = lay.lots[i]
		var d := Vector2(lot.cx - Game.SPAWN.x, lot.cz - Game.SPAWN.z).length()
		if d < bd:
			bd = d
			best = i
	if best < 0:
		TestLib.check(false, "the city has a tall building with a lift")
		return
	var sp := TowerLift.spot(lay.lots[best])                        # set-up: the hero in the cabin of the nearest tall building (by teleport)
	var p := Game.player as Player
	p.teleport_to(Vector3(sp["pos"]) + Vector3(sp["normal"]) * 4.0 + Vector3(0.0, 1.0, 0.0))
	await A.frames(40)
	if tl.lot_idx != best:
		tl.build_for(best)
		await A.frames(4)
	p.teleport_to(Vector3(sp["pos"]) + Vector3(0.0, tl.stops[0] + 0.1, 0.0))
	await A.frames(20)
	TestLib.check(tl.in_cabin(p.global_position), "set-up: the hero stands in the lift cabin")
	tl.open_panel()                                                 # as LIFT in the cabin does
	await A.frames(2)
	TestLib.check(tl.panel_open(), "the lift's floor panel is open")
	await A.back_key()
	TestLib.check(BackKey.last == &"lift" and not tl.panel_open() and Game.state == &"play", "BACK closes the lift panel and does not pause (did '%s', state %s)" % [BackKey.last, Game.state])
	tl.close_panel()
	p.teleport_to(Game.SPAWN)
	await A.frames(10)


# --- 7: a shell under the pause menu ---------------------------------------------------------------------------------------------

func _shell_pause() -> void:
	await A.to_root(&"play")
	var p := Game.player as Player
	var at := p.global_position + Vector3(12.0, 0.0, 0.0)
	vm._fixed_n += 1
	var art := vm.spawn_parked(&"artillery", at, 0.0)
	vm._count_fixed()
	TestLib.check(art != null and art.weapons != null, "a howitzer stands beside the hero")
	if art == null or art.weapons == null:
		return
	art.set_meta(&"hold", true)
	await A.frames(4)
	var s0 := art.weapons.indirect_shells
	art.weapons.call(&"_shell")                                     # the gun fires (its delay runs from here)
	await A.frames(1)
	Game.state = &"paused"                                          # PAUSE (or the phone into the pocket: hud.gd pauses on the app going to the background)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2600:
		await A.frames(1)
	TestLib.check(art.weapons.indirect_shells == s0, "the shell does not land while the game is paused (%d landed)" % (art.weapons.indirect_shells - s0))
	Game.state = &"play"
	t0 = Time.get_ticks_msec()
	while art.weapons.indirect_shells == s0 and Time.get_ticks_msec() - t0 < 4000:
		await A.frames(1)
	TestLib.check(art.weapons.indirect_shells == s0 + 1, "after RESUME the shell lands")
	art.remove_meta(&"hold")
	if art.active and not art.driver_is_player:
		vm._release(art)                                            # back to the pool (a plain free left a dead entry in the manager's list)
	vm._count_fixed()
	# the enemy flush grenade: the same fuse rule (its blast is 80 m from the hero here)
	var em := Game.enemies as EnemyManager
	TestLib.check(em != null and em.has_method(&"_arm_flush"), "the enemy manager arms the flush grenade's fuse")
	if em != null and em.has_method(&"_arm_flush"):
		var live0 := em._flush_live
		em.call(&"_arm_flush", p.global_position + Vector3(80.0, 0.0, 0.0))
		await A.frames(1)
		Game.state = &"paused"
		await _wait_ms(int(TacticsTable.FLUSH_FUSE * 1000.0) + 900)
		TestLib.check(em._flush_live == live0 + 1, "the flush grenade does not burst while the game is paused (%d in flight)" % (em._flush_live - live0))
		Game.state = &"play"
		t0 = Time.get_ticks_msec()
		while em._flush_live > live0 and Time.get_ticks_msec() - t0 < 4000:
			await A.frames(1)
		TestLib.check(em._flush_live == live0, "after RESUME the flush grenade bursts")
	# the snake verbs' scheduler (the retract of a long tendril)
	var war := SnakeWar.instance
	TestLib.check(war != null and war.verbs != null, "the snake verbs are in the game")
	if war != null and war.verbs != null:
		var ran := [0]
		war.verbs.call(&"_after", 0.3, func() -> void: ran[0] += 1)
		await A.frames(1)
		Game.state = &"paused"
		await _wait_ms(1200)
		TestLib.check(ran[0] == 0, "a snake verb's delayed step does not run while the game is paused (%d ran)" % ran[0])
		Game.state = &"play"
		t0 = Time.get_ticks_msec()
		while ran[0] == 0 and Time.get_ticks_msec() - t0 < 3000:
			await A.frames(1)
		TestLib.check(ran[0] == 1, "after RESUME it runs once (%d)" % ran[0])


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await A.frames(1)


## Frames until the menu's battery cap is in force (no touch for Stability.MENU_TOUCH_GRACE), at most `ms`.
func _wait_capped(ms := 5000) -> void:
	var t0 := Time.get_ticks_msec()
	while Stability.current != null and not Stability.current.menu_capped and Time.get_ticks_msec() - t0 < ms:
		await A.frames(1)


# --- 9: FSR on Mobile ------------------------------------------------------------------------------------------------------------

func _fsr() -> void:
	var method := str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	TestLib.check(method == "mobile", "the project renders with Mobile (%s)" % method)
	var vp := A.root as Viewport
	RenderRes.apply(vp, 0)
	var cur := RenderingServer.get_current_rendering_method()
	TestLib.check(cur == "forward_plus" or vp.scaling_3d_mode != Viewport.SCALING_3D_MODE_FSR, "LOW on the %s renderer does not ask for FSR 1.0 (Forward+ only in Godot 4.6)" % cur)
	TestLib.check(not RenderRes.fsr_supported() or cur == "forward_plus", "RenderRes.fsr_supported() is true only for Forward+ (%s)" % cur)
	RenderRes.apply(vp, Game.quality)


# --- 10: battery ----------------------------------------------------------------------------------------------------------------

func _battery() -> void:
	await A.to_root(&"play")
	Stability.battery_in_tests = true
	var was := Engine.max_fps
	Stability.user_fps = 60                                         # the player's cap (Options FPS 60)
	Engine.max_fps = 60
	await A.frames(3)
	await A.to_root(&"paused")
	await A.frames(3)
	await _wait_capped()                                            # the cap comes MENU_TOUCH_GRACE seconds after the last touch
	TestLib.check(Engine.max_fps > 0 and Engine.max_fps <= 30, "the pause menu renders at 30 fps or less (cap %d)" % Engine.max_fps)
	# a finger on the menu (scrolling the map, a list, a slider) gets the player's frame rate back at once, and keeps it while it is down
	var vp_size := Vector2((A.root as Window).get_visible_rect().size)
	var quiet := vp_size * Vector2(0.5, 0.02)                       # set-up: a spot at the top edge
	var state0 := Game.state
	A.finger_down(quiet, 3)
	await A.frames(2)
	TestLib.check(Engine.max_fps == 60, "a finger on the pause menu gets the full 60 fps back at once (cap %d)" % Engine.max_fps)
	await _wait_ms(int(Stability.MENU_TOUCH_GRACE * 1000.0) + 600)
	TestLib.check(Engine.max_fps == 60, "the frame rate stays full while the finger is down (cap %d)" % Engine.max_fps)
	A.finger_up(3)
	await A.frames(2)
	if Game.state == state0:
		await _wait_capped()
		TestLib.check(Engine.max_fps > 0 and Engine.max_fps <= 30, "with the finger off, the cap comes back (cap %d)" % Engine.max_fps)
	# the screen may sleep after MENU_DIM_S without a touch; a touch keeps it on again
	await A.to_root(&"paused")
	var st := Stability.current
	TestLib.check(st != null, "the stability node is up")
	if st != null:
		st._idle_touch_t = Stability.MENU_DIM_S - 0.2                # set-up: two minutes on the pause menu, nobody touching
		await _wait_ms(700)
		TestLib.check(st.menu_dimmed and Engine.max_fps <= 30 and Engine.max_fps > 0, "after %d s without a touch the screen may sleep (dimmed %s)" % [int(Stability.MENU_DIM_S), str(st.menu_dimmed)])
		A.finger_down(quiet, 3)
		await A.frames(2)
		A.finger_up(3)
		await A.frames(2)
		TestLib.check(not st.menu_dimmed, "a touch keeps the screen on again")
	await A.to_root(&"menu")
	await A.frames(3)
	await _wait_capped()
	TestLib.check(Engine.max_fps > 0 and Engine.max_fps <= 30, "the title renders at 30 fps or less (cap %d)" % Engine.max_fps)
	await A.to_root(&"play")
	await A.frames(3)
	TestLib.check(Engine.max_fps == 60, "play puts the player's 60 fps cap back (cap %d)" % Engine.max_fps)
	Stability.battery_in_tests = false
	await A.frames(2)
	Stability.user_fps = was
	Engine.max_fps = was


# --- 11: photos -----------------------------------------------------------------------------------------------------------------

func _photos() -> void:
	PhotoMode.dir_override = PHOTO_DIR
	for f in DirAccess.get_files_at(PHOTO_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_DIR.path_join(f)))
	await A.to_root(&"paused")
	var ph := A.hud.photo
	TestLib.check(A.hud.press_button(&"photo_open") and ph.active, "PHOTO MODE is open")
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(Color(0.2, 0.5, 0.8))
	var cap := PhotoMode.MAX_PHOTOS
	for i in cap + 3:
		ph.save_image(img)
	var n := 0
	for f in DirAccess.get_files_at(PHOTO_DIR):
		if f.ends_with(".png"):
			n += 1
	TestLib.check(n <= cap, "after %d shots at most %d photos are kept (%d on disk)" % [cap + 3, cap, n])
	TestLib.check(n == cap and ph.last_path != "" and FileAccess.file_exists(ph.last_path), "the newest photo is among the %d kept, only the oldest went (%d on disk)" % [cap, n])
	PhotoMode.share_hook = Callable()
	A.hud._layout_key = ""
	await A.frames(2)
	var share := A.find(A.controls(), "photo_share")
	TestLib.check(share.is_empty(), "SHARE is not on the photo screen without a share layer")
	var s0 := ph.shares
	if not share.is_empty():
		await A.tap(A.centre_of(share))
	TestLib.check(ph.shares == s0, "a finger finds no dead SHARE button")
	ph.end()
	PhotoMode.dir_override = ""
	for f in DirAccess.get_files_at(PHOTO_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_DIR.path_join(f)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_DIR))
