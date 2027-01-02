class_name AutoQuality
extends Node
## Adaptive graphics tier (composed by main.gd). Two jobs:
##  * on a touchscreen the default tier follows the graphics chip and the memory (GpuClass, w149: LOW+ to HIGH; it was LOW for every phone) until the player picks one (the saved choice in user://settings.cfg, or a --quality flag, always wins);
##  * while playing, an average frame rate under LOW_FPS for LOW_FOR seconds drops ONE tier (never below LOW, at most once per MIN_GAP seconds) and shows a small
##    notice. It never writes the player's saved choice.
## w137: the governor works only while GRAPHICS is AUTO (no saved tier, UiSettings.s_quality < 0). A tier the player picked in OPTIONS is FIXED: it is never lowered. In AUTO a
## frame rate that stays at RAISE_FPS or more for RAISE_FOR seconds gives back ONE of the tiers the governor took (never above the tier AUTO started on); a tier that had to be
## lowered again within RAISE_TRUST seconds of a raise is not tried again in this session, so the picture never flips back and forth.
## Frames are counted in real time (a death slow motion does not count as a slow game), only in the play state, and not during the first WARMUP seconds of play or
## after a tier change (shader compiles and mode switches are one-off hitches).

signal lowered(level: int)
signal res_lowered(mode_name: String)      ## the governor took a smaller 3D render scale (before any tier drop)
signal sample_slow(avg_fps: float)

const LOW_FPS := 30.0
const LOW_FOR := 4.0
const MIN_GAP := 10.0
const WARMUP := 5.0
const WINDOW := 0.5                  ## seconds per FPS sample
const NOTICE_TIME := 4.0
const RAISE_FPS := 50.0
const RAISE_FOR := 20.0
const RAISE_GAP := 30.0              ## seconds after any tier change before a raise
const RAISE_TRUST := 60.0            ## a drop this soon after a raise: that raise is not tried again

var enabled := true
var drops := 0
var res_steps := 0                   ## resolution steps taken before a tier drop
var notice_left := 0.0
var last_fps := 0.0                  ## the newest frame-rate sample (average over WINDOW seconds)

var _win_t := 0.0
var _win_n := 0
var _low_t := 0.0
var _warm := WARMUP
var _since_drop := MIN_GAP
var raises := 0
var settings_path := UiSettings.DEFAULT_PATH   ## where the first-launch mark is read and written (tests pass a temp path)
var _high_t := 0.0
var _since_raise := 1.0e6
var _raise_ok := true
var _layer: CanvasLayer
var _label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.autostart:                                      # tools, tests and bots (software rendering is slow): the tier they ask for is the tier the pictures show
		enabled = false
	if Game.autostart and not OS.get_cmdline_user_args().has("--governor"):
		enabled = false                 # tools, tests and bots keep the tier they ask for (software Vulkan is slow; --governor opts back in)
	Game.state_changed.connect(_on_state)
	Game.quality_changed.connect(func(_q: int) -> void: _reset_window(true))
	if wants_low_default():
		Game.set_tier_index(GpuClass.start_index())        # by the graphics chip: weak LOW+, unknown LOW, middle MED, strong HIGH
	_build_notice()
	if not Game.autostart and first_launch_pending(settings_path) and not OS.get_cmdline_user_args().has("--governor-quiet"):
		call_deferred(&"announce_first_launch")


## True until the first-launch notice was shown once (w137: it came back at every start, for as long as the player never picked a tier by hand).
static func first_launch_pending(path := UiSettings.DEFAULT_PATH) -> bool:
	var st := UiSettings.new(path)
	return st.quality < 0 and not st.first_launch_done


## The text of the first-launch notice in the active language: the tier and where to change it.
static func first_launch_text() -> String:
	var tier := PerfOverlay.recommended_tier()
	var tname: String = "LOW+" if (tier == 0 and GpuClass.start_index() == 0) else ["LOW", "MED", "HIGH"][tier]
	return "%s %s\n%s" % [Tr.t("FIRST LAUNCH: RECOMMENDED GRAPHICS"), Tr.t(tname), Tr.t("CHANGE IT IN OPTIONS > GRAPHICS")]


## First launch (no saved tier): says which tier the startup self-check recommends (the tier a touchscreen already runs on) and where to change it, ONCE: the mark goes
## into the settings the HUD holds (so its next save keeps it) and to the file.
func announce_first_launch() -> void:
	_show_notice(first_launch_text(), NOTICE_TIME * 2.0)
	var hud := get_tree().get_first_node_in_group(&"hud") if is_inside_tree() else null
	var st: UiSettings = (hud as Hud).settings if hud is Hud and (hud as Hud).settings != null and (hud as Hud).settings.path == settings_path else UiSettings.new(settings_path)
	st.first_launch_done = true
	st.save()


## The tier index (0 LOW+ .. 3 HIGH) GRAPHICS: AUTO starts on: by the graphics chip on a touchscreen (GpuClass), the self-check's tier elsewhere.
static func auto_tier_index() -> int:
	if DisplayServer.is_touchscreen_available() or Game.force_touch:
		return GpuClass.start_index()
	return PerfOverlay.recommended_tier() + 1


## LOW+ for a touchscreen with a weak GPU (see LowPlus.weak_gpu) that has no saved choice; false everywhere else.
static func wants_low_plus_default(settings_path := UiSettings.DEFAULT_PATH) -> bool:
	return wants_low_default(settings_path) and GpuClass.start_index() == 0


## Touchscreen, no tool run, no --quality flag and no saved choice: the game picks the start tier (GpuClass; the name is from the time when that was always LOW).
static func wants_low_default(settings_path := UiSettings.DEFAULT_PATH) -> bool:
	if Game.autostart:
		return false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			return false
	if not (DisplayServer.is_touchscreen_available() or Game.force_touch):
		return false
	return UiSettings.new(settings_path).quality < 0


func _on_state(s: StringName) -> void:
	if s != &"play":
		_reset_window(false)
	else:
		_warm = maxf(_warm, 2.0)


func _reset_window(warm: bool) -> void:
	_win_t = 0.0
	_win_n = 0
	_low_t = 0.0
	if warm:
		_warm = WARMUP


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_since_drop += real
	if notice_left > 0.0:
		notice_left -= real
		_label.visible = notice_left > 0.0
		if _label.visible:
			_place_notice()
	if not enabled or Game.state != &"play":
		return
	if _warm > 0.0:
		_warm -= real
		return
	_win_t += real
	_win_n += 1
	if _win_t >= WINDOW:
		tick(float(_win_n) / _win_t, _win_t)
		_win_t = 0.0
		_win_n = 0


## One frame-rate sample covering `dt` seconds (the tests feed it directly). Returns true when it lowered the tier.
func tick(avg_fps: float, dt: float) -> bool:
	last_fps = avg_fps
	_since_raise += dt
	if Game.ultra:                                          # w150: ULTRA is the one picked tier the game leaves by itself (too slow or too hot)
		return _tick_ultra(avg_fps, dt)
	if UiSettings.s_quality >= 0:                           # w137: a tier the player picked is fixed: the governor leaves it alone
		_low_t = 0.0
		_high_t = 0.0
		return false
	_try_raise(avg_fps, dt)
	if avg_fps >= LOW_FPS or LowPlus.on():                  # nothing to lower at LOW+: no slow time is banked either
		_low_t = 0.0
		return false
	_low_t += dt
	if _low_t < (LowPlus.GOVERNOR_FOR if Game.quality <= 0 else LOW_FOR) or _since_drop < MIN_GAP:       # LOW -> LOW+ waits 5 s
		return false
	_low_t = 0.0
	_since_drop = 0.0
	if RenderRes.governor_lower():                          # a smaller 3D render scale first: cheaper than losing shadows and MSAA
		res_steps += 1
		_warm = WARMUP
		res_lowered.emit(RenderRes.mode_name(RenderRes.mode()))
		_show_notice("%s %s" % [Tr.t("RESOLUTION LOWERED FOR SMOOTHER PLAY:"), Tr.t(RenderRes.mode_name(RenderRes.mode()))])
		return false
	drops += 1
	if _since_raise < RAISE_TRUST:
		_raise_ok = false                                   # the tier it just gave back was too much: no second try
	var level := maxi(Game.quality - 1, 0)
	if Game.quality <= 0:
		Game.set_low_plus(true)                             # LOW -> LOW+ (never saved: the player's choice in Options stays)
	else:
		Game.set_quality(level)
	_warm = WARMUP
	_show_notice("%s %s" % [Tr.t("GRAPHICS LOWERED FOR SMOOTHER PLAY:"), Tr.t(Game.tier_label())])
	lowered.emit(level)
	return true


## ULTRA (w150): under Ultra.STEP_FPS for LOW_FOR seconds, or a phone hotter than Ultra.HOT_C for HOT_FOR seconds: down to HIGH. The saved choice stays ULTRA (the next start tries again).
var _hot_t := 0.0
var temp_override := -1.0            ## tests: degrees

func _tick_ultra(avg_fps: float, dt: float) -> bool:
	var temp := temp_override if temp_override >= 0.0 else PerfOverlay.battery_temp()
	_hot_t = _hot_t + dt if temp >= Ultra.HOT_C else 0.0
	_low_t = _low_t + dt if avg_fps < Ultra.STEP_FPS else 0.0
	if _hot_t < Ultra.HOT_FOR and _low_t < LOW_FOR:
		return false
	var hot := _hot_t >= Ultra.HOT_FOR
	_hot_t = 0.0
	_low_t = 0.0
	_since_drop = 0.0
	Game.set_quality(2)
	_warm = WARMUP
	_show_notice("%s %s" % [Tr.t("PHONE IS HOT, GRAPHICS LOWERED:" if hot else "GRAPHICS LOWERED FOR SMOOTHER PLAY:"), Tr.t(Game.tier_label())])
	lowered.emit(2)
	return true


## AUTO only: a frame rate with room to spare gives back one tier the governor took. Returns true when it raised.
func _try_raise(avg_fps: float, dt: float) -> bool:
	var cap := Engine.max_fps
	if drops <= raises or not _raise_ok or avg_fps < RAISE_FPS or (cap > 0 and float(cap) < RAISE_FPS + 5.0):       # a 30 FPS cap hides the headroom: no raise
		_high_t = 0.0
		return false
	_high_t += dt
	if _high_t < RAISE_FOR or _since_drop < RAISE_GAP:
		return false
	_high_t = 0.0
	_since_raise = 0.0
	raises += 1
	Game.set_tier_index(mini(Game.tier_index() + 1, 3))
	_warm = WARMUP
	_show_notice("%s %s" % [Tr.t("GRAPHICS RAISED TO"), Tr.t(Game.tier_label())])
	return true


func _build_notice() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 11
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_label = Label.new()
	_label.visible = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override(&"font_color", Color(1.0, 0.85, 0.5, 0.95))
	_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override(&"outline_size", 4)
	_layer.add_child(_label)


func _show_notice(text: String, seconds := NOTICE_TIME) -> void:
	_label.text = text
	notice_left = seconds
	_label.visible = true
	_place_notice()


func _place_notice() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := UiUtil.ui_scale(vp)
	_label.add_theme_font_override(&"font", UiUtil.font())          # w137: the game's font (it carries the Devanagari fallback for Hindi)
	_label.add_theme_font_size_override(&"font_size", int(18.0 * s))
	_label.size = Vector2(vp.x, 52.0 * s)
	_label.position = Vector2(0.0, 92.0 * s)           # under the objective line, clear of the bottom buttons and the dead screen's text
	# w145: on the TITLE y 92 is the emblem and the title plate (the first screen a store reviewer sees had two lines of text across its logo): at the foot there, under the
	# title's buttons. w149: in play too: under the objective the first minute's toasts (a patrol, a street happening) lay across the two lines.
	if Game.state == &"menu" or Game.state == &"play":
		_label.position.y = vp.y - 64.0 * s
