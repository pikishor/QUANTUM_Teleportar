extends "res://tests/test_hunters_w130_b.gd"
## w130-hunters, plan line 130 "ENEMIES THAT FIND YOU", part D (split out of part B by the w130-integrator: part B alone took 130 s of its 140 s and timed out under any load).
## Real scene, real fingers (tests/hunters_w130_lib.gd). One hunter down a side street sees the hero at a crossing; the hero runs round the corner with the left thumb and on along the
## cross street. While the hunters have lost him (their shared knowledge, Hunters.seen / lkp) the hunter must head for where he was last known, then find him again within FIND_S s.
## Run: tools/test.sh tests/test_hunters_w130_d.gd


func run(h: Node) -> void:
	L = Lib.new()
	await L.setup(h)
	await _lose_and_regain()
	TestLib.check(regain_checked, "one of the three corners gave a lost phase to measure the regain on (%d lost-search samples)" % samples)
	# w130-ci-apk: moved here from part B (same claim, same threshold): round the corner the last-seen spot and the hero lie in different directions from the hunter
	TestLib.check(samples >= 8 and to_lkp > to_hero, "[old fails] out of sight the hunters go where he was last seen, not through the walls at him (cos to last-seen %.2f, to hero %.2f, %d samples)" \
			% [to_lkp / maxf(samples, 1), to_hero / maxf(samples, 1), samples])
	await L.teardown()
