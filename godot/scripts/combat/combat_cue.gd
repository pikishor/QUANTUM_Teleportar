class_name CombatCue
extends RefCounted
## WAVE 137 (w137-combat): the one place that tells the player WHY a combat press did nothing. A THROW with no grenade left, a GADGET still cooling, short of energy or with nothing to
## grab, a charge weapon released before its minimum charge: each used to fail silently (the phone gave no click, no word). Now a refused press plays the deny cue and, for a reason the
## player can act on, a short toast. The toast of a repeated reason waits TOAST_GAP seconds; a hint (HOLD FIRE TO CHARGE) shows only the first HINT_MAX times of a session.
## Counters `denies`, `hints`, `last_reason` are what the tests read (tests/test_combat_w137.gd).

const TOAST_GAP := 1.2
const HINT_MAX := 4

static var denies := 0
static var hints := 0
static var fizzles := 0
static var last_reason := ""
static var _last_t := -99.0
static var _last_text := ""
static var _hint_n := {}


static func _now() -> float:
	return Time.get_ticks_msec() * 0.001


## A press was refused: the deny sound, and `reason` as a toast (not twice within TOAST_GAP seconds for the same reason).
static func deny(reason: String, sound := true) -> void:
	denies += 1
	last_reason = reason
	if sound:
		Sfx.play(&"ui_deny", -6.0)
	var now := _now()
	if reason != "" and (reason != _last_text or now - _last_t > TOAST_GAP):
		_last_text = reason
		_last_t = now
		Game.say(reason, 1.0)


## A charge weapon let go too early: a fizzle at the muzzle (the dry click of the weapon), and the hint the first HINT_MAX times of a session.
static func fizzle(w: PlayerWeapon, hint: String) -> void:
	fizzles += 1
	WeaponAudio.dry_sound(w.current)
	if w._player != null and w._player.body != null and w._player.body.muzzle != null:
		FX.burst(w._player.body.muzzle.global_position, w.def["tracer"], 3, 1.2, 0.2, 0.0, 0.6)
	var n := int(_hint_n.get(hint, 0))
	if n < HINT_MAX:
		_hint_n[hint] = n + 1
		hints += 1
		last_reason = hint
		Game.say(hint, 1.2)


## The hints may show again (tests).
static func reset_hints() -> void:
	_hint_n.clear()
