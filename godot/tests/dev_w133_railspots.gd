extends RefCounted
## w133-fixes: where every kind of track piece is (route, metres u) for the look bot (tests/bot_rail_ships.gd "r:" views).
func run(_h: Node) -> void:
	RailNet.ensure()
	for r in RailNet.routes():
		var s: PackedFloat32Array = r["s"]
		var mode: PackedByteArray = r["mode"]
		var out := "RAILSPOT %s style %s len %.0f" % [r["id"], r["style"], float(r["len"])]
		for v: Dictionary in r["viaducts"]:
			out += " | viaduct %s water %s u %.0f-%.0f" % [v.get("name", ""), v.get("water", false), s[int(v["i0"])], s[mini(int(v["i1"]), s.size() - 1)]]
		for st: Dictionary in r["stations"]:
			out += " | station %s u %.0f" % [st.get("name", ""), float(st["s"])]
		for c: Dictionary in r["crossings"]:
			out += " | crossing level %s u %.0f" % [c.get("level", false), s[int(c["i"])]]
		var t0 := -1
		for i in mode.size():
			if mode[i] == RailNet.MODE_TUNNEL and t0 < 0:
				t0 = i
			elif mode[i] != RailNet.MODE_TUNNEL and t0 >= 0:
				out += " | tunnel u %.0f-%.0f" % [s[t0], s[i]]
				t0 = -1
		print(out)
	OutskirtsSites.ensure()
	for st: Dictionary in OutskirtsSites.list:
		if String(st["kind"]) == "mine":
			print("RAILSPOT mine %s" % [st])
