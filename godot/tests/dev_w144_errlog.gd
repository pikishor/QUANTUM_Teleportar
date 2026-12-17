extends RefCounted
## w144-polish DEV PROBE (not a suite test): boots the real phone scene, runs a few short steps (D_STEPS=idle,newgame,continue,veh,blast) and prints every engine
## error with the step it came in (OS.add_logger). Used to trace "Parameter material is null" and the exit errors under the real renderer:
##   xvfb-run -a -s "-screen 0 844x390x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 844x390 --path . res://tests/runner.tscn -- --test=res://tests/dev_w144_errlog.gd --timeout=900

const TIMEOUT_SECONDS := 900
const Audit := preload("res://tests/touch_audit_lib.gd")


class ErrLog extends Logger:
	var step := "boot"
	var n := 0
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		n += 1
		var bt := ""
		for b in script_backtraces:
			bt += " | " + b.format()
		print("ERRLOG[%s] %s %s:%d %s %s%s" % [step, function, file, line, code, rationale, bt])
	func _log_message(_message: String, _error: bool) -> void:
		pass


func run(h: Node) -> void:
	var lg := ErrLog.new()
	OS.add_logger(lg)
	var A := Audit.new()
	var ok := await A.boot(h, "w144err")
	TestLib.check(ok, "boot")
	var steps := (OS.get_environment("D_STEPS") if OS.get_environment("D_STEPS") != "" else "idle").split(",")
	for s in steps:
		lg.step = s
		print("ERRLOG step %s (errors so far %d, orphans %d)" % [s, lg.n, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
		match s:
			"idle":
				await A.frames(60)
			"newgame":
				Game.start_new_game()
				await A.frames(60)
			"save":
				(Game.progress as Progress).add_credits(4321)
				(Game.progress as Progress).started = true
				print("ERRLOG saved: ", (Game.progress as Progress).save_file())
				await A.frames(10)
			"abort":
				Game.state = &"paused"
				await A.frames(4)
				print("ERRLOG abort pressed: ", A.hud.press_button(&"menu"))
				await A.frames(60)
			"continue":
				A.hud._has_save = true
				print("ERRLOG continue pressed: ", A.hud.press_button(&"continue"), " state ", Game.state)
				await A.frames(90)
			"car":
				var vm := Game.vehicles as VehicleManager
				var pp: Vector3 = Game.player.global_position
				vm._fixed_n += 1
				var car := vm.spawn_parked(&"sedan", pp + Vector3(3, 0.3, 0), 0.0)
				vm._count_fixed()
				await A.frames(10)
				if car != null:
					vm.enter(car)
					await A.frames(60)
					vm.exit_vehicle()
				await A.frames(30)
			"blast":
				var at: Vector3 = Game.player.global_position + Vector3(0, 0, -18)
				var vm2 := Game.vehicles as VehicleManager
				vm2._fixed_n += 1
				vm2.spawn_parked(&"sedan", at + Vector3(5, 0.3, 0), 0.0)
				vm2._count_fixed()
				await A.frames(10)
				for bid in [&"ord_tank_he", &"ord_air_qbomb"]:
					Game.explode(at, 8.0, {"blast": bid, "by_hero": true})
					await A.frames(90)
			"deploy":
				print("ERRLOG deploy 1: ", A.hud.press_button(&"deploy"), " state ", Game.state)
				await A.frames(10)
				if Game.state == &"menu":
					print("ERRLOG deploy 2: ", A.hud.press_button(&"deploy"), " state ", Game.state)
				await A.frames(90)
			"veh":
				var vm := h.get_tree().root.find_child("VehicleManager", true, false)
				print("ERRLOG vm ", vm)
				await A.frames(60)
	lg.step = "end"
	_dump_orphans()
	print("ERRLOG end: errors %d orphans %d" % [lg.n, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	lg.step = "exit"


func _dump_orphans() -> void:
	var counts := {}
	for id in Node.get_orphan_node_ids():
		var o := instance_from_id(id) as Node
		if o == null:
			continue
		var key := "%s name=%s script=%s children=%d" % [o.get_class(), o.name, (o.get_script().resource_path if o.get_script() else ""), o.get_child_count()]
		counts[key] = int(counts.get(key, 0)) + 1
	for k in counts:
		print("ORPHAN x%d %s" % [counts[k], k])
