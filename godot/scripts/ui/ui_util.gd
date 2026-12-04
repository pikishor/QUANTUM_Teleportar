class_name UiUtil
extends RefCounted
## Shared HUD helpers: layout scale and safe-area insets, the condensed UI font, palette, and ability state for the quantum powers.

const BASE_H := 720.0
const CYAN := Color(0.45, 0.95, 1.0)
const MAGENTA := Color(1.0, 0.25, 0.75)
const AMBER := Color(1.0, 0.72, 0.25)
const RED := Color(1.0, 0.3, 0.32)
const GREEN := Color(0.4, 1.0, 0.6)
const CB_HOSTILE := Color(1.0, 0.62, 0.1)     ## colour-blind safe: orange for hostile
const CB_FRIEND := Color(0.35, 0.65, 1.0)     ## blue for pickups / friendly
const CB_OBJECTIVE := Color(1.0, 1.0, 1.0)
const CB3_HOSTILE := Color(1.0, 0.15, 0.3)      ## tritan variant: saturated red hostile, teal friendly
const CB3_FRIEND := Color(0.2, 0.9, 0.8)


## Marker colours that honour the colour-blind safe setting.
static func hostile_col() -> Color:
	if UiSettings.s_cb_safe:
		return CB3_HOSTILE if UiSettings.s_cb_variant == 1 else CB_HOSTILE
	return RED


static func friend_col() -> Color:
	if UiSettings.s_cb_safe:
		return CB3_FRIEND if UiSettings.s_cb_variant == 1 else CB_FRIEND
	return GREEN


static func objective_col() -> Color:
	return CB_OBJECTIVE if UiSettings.s_cb_safe else MAGENTA
const INK := Color(0.02, 0.05, 0.07)
## Quantum powers: action, label, key hint, energy cost and cooldown (seconds) as in the prototype / quantum contract.
const ABILITIES := [
	{"action": &"blink", "label": "TELEPORT", "key": "Q", "cost": 15.0, "cd": 0.3, "cd_prop": &"cd_blink"},
	{"action": &"entangle", "label": "ENTANGLE", "key": "E", "cost": 25.0, "cd": 4.0, "cd_prop": &"cd_link"},
	{"action": &"superpose", "label": "SUPER", "key": "G", "cost": 35.0, "cd": 1.5, "cd_prop": &"cd_super"},
	{"action": &"collapse", "label": "COLLAPSE", "key": "C", "cost": 50.0, "cd": 8.0, "cd_prop": &"cd_collapse"},
]

## Phone text sizes (base px at 720 p height; the layout scales them with the viewport height). Gameplay text is never below TEXT_MIN except the small bar captions.
const TEXT_MIN := 26
const BAR_LABEL := 22
const TOUCH_MIN := 64.0                  ## base px: no touch hit area is smaller than this across
const TOUCH_TARGET := 82.0               ## base px: what a finger needs (44 px on an 844x390 screen, the platform guideline); the least size of the area that ANSWERS around a drawn button (wave 116 touch audit)
const SAFE_WIDE := 24.0                 ## base px: side margin kept free on wide (20:9 and up) phones even without a reported notch
const PLATE := Color(0.0, 0.03, 0.05, 0.62)     ## backing plate behind every line of gameplay text: legible over bright neon and over cables

static var _font: Font
static var _sprites := {}
## Bottom of the HUD's top-centre stack (bars + objective plate) in base px: the story layer starts its own lines below it, so nothing collides.
static var stack_bottom := 100.0
## Bottom of the HUD's top-left column (minimap, then the perf readout on phones) in base px: the radio subtitle plate sits right under it.
static var left_bottom := 190.0


static func ui_scale(vp: Vector2) -> float:
	return maxf(vp.y / BASE_H * UiSettings.s_hud_scale, 0.1)


## Scale of every full-screen MENU (title, pause, options, shop, map, result card ...): the screens are laid out for BASE_H rows, so HUD SIZE above 100 % must not grow them
## (w137: at 120 % the BACK rows sat below the bottom edge of a phone). The in-play HUD and the touch buttons keep ui_scale; a HUD SIZE under 100 % shrinks the menus too.
static func menu_scale(vp: Vector2) -> float:
	return maxf(vp.y / BASE_H * minf(UiSettings.s_hud_scale, 1.0), 0.1)


static var _win := Vector2i.ZERO          ## window size and safe area, read from the DisplayServer at most every DISPLAY_EVERY frames (a window / JNI query per button per frame was milliseconds on a phone)
static var _safe := Rect2i()
static var _display_frame := -1000
const DISPLAY_EVERY := 20


static var display_cache := true          ## false = query the DisplayServer on every call (what the game did before; the CPU probe's "before" numbers)


static func _refresh_display() -> void:
	var f := Engine.get_process_frames()
	if display_cache and f - _display_frame < DISPLAY_EVERY and f >= _display_frame:
		return
	_display_frame = f
	_win = DisplayServer.window_get_size()
	_safe = DisplayServer.get_display_safe_area()


## Notch and rounded-corner insets (left, right) in canvas px.
static func insets(vp: Vector2) -> Vector2:
	_refresh_display()
	var win := _win
	if win.x <= 0:
		return _wide_floor(vp, Vector2.ZERO)
	var sa := _safe
	if sa.size.x <= 0:
		return _wide_floor(vp, Vector2.ZERO)
	var k := vp.x / float(win.x)
	return _wide_floor(vp, Vector2(maxf(sa.position.x, 0.0) * k, maxf(float(win.x - sa.end.x), 0.0) * k))


## Wide screens (20:9, 21:9) curve and carry cameras at the sides: keep at least SAFE_WIDE base px clear on both even when the OS reports no inset.
static func _wide_floor(vp: Vector2, v: Vector2) -> Vector2:
	if vp.x / maxf(vp.y, 1.0) < 1.9:
		return v
	var f := SAFE_WIDE * ui_scale(vp)
	return Vector2(maxf(v.x, f), maxf(v.y, f))


## Small procedural white sprites (&"disc", &"ring", &"diamond", &"star", &"button": a dark translucent disc with a bright rim, tinted by modulate). Canvas rectangles that
## share a texture batch into one draw call, while draw_circle / draw_arc / draw_colored_polygon cost one draw call EACH: the HUD draws its round and star shapes with these.
static func sprite(kind: StringName) -> Texture2D:
	if _sprites.has(kind):
		return _sprites[kind]
	var n := 128 if kind == &"button" else 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var star := PackedVector2Array()
	if kind == &"star":
		for i in 10:
			var a := -PI * 0.5 + i * PI / 5.0
			star.append(Vector2(cos(a), sin(a)) * (1.0 if i % 2 == 0 else 0.45))
	var half := n * 0.5
	for y in n:
		for x in n:
			var p := (Vector2(x + 0.5, y + 0.5) - Vector2(half, half)) / half          # -1 .. 1
			var d := p.length()
			var col := Color(1, 1, 1, 0.0)
			match kind:
				&"disc":
					col.a = clampf((1.0 - d) * half + 0.5, 0.0, 1.0)
				&"ring":
					col.a = clampf((0.09 - absf(d - 0.91)) * half + 0.5, 0.0, 1.0)
				&"diamond":
					col.a = clampf((1.0 - (absf(p.x) + absf(p.y))) * half * 0.7 + 0.5, 0.0, 1.0)
				&"star":
					col.a = 1.0 if Geometry2D.is_point_in_polygon(p, star) else 0.0
				&"button":
					var edge := clampf((1.0 - d) * half + 0.5, 0.0, 1.0)
					var rim := clampf((0.032 - absf(d - 0.965)) * half + 0.5, 0.0, 1.0)
					col = Color(0.12, 0.2, 0.26, 0.55 * edge).lerp(Color(1, 1, 1, 1.0), rim)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_sprites[kind] = tex
	return tex


## w137 integration (perf, LOW total draws): the small marker sprites side by side in ONE texture. A canvas draw call ends wherever the texture changes, so a minimap or a HUD
## frame that drew discs, diamonds and rings from three textures paid three draw calls; from the atlas they are one batch. `atlas_region(kind)` is the cell of a kind (an empty
## Rect2 for a kind that is not in it, &"button"); each cell is the sprite's own pixels with ATLAS_PAD transparent pixels around it, so filtering never bleeds into a neighbour.
const ATLAS_KINDS: Array[StringName] = [&"disc", &"ring", &"diamond", &"star"]
const ATLAS_CELL := 64
const ATLAS_PAD := 2
static var _atlas: ImageTexture

static func atlas() -> Texture2D:
	if _atlas == null:
		var step := ATLAS_CELL + ATLAS_PAD * 2
		var img := Image.create(step * ATLAS_KINDS.size(), step, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0.0))
		for i in ATLAS_KINDS.size():
			var src := sprite(ATLAS_KINDS[i]).get_image()
			img.blit_rect(src, Rect2i(0, 0, ATLAS_CELL, ATLAS_CELL), Vector2i(i * step + ATLAS_PAD, ATLAS_PAD))
		_atlas = ImageTexture.create_from_image(img)
	return _atlas


static func atlas_region(kind: StringName) -> Rect2:
	var i := ATLAS_KINDS.find(kind)
	if i < 0:
		return Rect2()
	return Rect2(i * (ATLAS_CELL + ATLAS_PAD * 2) + ATLAS_PAD, ATLAS_PAD, ATLAS_CELL, ATLAS_CELL)


## Draws sprite `kind` into `r` on `ci`: from the atlas when the kind is in it (one batch with the other atlas sprites), else from its own texture.
static func draw_sprite(ci: CanvasItem, kind: StringName, r: Rect2, col: Color) -> void:
	var reg := atlas_region(kind)
	if reg.has_area():
		ci.draw_texture_rect_region(atlas(), r, reg, col)
	else:
		ci.draw_texture_rect(sprite(kind), r, false, col)


## Notch / home-indicator insets (top, bottom) in canvas px, 0 on desktop.
static func insets_v(vp: Vector2) -> Vector2:
	_refresh_display()
	var win := _win
	if win.y <= 0:
		return Vector2.ZERO
	var sa := _safe
	if sa.size.y <= 0:
		return Vector2.ZERO
	var k := vp.y / float(win.y)
	return Vector2(maxf(sa.position.y, 0.0) * k, maxf(float(win.y - sa.end.y), 0.0) * k)


## Devanagari glyph source for Hindi (Tr "hi"): the first installed of Noto Sans / Noto Serif Devanagari, Nirmala UI, Mangal, Lohit, Kohinoor (Android and iOS ship one; the engine font has none).
static func devanagari_font() -> Font:
	var d := SystemFont.new()
	d.font_names = PackedStringArray(["Noto Sans Devanagari", "Noto Sans Devanagari UI", "Nirmala UI", "Mangal", "Lohit Devanagari", "Kohinoor Devanagari", "Noto Serif Devanagari"])
	d.font_weight = 600
	d.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	d.multichannel_signed_distance_field = MSDF
	d.msdf_size = MSDF_SIZE
	d.msdf_pixel_range = MSDF_RANGE
	return d


## w137 integration (perf, LOW total draws): the UI faces are multichannel signed distance field fonts. A rasterised font keeps a glyph texture PER SIZE, and a canvas draw
## call ends wherever the texture changes, so every text size of a HUD frame was a draw call of its own (the staged LOW view: about 6 of its 21 canvas draws). An MSDF font
## renders each glyph once into one atlas and scales it on the GPU: every size of the frame's text is one batch, and the text stays sharp at every HUD SIZE.
## The cell matters as much: a glyph on a second atlas page is a texture switch again. With the engine's default cell (48 px glyph + 16 px range) the ASCII set took 3 pages of
## 512 px and the LOW airfield run went from 22 to 54 canvas draws; 72 px + 8 px puts every ASCII and Spanish glyph on one 1024 px page. The range stays at least twice the
## widest outline drawn with this face (the 4 px quality notice of AutoQuality). An MSDF glyph costs a few ms to build (about 0.5 s for that set), so font() builds them
## all when it makes the face (under the boot / loading cover): a word that shows for the first time in play (a weapon list scrolled) never stalls a frame.
const PREWARM := " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~ÁÉÍÓÚÑÜáéíóúñü¿¡·×°"
const MSDF := true
const MSDF_SIZE := 72
const MSDF_RANGE := 8

## Condensed, slightly tracked sans (system condensed faces first, then the engine fallback).
static func font() -> Font:
	if _font == null:
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(["Roboto Condensed", "sans-serif-condensed", "Bahnschrift", "Arial Narrow", "DIN Condensed", "Oswald", "Inter", "Sans-Serif"])
		sys.font_weight = 600
		sys.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sys.multichannel_signed_distance_field = MSDF                  # w137 integration (perf): see MSDF
		sys.msdf_size = MSDF_SIZE
		sys.msdf_pixel_range = MSDF_RANGE
		sys.fallbacks = [devanagari_font()]
		var fv := FontVariation.new()
		fv.base_font = sys
		fv.spacing_glyph = 1
		_font = fv
		if MSDF:
			_prewarm(sys)
	return _font


## Builds the MSDF glyphs of PREWARM for every face `f` resolved to (see MSDF).
static func _prewarm(f: SystemFont) -> void:
	var ts := TextServerManager.get_primary_interface()
	for rid: RID in f.get_rids():
		for i in PREWARM.length():
			var cp := PREWARM.unicode_at(i)
			ts.font_render_range(rid, Vector2i(MSDF_SIZE, 0), cp, cp + 1)


## Numeric property of an object, or `fallback` when it is missing or not a number (stand-in players, modules still loading).
static func num(o: Object, prop: StringName, fallback: float) -> float:
	if o == null:
		return fallback
	var v: Variant = o.get(prop)
	return float(v) if (v is float or v is int) else fallback


## State of one quantum power: {on: bool (the module exists), ready: bool, low: bool (not enough energy), active: bool, cd: 0..1 (cooldown left), left: seconds the active effect has left}.
## Largest font size <= `size` at which `text` fits `width` px (never below 8).
static func ability_label(info: Dictionary, suffix: String, s: float) -> String:
	## On small viewports (s < 0.7, phones) the key letter is dropped so the name can stay readable.
	var base := str(info["label"]) if s < 0.7 else "%s  %s" % [info["key"], info["label"]]
	return base + suffix


static func fit_size(font: Font, text: String, width: float, size: int) -> int:
	var fs := size
	while fs > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x > width:
		fs -= 1
	return fs


## `text` as it fits `width` px at font size `size`: unchanged when it fits, else cut after the last whole word that fits and ended with "..." (a long line on a narrow card or in a wide
## device font: menu text never shrinks below its floor and Hud._text lets the box grow around a too wide line, so it would run into the next card; wave 113 CI, DejaVu on the runner).
static func fit_text(font: Font, text: String, width: float, size: int) -> String:
	if width <= 0.0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x <= width:
		return text
	var words := text.split(" ", false)
	while words.size() > 1:
		words.remove_at(words.size() - 1)
		var cut := " ".join(words).rstrip(",;:.") + "..."
		if font.get_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x <= width:
			return cut
	var w := words[0] if not words.is_empty() else text
	while w.length() > 1 and font.get_string_size(w + "...", HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x > width:
		w = w.substr(0, w.length() - 1)
	return w + "..."


static func ability_state(player: Node, info: Dictionary) -> Dictionary:
	var q: Object = player.get("quantum") if is_instance_valid(player) else null
	if q == null:
		return {"on": false, "ready": false, "low": false, "active": false, "cd": 0.0, "left": 0.0}
	var energy := num(player, &"energy", 100.0)
	var left := num(q, info["cd_prop"], 0.0)
	var active := false
	var remaining := 0.0
	match info["action"]:
		&"blink":
			active = q.get("has_beacon") == true
			remaining = num(q, &"beacon_left", 0.0)
			var ph: Object = q.get("phase") as Object
			if ph != null and num(ph, &"left", 0.0) > 0.0 and not active:
				active = true
				remaining = num(ph, &"left", 0.0)
		&"entangle":
			var links: Variant = q.get("links")
			active = links is Array and not (links as Array).is_empty()
			var swl := num(q, &"_swap_left", 0.0)
			if swl > 0.0:
				active = true
				remaining = swl
			if links is Array:
				for l: Variant in links as Array:
					remaining = maxf(remaining, float((l as Dictionary).get("t", 0.0)))
		&"superpose":
			active = is_instance_valid(q.get("clone") as Object)
			remaining = num(q, &"clone_left", 0.0)
	var low := energy < float(info["cost"]) and not active
	return {"on": true, "ready": left <= 0.0 and not low, "low": low, "active": active, "cd": clampf(left / float(info["cd"]), 0.0, 1.0), "left": remaining if active else 0.0}
