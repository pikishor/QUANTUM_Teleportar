class_name AboutScreen
extends RefCounted
## w137: ABOUT (EXTRAS on the title and the pause menu; Hud draws it when `_about_open`): who made the game, what it is built with, the licence notices a shipped build
## must carry (the Godot Engine's MIT licence and the notices of the components inside it, read from the engine itself; the CC0 art and sound sources) and the privacy
## summary. Pages of wrapped text with PREV / NEXT / BACK (`about_prev`, `about_next`, `about_back`), every button at least TOUCH_MIN high. A PRIVACY POLICY button opens
## PRIVACY_URL (the hosted copy of docs/PRIVACY_POLICY.md) in the browser; the PRIVACY POLICY page carries the whole text either way (w138).

## w140: the hosted privacy policy: docs/privacy/index.html (built from docs/PRIVACY_POLICY.md by tools/release/make_privacy_page.py), served by GitHub Pages
## from the /docs folder of the main branch. The stores get the same URL. The button is on every ABOUT page; the browser opens it (no INTERNET permission needed).
const PRIVACY_URL := "https://pikishor.github.io/QUANTUM_Teleportar/privacy/"
static var opener := Callable()       ## tests: called with the URL in place of OS.shell_open
const TOP := 150.0                    ## base px: first text line
const BOTTOM := 610.0                 ## base px: the button row starts under this
const BTN_H := 84.0                   ## base px: 45 real px on the smallest phone (a finger)
const LINE := 30.0
const SIZE := 22.0
const WIDTH := 980.0

## The pages before the engine's notices: [heading, [lines]]. Every line goes through Tr.
const PAGES := [
	["ABOUT", [
		"QUANTUM TELEPORTAR",
		"VERSION %s",
		"",
		"An open-world action game about a hero who is in two places at once.",
		"Design, code, art direction and sound design by the Quantum Teleportar team.",
		"",
		"PRIVACY",
		"The game collects no personal data. It has no accounts, no adverts, no analytics and needs no internet connection.",
		"Your progress and settings are saved on this device only.",
		"The only permission it uses is vibration, for the haptic feedback you can turn off in OPTIONS.",
	]],
	["CREDITS", [
		"MADE WITH GODOT ENGINE",
		"Copyright (c) 2014-present Godot Engine contributors. Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur. MIT licence (next pages).",
		"",
		"MODELS",
		"Quaternius (quaternius.com): Universal Base Characters, Ultimate Monsters, Ultimate Modular Sci-Fi, Downtown City MegaKit, Ultimate Space Kit. CC0 1.0.",
		"",
		"MATERIALS AND SKIES",
		"Poly Haven (polyhaven.com): scanned surfaces and sky probes by Dimitrios Savva, Rob Tuytel, Greg Zaal, Amal Kumar, Jan Burghardt, Charlotte Baglioni, Dario Barresi, Jenelle van Heerden, Rico Cilliers. CC0 1.0.",
		"",
		"SOUND",
		"Recordings from OpenGameArt.org contributors and Kenney (kenney.nl). CC0 1.0. Thank you.",
		"",
		"MUSIC",
		"Tracks by vitalezzz, tricksntraps, congusbongus, Pro Sensory, Ruskerdax and cynicmusic (OpenGameArt.org). CC0 1.0. Thank you.",
		"Stings and loops written for the game. Instruments: FluidR3 GM SoundFont by Frank Wen, MIT licence.",
	]],
	["PRIVACY POLICY", [                                                 # w138: the whole policy, every section and the key sentences of docs/PRIVACY_POLICY.md, shortened to fit the phone (tests/test_w138_store.gd holds the two together)
		"WHAT WE COLLECT",
		"Nothing. The game does not collect, send, share or sell any personal information. It has no accounts, no adverts, no analytics, no crash reporting and no online features.",
		"WHAT STAYS ON YOUR DEVICE",
		"Your progress, settings and graphics options are saved in files on this device. The game never sends them anywhere, and uninstalling the game removes them.",
		"On Android the game's files are left out of cloud backup. On iPhone and iPad they can be part of your own device backup, which only you control.",
		"PERMISSIONS",
		"Vibration only, for the haptic feedback. It shows no prompt and gives access to no data. You can turn it off: OPTIONS, CONTROLS, VIBRATION.",
		"THIRD PARTIES",
		"The game contains no third-party advertising, analytics or tracking software. The app store you got the game from has its own privacy policy.",
		"CHILDREN",
		"The game is not directed at children under 13. It holds no data from anyone of any age.",
		"YOUR RIGHTS",
		"We hold no personal data about you, so there is nothing to access, correct or delete. The contact address for privacy questions is on the game's store page.",
		"CHANGES",
		"If a future version collects any data, this policy and this page are updated before that version is released.",
	]],
]

static var page := 0
static var _lines_key := ""
static var _lines: Array = []          ## [[heading, PackedStringArray lines]] per page, wrapped for the current width / language


static func reset_ui() -> void:
	page = 0


## The version the stores show: `config/version` of project.godot (tools/release/version.sh keeps the export presets on the same number).
## w138: the setting was never written, and an unset `application/config/version` reads as "" (the engine knows the key), so the page said "VERSION" and no number.
static func version() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	return v if v != "" else "1.0.0"


## The raw text of the licence pages: the engine's own licence, then every component built into it (name, copyright holders, licence name).
static func licence_text() -> PackedStringArray:
	var out := PackedStringArray()
	out.append("GODOT ENGINE")
	for l: String in Engine.get_license_text().split("\n"):
		out.append(l.strip_edges())
	out.append("")
	out.append("COMPONENTS INSIDE THE ENGINE")
	for comp: Dictionary in Engine.get_copyright_info():
		var holders := PackedStringArray()
		var lic := ""
		for part: Dictionary in comp.get("parts", []):
			for h: String in part.get("copyright", PackedStringArray()):
				if not holders.has(h):
					holders.append(h)
			lic = str(part.get("license", lic))
		out.append("%s: %s. %s" % [str(comp.get("name", "")), ", ".join(holders), lic])
	return out


static func _per_page() -> int:
	return int((BOTTOM - TOP) / LINE)


## Every page as [heading, lines], wrapped to WIDTH (or the screen) at SIZE in the active language.
static func pages(font: Font, vp: Vector2, s: float) -> Array:
	var width := minf(WIDTH * s, vp.x - 80.0 * s)
	var size := Tr.menu_size(font, "", 0.0, int(SIZE * s))
	var key := "%s|%d|%d" % [Tr.lang, int(width), size]
	if key == _lines_key:
		return _lines
	_lines_key = key
	_lines = []
	var per := maxi(int((BOTTOM - TOP) * s / (float(size) * 1.36)), 4)
	for p: Array in PAGES:
		var wrapped := PackedStringArray()
		for raw: String in p[1]:
			var t := Tr.t(raw)
			if raw == "VERSION %s":
				t = t % version()
			if t == "":
				wrapped.append("")
				continue
			wrapped.append_array(StoryView.wrap_text(font, t, width, size))
		_paginate(str(p[0]), wrapped, per)
	var lic := PackedStringArray()
	for raw: String in licence_text():
		if raw == "":
			lic.append("")
		else:
			lic.append_array(StoryView.wrap_text(font, raw, width, size))
	_paginate("LICENCES", lic, per)
	return _lines


static func _paginate(head: String, lines: PackedStringArray, per: int) -> void:
	var i := 0
	while i < lines.size():
		while i < lines.size() and lines[i] == "":
			i += 1                                               # a page never starts with an empty line
		if i >= lines.size():
			break
		_lines.append([head, lines.slice(i, mini(i + per, lines.size()))])
		i += per


static func page_count(hud: Hud) -> int:
	var vp := hud.get_viewport().get_visible_rect().size
	return pages(UiUtil.font(), vp, UiUtil.menu_scale(vp)).size()


static func layout(hud: Hud, cx: float, s: float) -> void:
	var n := page_count(hud)
	page = clampi(page, 0, n - 1)
	var y := (BOTTOM + 14.0) * s
	hud._add(&"about_prev", Rect2(cx - 350.0 * s, y, 200.0 * s, BTN_H * s), "PREV", page > 0)
	hud._add(&"about_back", Rect2(cx - 100.0 * s, y, 200.0 * s, BTN_H * s), "BACK", false)
	hud._add(&"about_next", Rect2(cx + 150.0 * s, y, 200.0 * s, BTN_H * s), "NEXT", page < n - 1)
	if PRIVACY_URL != "":
		hud._add(&"about_privacy", Rect2(cx + 380.0 * s, y, 240.0 * s, BTN_H * s), "PRIVACY POLICY", false)


static func draw(hud: Hud, c: Control, vp: Vector2, s: float, font: Font, cx: float) -> void:
	var all := pages(font, vp, s)
	page = clampi(page, 0, all.size() - 1)
	var p: Array = all[page]
	hud.header(c, vp, s, font, "ABOUT", "%s   %d / %d" % [Tr.t(str(p[0])), page + 1, all.size()])
	var width := minf(WIDTH * s, vp.x - 80.0 * s)
	var size := Tr.menu_size(font, "", 0.0, int(SIZE * s))
	var y := TOP * s
	for ln: String in p[1]:
		if ln != "":
			var head: bool = ln == ln.to_upper() and ln.length() < 40
			c.draw_string(font, Vector2(cx - width * 0.5, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, Color(UiUtil.CYAN, 0.97) if head else Color(1, 1, 1, 0.93))
		y += float(size) * 1.36


## Presses one of the screen's buttons. Returns true when it did something.
static func press(hud: Hud, id: StringName) -> bool:
	match id:
		&"about_prev":
			if page <= 0:
				return false
			page -= 1
			return true
		&"about_next":
			if page >= page_count(hud) - 1:
				return false
			page += 1
			return true
		&"about_privacy":
			if PRIVACY_URL == "":
				return false
			if opener.is_valid():
				opener.call(PRIVACY_URL)
			elif DisplayServer.get_name() != "headless":               # a headless run (the test suite, a server) has no browser to hand the address to
				OS.shell_open(PRIVACY_URL)
			return true
	return false
