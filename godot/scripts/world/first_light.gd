class_name FirstLight
extends RefCounted
## A NEW GAME of a real player begins in the sun of a late afternoon under a clear sky (w149; the owner agreed to it: it began at 21:00 in the rain, so the first minutes hid the
## daylight city). The clock runs slowly while it lasts, so the first LIGHT_S seconds of play stay sunny; then the usual 12-minute day goes on from there: sunset, night and rain
## come as they always did. CONTINUE, chapter select, the demo and tools / tests / bots (Game.autostart) keep their own hour. W149F_OLD=1: 21:00 in the rain.

const HOUR := 15.4
const END_HOUR := 16.9                 ## the sun starts to redden (DayNight.twilight > 0)
const LIGHT_S := 300.0

static var old := OS.get_environment("W149F_OLD") == "1"
static var left := 0.0                 ## seconds of play in which the clock still runs slowly


static func begin() -> void:
	if old:
		return
	left = LIGHT_S
	DayNight.restore_hour(HOUR)
	var w: Weather = Game.atmosphere.get(&"weather") if is_instance_valid(Game.atmosphere) else null
	if w != null:
		w.set_state(&"clear", true)
		w.hold(LIGHT_S)
	else:
		Weather.pending = &"clear"


## The clock's speed for this step of play (1 = normal). An hour set by hand (a rest in a safehouse, the photo mode, a loaded save) ends the slow start.
static func rate(hour: float, delta: float) -> float:
	if left <= 0.0:
		return 1.0
	if hour < HOUR - 0.01 or hour > END_HOUR + 0.01:
		left = 0.0
		return 1.0
	left -= delta
	return (END_HOUR - HOUR) / LIGHT_S * DayNight.CYCLE / 24.0
