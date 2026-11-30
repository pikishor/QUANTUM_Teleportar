extends RefCounted
## w133-fixes probe: does a finger on RELOAD always reach the weapon? (fast tap vs held tap, time scales)
const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit

func run(h: Node) -> void:
	A = Audit.new()
	Sfx.muted = true
	await A.boot(h, "w133c")
	var p := Game.player as Player
	var pw := p.weapon
	DemoMode._grant_all(Game.progress as Progress)
	await A.to_root(&"play")
	TestMode.reset_toggles()
	TestMode.god = true
	await A.frames(4)
	var rb := A.centre_of(A.hud_button("reload"))
	for ts in [1.0, 4.0]:
		Engine.time_scale = ts
		for mode in ["fast", "held"]:
			var ok := 0
			var seen := 0
			var bad: Array = []
			for i in 60:
				pw.switch_to(&"scatter" if i % 2 == 0 else &"marksman", true)
				pw.swap_t = 0.0
				pw.reload_t = 0.0
				pw.ammo = pw.mag - 1
				pw.reserve = 50
				await A.pframes(2)
				var saw := false
				if mode == "fast":
					A.fast_tap(rb, 2)
				else:
					A.finger_down(rb, 2)
				for k in 4:
					await A.pframes(1)
					if Input.is_action_pressed(&"reload"):
						saw = true
				if mode == "held":
					A.finger_up(2)
				await A.frames(2)
				if saw:
					seen += 1
				if pw.reload_t > 0.0:
					ok += 1
				else:
					var rr := A.hud_button("reload")
					bad.append("NOW %s at %s wheel %s more %s card %s playing %s ids %s | %s rl %.2f ammo %d/%d swap %.2f inspect %.2f state %s dead %s" % [rr.get("rect"), rb, A.tc.wheel.is_open, A.tc.more_open, CrateReveal.is_showing(), Game.is_playing(), A.hud_ids(), pw.current, pw.reload_t, pw.ammo, pw.mag, pw.swap_t, pw.inspect_t, Game.state, p.is_dead()])
			print("CHIP ts %.0f %s: reload %d/30, action seen %d/30 %s" % [ts, mode, ok, seen, str(bad.slice(0, 3))])
	Engine.time_scale = 1.0
	await A.shutdown()
