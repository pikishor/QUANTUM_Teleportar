extends RefCounted
## w134-world (OWNER ROUND 9 item 2: "from above it looks very hazy not clear"), MED tier: the hero climbs by REAL fingers (JUMP, FLY, JUMP held, the stick) to about
## 150 m over the city and over the west forest; checked there: the haze (the ground 2.5 heights away keeps >= 60 % of its colour, the 5 km horizon still fades), the city's
## buildings whole as far as the camera sees, the forest drawn beyond the impostors' ground range with a card seen from above. Body: tests/air_clear_w134.gd.
## W134H_OLD=1 W134V_OLD=1 (the old haze, city window and impostors) fail.
##   tools/test.sh tests/test_air_clear_w134_b.gd

const TIMEOUT_SECONDS := 140
const B := preload("res://tests/air_clear_w134.gd")


func run(h: Node) -> void:
	var b = B.new()
	b.tiers = [1]
	await b.run(h)
