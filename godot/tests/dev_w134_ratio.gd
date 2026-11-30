extends RefCounted
func run(_h: Node) -> void:
	var base := BalanceModel.weapon_dps(&"carbine")
	var by := {}
	for id: StringName in WeaponDefs.IDS:
		var d: Dictionary = WeaponDefs.DEFS[id]
		var k := String(d["kind"]) + ("_bid" if d.has("bid") else "")
		var r := BalanceModel.weapon_dps(id) / base
		if not by.has(k):
			by[k] = []
		(by[k] as Array).append(r)
	for k in by:
		var a: Array = by[k]
		a.sort()
		print("RATIO %s n %d min %.2f med %.2f max %.2f" % [k, a.size(), a[0], a[a.size() / 2], a[a.size() - 1]])
