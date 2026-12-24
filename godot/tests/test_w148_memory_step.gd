extends RefCounted
## W148 THE FIRST TRIP OUT OF THE CITY IS NO MEMORY STEP ANY MORE (the hour's F8 passed 3 of 5 rendered runs: it went red when that trip fell after minute 40). The real main scene, headless.
##  M1 [old fails] after WAKE_AFTER seconds of play in the city the landscape and the vegetation kit are there, although the hero never left
##  M2 the wake is spread over frames and draws nothing in the middle of the city
##  M3 [old fails] the first trip out, over four places, then brings few new things: the resources and the nodes that stay after it
##  M4 [old fails] the outer city's collider bodies do not stay in the pool after the trip; the next trip has them again
##  M5 [old fails] the colliders of the outer city are one node a block, not one a box (the node count of a trip: 290 of the 590 nodes the hour's F8 counted)
## Old behaviour: W148M_OLD=1.

const TIMEOUT_SECONDS := 140.0
const TOUR: Array[Vector3] = [Vector3(708.0, 3.0, 159.0), Vector3(-900.0, 6.0, -700.0)]
const HOME := Vector3(-150.0, 2.0, -120.0)
var host: Node


func _f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame
		await host.get_tree().process_frame


func _own() -> int:
	var n := 0
	var world := Game.world as City
	for nm in ["OuterChunks", "Landscape", "Vegetation"]:
		var w := world.get_node_or_null(nm)
		n += w.find_children("*", "", true, false).size() if w != null else 0
	return n


func _land_cached() -> int:
	var n := 0
	for f in ["land_foliage.webp", "land_impostor.webp", "nature_atlas.webp"]:
		n += 1 if ResourceLoader.has_cached("res://assets/textures/" + f) else 0
	return n


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	TestMode.reset_toggles()
	TestMode.god = true
	host.add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())
	await _f(20)
	Game.state = &"play"
	if Encounters.current != null:
		Encounters.current.enabled = false
	var p := Game.player as Player
	var city := Game.world as City
	var ls := Landscape.instance
	var veg := VegetationWorld.instance
	p.global_position = HOME
	p.velocity = Vector3.ZERO
	await _f(10)
	TestLib.check(not ls.awake and not veg.awake, "set-up: at the start of play both sleep")
	ls.played = Landscape.WAKE_AFTER - 1.0                                 # the minutes before are nothing but waiting
	veg._played = Landscape.WAKE_AFTER - 11.0
	var steps := 0
	for i in 150:
		var was: int = ls._todo.size()
		await _f(1)
		steps += 1 if ls._todo.size() != was else 0
	TestLib.check(ls.awake and veg.awake and ls._todo.is_empty() and _land_cached() == 3, "M1 [old fails] awake in the city after %.0f s of play: landscape %s, vegetation %s, %d of 3 land textures loaded" % [Landscape.WAKE_AFTER, ls.awake, veg.awake, _land_cached()])
	TestLib.check(steps >= 10 and int(veg.stats()["instances"]) == 0, "M2 %d small steps, %d plants drawn in the middle of the city" % [steps, int(veg.stats()["instances"])])
	var n0 := _own()
	for spot in TOUR:
		p.global_position = spot
		p.velocity = Vector3.ZERO
		await _f(60)
	var out_nodes: int = (city._chunks.root as Node).get_child_count()
	for b: Node in city._chunks.root.get_children():
		out_nodes += b.get_child_count()
	p.global_position = HOME
	p.velocity = Vector3.ZERO
	await _f(40)
	var ch: Variant = city._chunks
	var grown: int = ch.created_shapes
	ch._idle = 44.5                                                        # again only the waiting
	await _f(120)
	var n1 := _own()
	TestLib.check(n1 - n0 < 130, "M3 [old fails] nodes of the outer city, the landscape and the vegetation that stay after the first trip: %d -> %d" % [n0, n1])
	TestLib.check(out_nodes < 60 and city._chunks.active_count() + ch.released > 0, "M5 [old fails] the colliders of the outer city round the hero are %d nodes (%d shapes made; a node each before)" % [out_nodes, grown])
	var spare: int = ch._free.size()
	TestLib.check(grown > 100 and spare <= 6, "M4 [old fails] of %d collider shapes made for the outer city %d were freed, %d spare bodies stay" % [grown, int(ch.get(&"trimmed")), spare])
	p.global_position = TOUR[0]
	await _f(30)
	city.update_colliders(p.global_position)
	var solid := 0
	for body: StaticBody3D in ch.active.values():
		solid += 1 if is_instance_valid(body) and not body.get_shape_owners().is_empty() else 0
	TestLib.check(solid > 0 and solid == ch.active.size(), "M4 the next trip has its colliders again (%d of %d blocks)" % [solid, ch.active.size()])
