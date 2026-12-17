extends RefCounted
## Wave 143 proof bot: the real game at phone size, a Mission Board job from offer to payoff, two amped blasts and a second job for the streak. Every event is printed with its
## game second (W143EVENT name t) so tools/audio/w143_audio_proof.py can cut the WAV that Movie Maker records (the score, the blast layers, the payoff cue) at the same moments.
##   tools/w143_proof.sh <out_dir>     (wraps tools/bot.sh with --write-movie and --fixed-fps 30; frames + WAV + the analysis land in out_dir)

const FPS := 30.0
var _out := ""
var _hud: Hud
var _board: MissionBoard
var _f := 0                     ## frames since the bot took over
var _ready_done := false
var _plan: Array = []           ## [frame, method]
var _pi := 0
var _shots_due: Array = []      ## [frame, name]


func _init() -> void:
	_out = OS.get_environment("W143_OUT")


func step(_t: float, _dt: float) -> bool:
	if not _ready_done:
		var n := Engine.get_main_loop() as SceneTree
		_hud = n.get_first_node_in_group(&"hud") as Hud
		if _hud == null or Game.player == null or Game.missions == null:
			return false
		for a in n.root.find_children("*", "AutoQuality", true, false):
			(a as AutoQuality).enabled = false
		DirAccess.make_dir_recursive_absolute(_out)
		_hud.settings = UiSettings.new("user://bot_w143.cfg")
		_hud.touch.controls_on = true
		ResultCard.enabled = true
		_board = (Game.missions as Missions).board
		_board.set_take_over(true)
		_board.auto_open = false
		Game.start_new_game()
		Sfx.play_music()                 # what main.gd does in the real game (tools and bots stay silent unless they ask): the score and the city beds are part of the proof
		if Game.story != null:
			(Game.story as Story).skip_cards()
		(Game.player as Player).hp = 100.0
		_ready_done = true
		var s := func(sec: float) -> int: return int(sec * FPS)
		_plan = [
			[s.call(3.0), "_explore"],          # 3..8 s: the calm explore score (the baseline the surge is measured against)
			[s.call(8.0), "_open_board"],
			[s.call(10.0), "_accept"],
			[s.call(13.0), "_blast_small"],
			[s.call(27.0), "_blast_huge"],    # 14 s apart: the grenade's fire has burnt down, so each blast is measured against the same calm mix
			[s.call(40.0), "_complete"],
			[s.call(48.0), "_next"],
			[s.call(50.0), "_accept"],
			[s.call(54.0), "_complete"],
			[s.call(62.0), "_quit"],
		]
		return false
	_f += 1
	(Game.player as Player).hp = maxf((Game.player as Player).hp, 60.0)
	for i in range(_shots_due.size() - 1, -1, -1):
		if _f >= int(_shots_due[i][0]):
			var nm := String(_shots_due[i][1])
			_hud.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
			print("W143SHOT ", nm, " t=%.2f" % (_f / FPS))
			_shots_due.remove_at(i)
	while _pi < _plan.size() and _f >= int(_plan[_pi][0]):
		var m := String(_plan[_pi][1])
		_pi += 1
		print("W143EVENT ", m, " t=%.2f" % (_f / FPS), " music=", Sfx.music_state, " playing=", Sfx.is_music_playing(), " surge=%.2f" % Sfx.surge())
		if m == "_quit":
			_hud.get_tree().quit()
			return true
		call(m)
	return false


func _shot(after_s: float, nm: String) -> void:
	_shots_due.append([_f + int(after_s * FPS), nm])


func _explore() -> void:
	Sfx.set_music_state(&"explore", true)
	_shot(1.0, "00_explore")


func _open_board() -> void:
	if _board.is_running():
		_board.abandon()
	(Game.missions as Missions).campaign.abort()
	_board.state = &"idle"
	_board.generate()
	Game.state = &"paused"
	_hud.open_board()
	_shot(0.7, "01_board_story_hooks")


func _accept() -> void:
	Game.state = &"play"
	if _board.offers.is_empty():
		_board.generate()
	var o: Dictionary = _board.offers[0]
	print("W143OFFER ", o.get("title", ""), " | ", o.get("hook", ""))
	_board.accept(0)
	_hud._text_t = 0.0
	_shot(0.6, "02_start_hook" if _board.streak == 0 else "06_second_job")


func _front(d: float) -> Vector3:
	var pl := Game.player as Node3D
	var cam := Game.camera
	var fwd := -cam.global_basis.z if cam != null else -pl.global_basis.z
	fwd.y = 0.0
	return pl.global_position + fwd.normalized() * d


func _blast_small() -> void:
	var r := BlastTable.apply(&"gr_frag", _front(18.0), null)
	print("W143BLAST small radius=", r.get("radius", "?"), " layers=", WeaponAudio.blast_recipe(float(r.get("radius", 0.0))).size(), " file=", WeaponAudio.last_blast)
	_shot(0.3, "03_blast_small")


func _blast_huge() -> void:
	var r := BlastTable.apply(&"ult_meteor", _front(30.0), null)
	print("W143BLAST huge radius=", r.get("radius", "?"), " layers=", WeaponAudio.blast_recipe(float(r.get("radius", 0.0))).size(), " file=", WeaponAudio.last_blast)
	_shot(0.25, "04_blast_huge")
	_shot(1.2, "04b_blast_huge_fire")


func _complete() -> void:
	var k := (Game.missions as Missions).campaign
	k.chapter_completed.emit(k.chapter())
	_shot(3.2, "05_payoff_card" if _board.streak <= 1 else "07_payoff_streak")


func _next() -> void:
	var rc := _hud.get_tree().get_first_node_in_group(&"result_card") as ResultCard
	if rc != null and rc.is_open:
		rc.tap(rc.next_rect().get_center())
	if _hud._board_open:
		_hud.press_button(&"board_back")
	Game.state = &"play"
	if _board.is_running():
		_board.abandon()
	(Game.missions as Missions).campaign.abort()
	_board.state = &"idle"
	_board.generate()
