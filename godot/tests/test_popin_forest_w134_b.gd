extends RefCounted
## w134-world (OWNER ROUND 9 item 1: "Same appearing of cars happened with trees and shrubs in forest"), MED tier. The real main scene at 844x390, Game.force_touch, reward cards
## on (CrateReveal._quiet = 0); the hero roams the forests of the west by REAL fingers only (InputEventScreenTouch / InputEventScreenDrag through Input.parse_input_event):
## on foot along a forest road (the stick), driving (ENTER, GAS, the stick steers) and flying low (JUMP, FLY, JUMP held, the stick). tests/veg_pop_lib.gd follows every plant of
## the vegetation (trees and their LOD meshes and impostors, bushes, ferns, grass, flowers, reeds, rocks, logs) and counts every one whose drawn share jumps by half or more between
## two looks while it is on screen: zero allowed. Body: tests/forest_roam_w134.gd. W134V_OLD=1 gives the old refill-time dissolve: it fails.
##   tools/test.sh tests/test_popin_forest_w134_b.gd

const TIMEOUT_SECONDS := 140
const R := preload("res://tests/forest_roam_w134.gd")


func run(h: Node) -> void:
	var r = R.new()
	r.tier_level = 1
	await r.run(h)
