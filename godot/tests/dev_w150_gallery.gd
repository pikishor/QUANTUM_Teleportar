extends RefCounted
## Dev: which halls get a stair up to a gallery, and why not (not part of the suite).
const TIMEOUT_SECONDS := 100
func run(_h: Node) -> void:
	for t: StringName in [&"bank", &"club"]:
		if not InteriorKinds.has_type(t):
			print("no type ", t)
			continue
		var n := 0
		var why := {}
		var sz := Vector2.ZERO
		for s in 20:
			var p := InteriorGen.plan_for(t, 100 + s)
			sz = (p.rooms[0]["rect"] as Rect2).size
			if not p.galleries.is_empty():
				n += 1
			else:
				print("WHY ", s, " want ", p._gallery_want, " ", p.gallery_why)
				for w in p.gallery_why:
					why[w] = int(why.get(w, 0)) + 1
		print("GAL %s %d/20 h %.1f size %s %s" % [t, n, float(InteriorGen.plan_for(t, 100).rooms[0]["h"]), sz, why])
	TestLib.check(true, "x")
