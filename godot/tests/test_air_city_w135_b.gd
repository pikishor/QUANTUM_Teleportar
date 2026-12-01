extends RefCounted
## WAVE 135 (w135-polish; critic w134: "LOW: the city from 150 / 400 m milky at some sun angles, rooftops only as neon outlines"), MED tier. The real main scene at 844x390, phone
## mode, reward cards on; the hero climbs by REAL fingers (JUMP, FLY, JUMP held, the stick) to 150 m and then to 400 m over the city. At each height and at 7.5, 9, 12, 15 and
## 17 h (the real DayNight, sun light and Environment): the haze's share of a roof pixel 2.5 heights away is at most 0.25 (body tests/air_clear_w134.gd, _sun_hours).
## W135H_OLD=1 (the haze light of wave 134) fails. The 150 m part also runs in tests/test_air_clear_w134.gd / _b.
##   tools/test.sh tests/test_air_city_w135_b.gd
const TIMEOUT_SECONDS := 140
const B := preload("res://tests/air_clear_w134.gd")


func run(h: Node) -> void:
	var b = B.new()
	b.tiers = [1]
	b.high = true
	await b.run(h)
