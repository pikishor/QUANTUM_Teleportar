extends RefCounted
## w149 integration: the first seconds of a NEW GAME. The resets inside Progress.new_campaign() ran the achievements while the profile was half wiped: on a fresh
## profile ARSENAL ("own 3 weapons": the seven starters) paid twice and the title said "LEVEL 2 · SKILL POINT READY" to a player who then stood in the city at level 1.
## Run: tools/test.sh tests/test_w149_new_game_payout.gd
const TIMEOUT_SECONDS := 30


func run(host: Node) -> void:
	var p := Progress.new()
	host.add_child(p)
	p.autosave_enabled = false
	p.achievements.enabled = true                                     # as in the real game (off under tools and tests)
	var said: Array[String] = []
	var hear := func(text: String, _s: float) -> void: said.append(text)
	Game.message.connect(hear)
	p.new_campaign()
	Game.message.disconnect(hear)
	var arsenal := said.filter(func(t: String) -> bool: return t.contains("ARSENAL")).size()
	var level_up := said.filter(func(t: String) -> bool: return t.contains("SKILL POINT READY")).size()
	TestLib.check(arsenal == 1, "[old fails] a new game announces ARSENAL once, not twice (%d: %s)" % [arsenal, said])
	TestLib.check(level_up == 0 and SkillTree.level() == 1, "no level-up is announced that the player does not have (%d, level %d)" % [level_up, SkillTree.level()])
	TestLib.check(p.credits == 150, "[old fails] it pays once: %d credits" % p.credits)
	TestLib.check(p.achievements.enabled and p.achievements.is_done(&"arsenal_3"), "the achievement is still earned")
	p.queue_free()
