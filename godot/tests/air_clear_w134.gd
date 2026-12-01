extends RefCounted
## w134-world (OWNER ROUND 9 item 2: "from above it looks very hazy not clear"). The real main scene at 844x390, Game.force_touch, reward cards on (CrateReveal._quiet = 0);
## the hero takes off by REAL fingers (JUMP, FLY, JUMP held to climb, the stick forward: InputEventScreenTouch / InputEventScreenDrag through Input.parse_input_event) and
## climbs to about 150 m, once over the city and once over the forests of the west, on LOW then MED. Checked at that height:
##   1. the haze: the ground 2.5 times the height away (what a pilot looks at) keeps at least 60 % of its colour (Godot's exponential fog: exp(-density * d));
##      the far horizon still fades (5 km keeps at most 15 %)
##   2. the city is whole from the air: the buildings' window (city_stream.gd) reaches past the ground the camera sees at that height (no empty lots in view)
##   3. the forest from the air: tree impostors are drawn (half their pixels or more) beyond the ground range of the impostors (r2 + 30 m from the hero), and each of them
##      has its top card (seen from above the crossed cards are edge-on)
## W134H_OLD=1 W134V_OLD=1 give the old haze, window and impostors: all three fail.
## Body of tests/test_air_clear_w134.gd (LOW) and tests/test_air_clear_w134_b.gd (MED).

const F := preload("res://tests/w116_fingers.gd")
const ALT := 150.0
const ALT_HIGH := 400.0
const SUN_HOURS := [7.5, 9.0, 12.0, 15.0, 17.0]
const ROOF_ALBEDO := 0.3                                     ## a roof's linear albedo (concrete, tar, gravel)
const SKY_AMB := 0.35                                        ## the sky light on a roof, in sun-energy units
const VEIL_MAX := 0.25                                       ## at most this share of a roof pixel 2.5 heights away is haze light

var tiers := [0]
var high := false                                            ## w135-polish: on up to ALT_HIGH over the city at every sun height (the forest part is skipped)
var host: Node
var tree: SceneTree
var fg
var p: Player


func _f(n: int) -> void:
	for i in n:
		await tree.physics_frame


func run(h: Node) -> void:
	host = h
	tree = h.get_tree()
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(10)
	var old_size := tree.root.size
	tree.root.size = Vector2i(844, 390)
	Game.state = &"play"
	CrateReveal._quiet = 0                                  # as on a phone: reward cards are allowed
	p = Game.player as Player
	(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	TestMode.set_weather("CLEAR")
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(12.0)
	WeaponDefs.hero_mode = true                             # set-up: the snake flight is open (HERO MODE)
	fg = F.new(host)
	if fg.tc != null:
		fg.tc.controls_on = true
	for tier in tiers:
		Game.set_quality(tier)
		var tag := "LOW" if tier == 0 else "MED"
		# over the city (heading north-west from the east side)
		await _climb(Vector3(700.0, 0.0, 700.0), PI * 0.25)
		var cam := tree.root.get_viewport().get_camera_3d()
		var alt := cam.global_position.y - maxf(TerrainHeight.height_at(cam.global_position.x, cam.global_position.z), 0.0)
		var dens := _density()
		var near_clear := exp(-dens * alt * 2.5)
		var far_clear := exp(-dens * 5000.0)
		print("%s city: camera %.0f m over the ground, fog density %.5f: %.0f %% clear at %.0f m, %.0f %% at 5 km" % [tag, alt, dens, near_clear * 100.0, alt * 2.5, far_clear * 100.0])
		TestLib.check(alt > ALT * 0.8, "%s: the fingers flew the hero up over the city (%.0f m)" % [tag, alt])
		TestLib.check(near_clear >= 0.6, "[old fails] %s over the city at %.0f m: the ground %.0f m away keeps %.0f %% of its colour (>= 60)" % [tag, alt, alt * 2.5, near_clear * 100.0])
		TestLib.check(far_clear <= 0.15, "%s: the far horizon (5 km) still fades (%.0f %% clear)" % [tag, far_clear * 100.0])
		var reach := 1.0e9
		for fam in city._stream.families:
			if String(fam.name).begins_with("Buildings_"):
				reach = minf(reach, fam.fade_end() * Stream_FADE())
		var need := sqrt(maxf(0.0, pow(alt * 3.5, 2.0) - alt * alt))  # the ground the camera sees up to about 3.5 heights away (horizontal)
		print("%s city: buildings drawn whole to %.0f m from the camera (needed %.0f m)" % [tag, reach, need])
		TestLib.check(reach >= need, "[old fails] %s: the city's buildings are whole as far as the camera sees the ground from %.0f m (%.0f >= %.0f m)" % [tag, alt, reach, need])
		# w135-polish: the city's roofs read at every sun height, from 150 m and from 400 m
		await _sun_hours(tag, city)
		if not high:
			city.day_night.set_hour(12.0)
		for i in (3600 if high else 0):
			await _f(1)
			p.snake.energy = SnakePower.max_energy()
			if not fg.held.has(1):
				fg.press(1, &"jump")                             # on up to 400 m by the finger on JUMP
			if p.global_position.y - maxf(TerrainHeight.height_at(p.global_position.x, p.global_position.z), 0.0) >= ALT_HIGH:
				break
		if high:
			await _f(20)
			await _sun_hours(tag, city)
			city.day_night.set_hour(12.0)
			fg.up_all()
			await _f(5)
			continue                                             # (tests/test_air_city_w135*.gd: the city only)
		# over the forest of the west (heading north)
		await _climb(Vector3(-2440.0, 0.0, -560.0), 0.0)
		var vw := VegetationWorld.instance
		var far_n := 0
		var top_ok := true
		if vw != null:
			for i in 60:
				await _f(1)                                  # a refill or two at this height
			var s: Dictionary = vw._slots.get("imp", {})
			if not s.is_empty() and int(s["n"]) > 0:
				var mm: MultiMesh = s["mm"]
				var buf := mm.buffer
				var im := (s["mi"] as MultiMeshInstance3D).material_override as ShaderMaterial
				var keep := float(im.get_shader_parameter(&"grow_keep"))
				var ak := float(im.get_shader_parameter(&"air_k"))
				var am := float(im.get_shader_parameter(&"air_max"))
				var r2 := float(VegetationWorld.TIERS[tier]["r2"])
				for k in int(s["n"]):
					var o := k * 16
					var d := Vector2(buf[o + 3] - vw.eye.x, buf[o + 11] - vw.eye.z).length()
					var shift := minf(vw.eye_alt * ak, am) * (1.0 - buf[o + 12] / keep) if ak > 0.0 and buf[o + 12] <= keep else 0.0
					var de := sqrt(d * d + vw.eye_alt * vw.eye_alt) if not VegetationWorld.OLD_W134 else d
					if d > r2 + 30.0 and VegetationWorld.shown(buf[o + 13], de, buf[o + 15], shift) >= 0.5:
						far_n += 1
				print("   imp n %d eye_alt %.0f air_k %.2f air_max %.0f keep %.2f job air %s" % [int(s["n"]), vw.eye_alt, ak, am, keep, vw._job_tier().get("air")])
		var imm := LandKit.material_for("imp")
		top_ok = imm != null and float(imm.get_shader_parameter(&"top_on")) > 0.5
		print("%s forest: %d tree impostors drawn beyond the ground range, the impostor has a top card: %s" % [tag, far_n, top_ok])
		TestLib.check(far_n >= 50, "[old fails] %s: from %.0f m the forest is drawn beyond the impostors' ground range (%d trees)" % [tag, ALT, far_n])
		TestLib.check(top_ok, "[old fails] %s: the far trees have a card seen from above" % tag)
		fg.up_all()
		await _f(5)
	WeaponDefs.hero_mode = false
	CrateReveal._quiet = -1
	tree.root.size = old_size
	Game.state = &"menu"
	main.queue_free()
	await _f(3)


## w135-polish (critic w134: "LOW: the city milky from 150 / 400 m at some sun angles, roofs only as neon outlines"). At each hour of SUN_HOURS (the real DayNight, the real sun
## light and the real Environment the game set for this camera height): a roof 2.5 heights away shows ROOF_ALBEDO x (sun energy x the sun's height + SKY_AMB) of light through the haze
## (1 - f) and the haze adds f x its own light (the fog colour, linear, x its energy), f = 1 - exp(-density x d). The VEIL, the haze's share of that pixel, is at most VEIL_MAX at
## every hour [old fails: the haze kept its noon light while the low sun of the morning and the evening lit the roofs a third as much: 0.39-0.46].
func _sun_hours(tag: String, city: City) -> void:
	var cam := tree.root.get_viewport().get_camera_3d()
	var alt := cam.global_position.y - maxf(TerrainHeight.height_at(cam.global_position.x, cam.global_position.z), 0.0)
	var worst := 0.0
	var rows: Array[String] = []
	for hr: float in SUN_HOURS:
		city.day_night.set_hour(hr)
		await _f(4)                                              # the Weather's haze for this camera and hour
		var env := tree.root.get_viewport().world_3d.environment
		var sun: DirectionalLight3D = city.sun
		var dens := _density()
		var d := alt * 2.5
		var f := 1.0 - exp(-dens * d)
		var fogc := env.fog_light_color.srgb_to_linear()
		var lf := fogc.get_luminance() * env.fog_light_energy
		var up := maxf(sun.global_transform.basis.z.y, 0.0)     # the sun's height (the light travels along -Z of its node)
		var lr := ROOF_ALBEDO * (sun.light_energy * up + SKY_AMB)
		var veil := f * lf / maxf(f * lf + (1.0 - f) * lr, 1.0e-6)
		worst = maxf(worst, veil)
		rows.append("%.1f h: sun %.2f x %.2f, haze %.0f %% light %.3f, roof %.3f, veil %.2f" % [hr, sun.light_energy, up, f * 100.0, lf, lr, veil])
	for r in rows:
		print("   %s %.0f m: %s" % [tag, alt, r])
	TestLib.check(alt > ALT * 0.8 and worst <= VEIL_MAX, "[old fails] %s over the city at %.0f m: the roofs read at every sun height (haze veil at most %.2f, worst %.2f)" % [tag, alt, VEIL_MAX, worst])


static func Stream_FADE() -> float:
	return 0.75                                              # city_stream.gd FADE_START: a building starts to sink at 75 % of the window


func _density() -> float:
	var env := tree.root.get_viewport().world_3d.environment
	return env.fog_density if env != null and env.fog_enabled else 0.0


## Put the hero on the ground at `at` facing `yaw`, take off by finger (JUMP, FLY) and climb with JUMP held and the stick forward until ALT m over the ground.
func _climb(at: Vector3, yaw: float) -> void:
	fg.up_all()
	at.y = TerrainHeight.height_at(at.x, at.z) + 1.0
	for i in 4:
		p.teleport_to(at)
		p.velocity = Vector3.ZERO
		await _f(8)
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, -0.25)
	await _f(30)
	var fly_ok := false
	for k in 3:
		fg.press(1, &"jump")
		for i in 40:
			await _f(1)
			if fg.button(&"fly") != Vector2.INF:
				break
		fg.up(1)
		fly_ok = fg.press(2, &"fly")
		if fly_ok:
			break
		await _f(40)
	await _f(6)
	fg.up(2)
	TestLib.check(fly_ok, "a finger on FLY takes off")
	fg.press(1, &"jump")
	fg.stick(Vector2(0.0, -0.3))
	for i in 2400:
		await _f(1)
		p.snake.energy = SnakePower.max_energy()
		if p.global_position.y - maxf(TerrainHeight.height_at(p.global_position.x, p.global_position.z), 0.0) >= ALT:
			break
	fg.stick(Vector2.ZERO)
	for i in 20:                                             # hover: JUMP tapped to hold the height
		p.snake.energy = SnakePower.max_energy()
		await _f(1)
