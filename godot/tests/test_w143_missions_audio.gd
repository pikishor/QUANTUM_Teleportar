extends RefCounted
## Wave 143 missions and audio. Run: tools/test.sh tests/test_w143_missions_audio.gd
##   A1 amped blasts stack layers by radius (sub thump, tail, debris, collapse, echo) and a bigger blast stacks more
##   A2 a big blast surges the music: perc and bass rise above the state's mix, then fade back
##   A3 the surge fades by itself even where no score plays (it stuck at its last value in the w143 proof run)
##   A4 an amped blast's shock wave is a flat voice scaled by radius and distance (the proof run heard an 18 m blast at 30 m quieter than a grenade at 18 m)
##   M1 every board type carries a story hook in its brief and offer
##   M2 a streak of finished missions pays more (capped)
##   M3 tier 1 patrols can roll a patrol-captain objective (varied recipe)


func run(host: Node) -> void:
	var n_small := WeaponAudio.blast_recipe(3.0).size()
	var n_mid := WeaponAudio.blast_recipe(10.0).size()
	var n_big := WeaponAudio.blast_recipe(30.0).size()
	TestLib.check(n_small == 0 and n_mid >= 2 and n_big >= 6 and n_big > n_mid, "A1 layers by radius: %d %d %d" % [n_small, n_mid, n_big])
	var before := WeaponAudio.layers_played
	WeaponAudio.explosion(Vector3(2, 0, 2), 30.0)
	TestLib.check(WeaponAudio.layers_played - before == n_big, "A1 explosion plays its layers")
	TestLib.check(WeaponAudio.blast_pressure_db(18.0, 30.0) > WeaponAudio.blast_pressure_db(12.0, 30.0) and WeaponAudio.blast_pressure_db(18.0, 20.0) == 0.0
		and WeaponAudio.blast_pressure_db(30.0, 400.0) == -24.0 and WeaponAudio.blast_pressure_db(4.0, 5.0) == -INF, "A4 the shock wave scales with the radius and the distance")
	var pr0 := WeaponAudio.pressure_played
	WeaponAudio.explosion(Vector3(30, 0, 0), 18.0)
	TestLib.check(WeaponAudio.pressure_played == pr0 + 1, "A4 a big blast plays its flat shock wave")
	WeaponAudio.explosion(Vector3(30, 0, 0), 6.0)
	TestLib.check(WeaponAudio.pressure_played == pr0 + 1, "A4 a small blast keeps its positional thump")
	Sfx._surge = 0.0                              # the blast above already surged it
	Sfx.set_music_state(&"explore", true)
	var perc0 := Sfx.stem_target_db(3)
	var bass0 := Sfx.stem_target_db(2)
	Sfx.combat_surge(1.0)
	TestLib.check(Sfx.stem_target_db(3) > perc0 + 20.0 and Sfx.stem_target_db(2) > bass0 + 2.0, "A2 surge lifts the mix (perc %.1f -> %.1f, bass %.1f -> %.1f)" % [perc0, Sfx.stem_target_db(3), bass0, Sfx.stem_target_db(2)])
	Sfx._step_surge(30.0)
	TestLib.check(absf(Sfx.stem_target_db(3) - perc0) < 0.01, "A2 surge fades back")
	Sfx.combat_surge(1.0)
	await host.get_tree().create_timer(0.5).timeout          # the Sfx autoload's own frames, music or not (tools run without the score): the surge must not stick
	TestLib.check(Sfx.surge() < 1.0, "A3 the surge fades in the autoload's own frames (%.2f)" % Sfx.surge())
	var b := MissionBoard.new()
	host.add_child(b)
	var all_hooks := true
	for t: StringName in MissionBoard.TYPES:
		all_hooks = all_hooks and str(MissionBoard.HOOKS.get(t, "")) != ""
	TestLib.check(all_hooks, "M1 every type has a hook")
	b.rng.seed = 7
	var o := b.build(&"patrol", Vector3.ZERO)
	TestLib.check(str(o.get("hook", "")) != "" and str(o["brief"]).contains(str(o["hook"])), "M1 offer carries the hook")
	b.streak = 0
	var b0 := b.streak_bonus()
	b.streak = 3
	var b3 := b.streak_bonus()
	b.streak = 40
	TestLib.check(b0 == 0.0 and absf(b3 - 0.3) < 0.001 and b.streak_bonus() <= MissionBoard.STREAK_MAX + 0.0001, "M2 streak bonus 0 / 0.3 / capped")
	var seen := false
	for i in 40:
		var r := RandomNumberGenerator.new()
		r.seed = i
		for st: Dictionary in MissionBoardSteps.steps(&"patrol", 1, r):
			if str(st["text"]).contains("CAPTAIN"):
				seen = true
	TestLib.check(seen, "M3 captain variant exists at tier 1")
	b.queue_free()
