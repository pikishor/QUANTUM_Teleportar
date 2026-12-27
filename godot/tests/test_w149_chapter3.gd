extends RefCounted
## w149-play STORY CHAPTER 3 (THE RELAY) with its set piece, played from its card to its outro by REAL fingers on the real city as a phone (844x390), not in god mode (EASY).
## Set-up (not play): a new game, LANDFALL and BORROWED WHEELS marked done, so the STORY card offers mission 3.
##   C1 PAUSE, MISSIONS and the STORY card by finger start THE RELAY
##   C2 [old fails] the relay spire stands, more than 25 m tall, over the hack node
##   C3 all three steps by play: the hack, the hold, the relay chief (his PHASE DOME broken by PULSE)
##   C4 [old fails] the giant eye opened over the spire, the spire struck the Vael, and on the last step the mast overloaded and came down
##   C5 paid: the result card opens after the fall and NEXT closes it; the story moves on to mission 4
##   C6 [old fails] the eye opening and the fall are each shown whole in a wide shot from down the street (from the hero's camera at its foot only the legs are seen)
## W149P_OLD=1 (no spire, no dome): C2, C4 and C6 fail. Frames: C_SHOTS=<dir> under xvfb, C_Q=0|1|2.
## Run: timeout 900 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/test_w149_chapter3.gd --timeout=600
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")
const Spire := preload("res://scripts/story/relay_spire.gd")
var _stats := {"spire_h": 0.0, "eye": false, "dome": false, "dome_broken": false, "watch": true, "look_eye": false, "look_fall": false}


## Watches the set piece while the finger player plays, takes the frames, and puts a finger on PULSE when the chief's dome is up and close.
func _watch(h: Node, w) -> void:
	var story: StoryRunner = (Game.missions as Missions).board.story
	var k: CampaignRunner = w._camp()
	var p := w.pr.L.p as Player
	var shot_eye := false
	while _stats["watch"]:
		await h.get_tree().create_timer(0.25, false).timeout
		var sp: Node3D = story.spire
		if is_instance_valid(sp):
			_stats["spire_h"] = maxf(float(_stats["spire_h"]), Spire.TOP)
			if sp.eye_open():
				_stats["eye"] = true
				if not shot_eye:
					shot_eye = true
					await h.get_tree().create_timer(1.3, false).timeout
					if sp.looking():
						_stats["look_eye"] = _in_view(sp.global_position + Vector3(0.0, Spire.EYE_AT, 0.0)) and _in_view(sp.global_position + Vector3(0.0, 1.0, 0.0))
					await w.shot("eye")
		var t := k.target as Drone if is_instance_valid(k.target) else null
		if t != null and t.dome and not t.dead:
			if not _stats["dome"]:
				_stats["dome"] = true
				await w.shot("dome")
			var L = w.pr.L
			if t.global_position.distance_to(p.global_position) < Pulse.RANGE - 2.0:
				var disc: Vector2 = L.fg.button(&"pulse")
				if disc != Vector2.INF:
					L.fg.down(7, disc)
					await h.get_tree().create_timer(0.15, false).timeout
					L.fg.up(7)
					if not t.dome:
						_stats["dome_broken"] = true
						await w.shot("dome_broken")


func _in_view(at: Vector3) -> bool:
	var cam := Game.player.get_viewport().get_camera_3d()
	return cam.is_position_in_frustum(at) and cam.global_position.distance_to(at) > 8.0


func run(h: Node) -> void:
	var w = await Lib.boot(h, "w149ch3")
	TestLib.check(w != null, "C0 the phone HUD")
	if w == null:
		return
	var L = w.pr.L
	var board := (Game.missions as Missions).board
	var prog := Game.progress as Progress
	board.set_story_acts(true)
	prog.story_finish("landfall")
	prog.story_finish("borrowed_wheels")
	await L.tp(Vector3(11.0, 0.5, 120.0), 0.0)
	var c0 := prog.credits
	var felled0: int = Spire.fallen
	var zaps0: int = Spire.zapped
	var started: bool = await w.m.start_job("board_story", "ch3_board")
	TestLib.check(started and board.story.running_id == "the_relay", "C1 PAUSE, MISSIONS and the STORY card by finger start THE RELAY (running '%s')" % board.story.running_id)
	if not started:
		w.close()
		return
	if Game.state != &"play":
		Game.state = &"play"
	TestLib.check(is_instance_valid(board.story.spire) and Spire.TOP > 25.0, "C2 [old fails] the relay spire stands over the node (%.0f m)" % Spire.TOP)
	_watch(h, w)
	var res: Dictionary = await w.play("ch3", float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 300.0)
	var sl: Array = res["step_list"]
	TestLib.check(bool(res["done"]) and sl.size() >= 3, "C3 all the steps by play: %s in %.0f game s, deaths %d, fails %s; chief's dome seen %s, broken by PULSE %s" % [str(sl), res["t"], res["deaths"], str(res["fail_list"]), _stats["dome"], _stats["dome_broken"]])
	for i in 8:
		await h.get_tree().create_timer(0.6, false).timeout
		var sp: Node3D = board.story.spire
		if is_instance_valid(sp) and sp.looking() and sp.state == &"falling" and sp.angle > 0.1:
			_stats["look_fall"] = _in_view(sp.global_position + Vector3(0.0, 6.0, 0.0))
		await w.shot("fall_%d" % i)
	_stats["watch"] = false
	TestLib.check(_stats["eye"] and Spire.zapped > zaps0 and Spire.fallen - felled0 == 1, "C4 [old fails] the eye opened %s, the spire struck %d times and its mast came down (%d)" % [_stats["eye"], Spire.zapped - zaps0, Spire.fallen - felled0])
	TestLib.check(_stats["look_eye"] and _stats["look_fall"], "C6 [old fails] both moments are SEEN whole from down the street: the eye opening %s, the fall %s" % [_stats["look_eye"], _stats["look_fall"]])
	var card: Dictionary = await w.payoff("ch3")
	TestLib.check(bool(res["done"]) and prog.credits > c0 and bool(card.get("open", false)) and bool(card.get("next", false)) and board.story.index() == 3,
		"C5 THE RELAY finished: +%d credits, card %s, story at mission %d (want 4 of 12)" % [prog.credits - c0, card.get("open", false), board.story.index() + 1])
	board.set_story_acts(false)
	w.close()
