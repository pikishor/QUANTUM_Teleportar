extends RefCounted
## w137 integration: the LOW perf gate (tools/perf_report.sh, limit 100 total draws, NOT raised) was over on the merged wave (102-104; the wave 136 code itself gave 99-101 from
## run to run). The canvas layers paid draw calls for texture switches that do not change a pixel:
##   * every text SIZE of a HUD frame came from its own glyph texture (a rasterised font caches per size): the UI faces are now multichannel SDF fonts, one glyph atlas for
##     every size, so all the text of a frame batches (staged LOW view: 21 -> 16 canvas draws);
##   * the minimap's disc / diamond / ring markers (and the HUD's sprites) came from three textures: they now come from ONE atlas (UiUtil.atlas), the same pixels.
## Every check fails on the code before (fonts rasterised per size, no atlas, no sprite_textures counter). Run: tools/test.sh tests/test_w137_integration_batching.gd

class StubPlayer extends Node3D:
	var hp := 100.0
	var max_hp := 100.0
	var energy := 100.0
	var max_energy := 100.0
	var vehicle: Node3D


class StubMissions extends Node:
	var total := 6
	var got := 2
	var cores: Array = []
	var pickups: Array = []
	func nearest_core(pos: Vector3) -> Dictionary:
		if cores.is_empty():
			return {}
		var cp: Vector3 = cores[0].pos
		return {pos = cp, dist = Vector2(cp.x - pos.x, cp.z - pos.z).length()}


class StubWorld extends Node3D:
	var building_rects: Array[Rect2] = [Rect2(-30, -30, 26, 26), Rect2(10, 10, 18, 18)]


func run(host: Node) -> void:
	_fonts()
	_atlas()
	await _minimap(host)


func _fonts() -> void:
	var f := UiUtil.font()
	var base: Font = (f as FontVariation).base_font if f is FontVariation else f
	TestLib.check(base is SystemFont and (base as SystemFont).multichannel_signed_distance_field,
		"the UI face is a multichannel SDF font: one glyph atlas for every text size (one canvas batch, not one draw per size)")
	var fb: Array = (base as SystemFont).fallbacks if base is SystemFont else []
	TestLib.check(fb.size() > 0 and fb[0] is SystemFont and (fb[0] as SystemFont).multichannel_signed_distance_field, "the Devanagari fallback (Hindi) is an MSDF face too")
	var d := UiUtil.devanagari_font() as SystemFont
	TestLib.check(d != null and d.multichannel_signed_distance_field, "UiUtil.devanagari_font() is MSDF")
	# One glyph atlas page must hold what a HUD shows: a glyph on a second page is a texture switch, so text that mixes pages breaks into a draw call per switch (with the
	# engine's default MSDF cell, 48 px + 16 px range, the LOW airfield run spilled onto a second page and its canvas went from 22 to 54 draws: heli 117 of 106).
	if base is SystemFont and (base as SystemFont).multichannel_signed_distance_field:
		var sf := base as SystemFont
		var ts := TextServerManager.get_primary_interface()
		var rid: RID = sf.get_rids()[0]
		var sz := Vector2i(sf.msdf_size, 0)
		var pages0 := ts.font_get_texture_count(rid, sz)                 # read BEFORE anything asks for a glyph (asking builds it)
		var t0 := Time.get_ticks_usec()
		for ch in "Wwgq0Ññ¿":
			ts.font_get_glyph_texture_idx(rid, sz, ts.font_get_glyph_index(rid, sz.x, ch.unicode_at(0), 0))
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		TestLib.check(pages0 >= 1 and ms < 8.0, "the UI face's glyphs are built when it is made (UiUtil.PREWARM: %d page(s) before any text, 8 glyphs then took %.1f ms): a first word in play never stalls a frame" % [pages0, ms])
		ts.font_render_range(rid, sz, 32, 127)                     # every printable ASCII glyph
		for ch in "ÁÉÍÓÚÑÜáéíóúñü¿¡·×°":                                  # and the Spanish ones
			ts.font_render_range(rid, sz, ch.unicode_at(0), ch.unicode_at(0) + 1)
		TestLib.check(ts.font_get_texture_count(rid, sz) == 1, "every ASCII and Spanish glyph of the UI face fits ONE atlas page (%d pages, MSDF %d px, range %d)" % [ts.font_get_texture_count(rid, sz), sf.msdf_size, sf.msdf_pixel_range])
		TestLib.check(sf.msdf_pixel_range >= 8, "the MSDF range (%d px) is at least twice the widest outline drawn with the UI face (the 4 px quality notice)" % sf.msdf_pixel_range)


func _atlas() -> void:
	var has := false
	for md: Dictionary in (UiUtil as GDScript).get_script_method_list():
		has = has or md["name"] == "atlas"
	var at: Texture2D = (UiUtil as GDScript).call(&"atlas") if has else null
	TestLib.check(at != null, "UiUtil.atlas(): the marker sprites in one texture")
	if at == null:
		return
	var img := at.get_image()
	var seen: Array[Rect2] = []
	for k: StringName in [&"disc", &"ring", &"diamond", &"star"]:
		var reg: Rect2 = (UiUtil as GDScript).call(&"atlas_region", k)
		var inside := reg.has_area() and Rect2(Vector2.ZERO, at.get_size()).encloses(reg)
		var apart := true
		for o in seen:
			apart = apart and not o.intersects(reg)
		seen.append(reg)
		TestLib.check(inside and apart, "%s has its own cell inside the atlas (%s)" % [k, str(reg)])
		if not inside:
			continue
		var src := UiUtil.sprite(k).get_image()
		var same := true
		for y in range(0, src.get_height(), 3):
			for x in range(0, src.get_width(), 3):
				if not src.get_pixel(x, y).is_equal_approx(img.get_pixel(int(reg.position.x) + x, int(reg.position.y) + y)):
					same = false
		TestLib.check(same, "%s: the atlas cell holds exactly the sprite's pixels (the look does not change)" % k)
	TestLib.check(not ((UiUtil as GDScript).call(&"atlas_region", &"button") as Rect2).has_area(), "the big touch button sprite stays a texture of its own")


func _minimap(host: Node) -> void:
	var was: StringName = Game.state
	Game.state = &"play"                        # the HUD (and its minimap) shows in play only
	var hud := (load("res://scenes/hud.tscn") as PackedScene).instantiate() as Hud
	host.add_child(hud)
	await TestLib.frames(host, 3)
	var mm := hud.minimap
	var w := StubWorld.new()
	host.add_child(w)
	Game.world = w
	var p := StubPlayer.new()
	host.add_child(p)
	Game.player = p
	var m := StubMissions.new()
	m.cores = [{"pos": Vector3(0, 0, -400.0)}, {"pos": Vector3(20, 0, 0)}]
	m.pickups = [{"pos": Vector3(10, 0, 10), "kind": &"health"}]
	host.add_child(m)
	Game.missions = m
	var e := Node3D.new()
	e.add_to_group(&"enemy")
	host.add_child(e)
	e.position = Vector3(15, 0, 15)
	mm.size = Vector2(176, 176)
	mm.queue_redraw()
	await TestLib.frames(host, 8)
	TestLib.check(mm.markers_drawn >= 2 and mm.core_markers == 2, "the minimap draws an enemy, a pickup and two cores (%d markers, %d cores)" % [mm.markers_drawn, mm.core_markers])
	var used = mm.get(&"sprite_textures")
	TestLib.check(used != null and int(used) == 1, "every marker sprite of the minimap came from ONE texture (%s): one canvas draw call for all of them" % str(used))
	e.queue_free()
	m.queue_free()
	p.queue_free()
	w.queue_free()
	hud.queue_free()
	Game.world = null
	Game.player = null
	Game.missions = null
	Game.state = was
	await TestLib.frames(host, 2)
