extends RefCounted
## Wave 143 mission payoff, played with a finger on the real main scene at 844x390 (tests/touch_audit_lib.gd: real InputEventScreenTouch, no press functions).
##   T1 a finger on a Mission Board card starts the job and the job's story hook is said the moment it starts
##   T2 the job done: the result card opens by itself and carries the story outcome (what the job did to the Vael)
##   T3 a finger on NEXT closes the card
##   T4 a second job in a row: the card shows the streak and the next job's extra pay; the completion cue and the music surge play
## Run: tools/test.sh tests/test_w143_payoff_touch.gd   (fails on the wave 142 code: no hook toast, no outcome, no streak on the card)

const Audit := preload("res://tests/touch_audit_lib.gd")
var a
var msgs: Array[String] = []


func run(h: Node) -> void:
	a = Audit.new()
	var ok: bool = await a.boot(h, "w143pay")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		await a.shutdown()
		return
	var was_card := ResultCard.enabled
	ResultCard.enabled = true
	var board := (Game.missions as Missions).board
	board.set_take_over(true)
	board.auto_open = false
	Game.message.connect(func(t: String, _s: float) -> void: msgs.append(t))
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	await a.frames(10)
	board.first_pending = false                           # checker: the new game's FIRST JOB would start by itself after round 0 and the test's abandon() of it would (rightly) reset the streak
	var rc := a.node_of("ResultCard") as ResultCard
	for round_i in 2:
		if board.is_running():
			board.abandon()
		(Game.missions as Missions).campaign.abort()
		board.state = &"idle"
		if round_i == 0:
			board.streak = 0                              # round 0: no streak yet
		else:
			TestLib.check(board.streak == 1, "T4 the first finished job left a streak of 1 by itself (%d)" % board.streak)      # checker: earned by round 0, not set by the test
		board.generate()
		await a.frames(2)
		Game.state = &"paused"
		a.hud.open_board()
		await a.frames(8)
		msgs.clear()
		var o: Dictionary = board.offers[0] if not board.offers.is_empty() else {}
		var tapped: bool = await _tap_menu("board_pick_0")
		await a.frames(6)
		TestLib.check(tapped and board.is_running(), "T1 round %d: a finger on the first card starts the job (%s)" % [round_i, str(o.get("title", ""))])
		var hook := str(o.get("hook", ""))
		var said := false
		for t in msgs:
			said = said or (hook != "" and t.contains(hook))
		TestLib.check(hook != "" and said, "T1 round %d: the story hook is said at the start: '%s'" % [round_i, hook])
		await a.tree.create_timer(3.0).timeout             # a job takes a while: the start cue has rung out before the payoff
		var before_cue := Sfx.started(&"mission_complete")
		var k := (Game.missions as Missions).campaign
		k.chapter_completed.emit(k.chapter())             # the job's last step is done (the runner's own signal: the reward hook pays it, the board settles it)
		var paid: Dictionary = board.last_result.duplicate()     # what the board paid, read the moment the job settled
		var opened: bool = await a.until(func() -> bool: return rc != null and rc.is_open, 1500)
		TestLib.check(opened, "T2 round %d: the result card opens by itself" % round_i)
		if not opened:
			break
		TestLib.check(rc.outcome_text() != "" and rc.outcome_text() == str(MissionBoard.OUTCOMES.get(o.get("type", &""), "?")), "T2 round %d: the card tells the story outcome: '%s'" % [round_i, rc.outcome_text()])
		var want_pay := int(o.get("reward", 0)) + int(round(float(int(o.get("reward", 0))) * MissionBoard.STREAK_STEP * float(round_i)))
		TestLib.check(int(paid.get("reward", -1)) == want_pay and bool(paid.get("ok", false)), "T4 round %d: the job paid its offer plus %d%% streak pay (%d, want %d)" % [round_i, round_i * 10, int(paid.get("reward", -1)), want_pay])
		if round_i == 1:
			TestLib.check(rc.streak_text().contains("STREAK x2"), "T4 the second job in a row shows the streak: '%s'" % rc.streak_text())
			TestLib.check(Sfx.started(&"mission_complete") > before_cue, "T4 the completion cue played")
			TestLib.check(Sfx.surge() > 0.2, "T4 the score surges on the payoff (%.2f)" % Sfx.surge())
		else:
			TestLib.check(rc.streak_text() == "", "T2 a first job shows no streak")
		await a.frames(4)
		await a.tap(rc.next_rect().get_center())
		await a.frames(4)
		TestLib.check(not rc.is_open, "T3 round %d: a finger on NEXT closes the card" % round_i)
		if a.hud._board_open:
			await _tap_menu("board_back")
			await a.frames(4)
		Game.state = &"play"
	ResultCard.enabled = was_card
	await a.shutdown()


## A finger on a drawn menu button of the HUD (the board's cards, BACK): false when it is not on screen.
func _tap_menu(id: String) -> bool:
	var c: Dictionary = a.find(a.hud_controls(), id)
	if c.is_empty():
		return false
	await a.tap(a.centre_of(c))
	return true
