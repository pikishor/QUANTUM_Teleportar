extends RefCounted
## w137 integration: the snake hints (TAP SNAKE TO ZIP UP ...) wait SnakeMissionDirector.HINT_DELAY seconds of play of THIS game. The director's play clock ran on over the whole
## session, so after RESET PROGRESS + NEW GAME the first hint came in the first quarter second of the fresh game and wrote user://snake_traversal.cfg again (test_missions_w137 #15
## "no side file left" failed about 1 run in 5 in the w137 suite). Real main scene, phone HUD. Run: tools/test.sh tests/test_w137_integration_hints.gd

const TIMEOUT_SECONDS := 120
const Lib := preload("res://tests/w120_reach_lib.gd")
const SAVE := "user://w137_hints_save.cfg"

var L: Lib


func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	var prog := Game.progress as Progress
	for f: String in [SAVE, SAVE + ".bak", SAVE + ".old"] + ProfileFiles.SIDE:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	prog.path = SAVE
	Game.start_new_game()
	await L.f(10)
	var dir := L.p.snake.director
	TestLib.check(dir != null, "the hero's snake has its mission director")
	if dir == null:
		await L.finish()
		return
	# a long session before: far more play than HINT_DELAY, every hint of the old profile seen
	dir._play_t = SnakeMissionDirector.HINT_DELAY + 300.0
	dir._hint_t = 0.0
	Game.state = &"menu"
	prog.reset_progress()
	Game.start_new_game()
	await L.secs(2.0)
	dir = L.p.snake.director
	TestLib.check(dir.hints_shown.is_empty() and not FileAccess.file_exists("user://snake_traversal.cfg"),
		"RESET PROGRESS + NEW GAME: no snake hint in the first 2 s of the fresh game (shown %s, side file %s)" % [str(dir.hints_shown), FileAccess.file_exists("user://snake_traversal.cfg")])
	# the hints themselves still come once the fresh game has been played for HINT_DELAY (the same spot, the same hero)
	dir._play_t = SnakeMissionDirector.HINT_DELAY - 0.1
	await L.secs(1.5)
	TestLib.check(not dir.hints_shown.is_empty() and FileAccess.file_exists("user://snake_traversal.cfg"),
		"after HINT_DELAY of play in the fresh game the first hint shows and is saved (shown %s, snake hint %s)" % [str(dir.hints_shown), str(L.p.snake.hint)])
	for f: String in [SAVE, SAVE + ".bak", SAVE + ".old"] + ProfileFiles.SIDE:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await L.finish()
