extends RefCounted
## w134-weapons: the time-to-kill table of the hero roster (sustained BalanceModel dps on NORMAL, chapter 1; hero accuracy of BalanceModel.ACC).
## Columns: damage per round, shots to drop a trooper (operative 80 hp, body hits), TTK in seconds vs a trooper (80), an officer (shield trooper 150), a heavy (230), a car (120 hp, the
## vehicle rule of PlayerWeapon: 9 x damage / 14 per hit) and a boss (overseer of chapter 3 on NORMAL), and the dps next to the carbine. Run: tools/test.sh tests/dev_w134_ttk.gd

const SHOW: Array[StringName] = [&"pistol", &"magnum", &"revolver", &"flux", &"vector", &"carbine", &"ranger", &"battle", &"marksman", &"dmr", &"scatter", &"breacher", &"rail", &"bolt", &"amr", &"lance",
	&"lmg", &"minigun", &"blade", &"katana", &"knife", &"eplasma", &"erepeat", &"ebeam", &"eblade", &"railgun", &"chaingun", &"pl_rifle", &"ch_pistol", &"en_blade", &"bm_rifle"]


func run(_host: Node) -> void:
	var M := BalanceModel
	var base := M.weapon_dps(&"carbine", 0, 1)
	var boss := float(M.boss_row(2, 1, &"overseer", 1.0)["hp"])
	print("TTK | id | class | dmg | shots trooper | trooper s | officer s | heavy s | car s | boss s | dps/carbine")
	for id: StringName in SHOW:
		if not WeaponDefs.DEFS.has(id):
			continue
		var d: Dictionary = WeaponDefs.DEFS[id]
		var dps := M.weapon_dps(id, 0, 1)
		var dmg := float(d["damage"]) * float(d.get("pellets", 1))
		var car_dps := dps * 9.0 / 14.0 / maxf(M.hero_mult(0, 1), 0.01)
		print("TTK | %s | %s | %.1f | %d | %.2f | %.2f | %.2f | %.2f | %.1f | %.2f" % [id, WeaponDefs.CLASS_OF.get(id, &"?"), dmg, ceili(80.0 / maxf(dmg * M.hero_mult(0, 1), 0.1)),
			M.op_hp(0, 1) / dps, M.op_hp(0, 1, &"shield") / dps, M.op_hp(0, 1, &"heavy") / dps, 120.0 / car_dps, boss / dps, dps / base])
	var cls := {}
	for id: StringName in WeaponDefs.IDS:
		var c: StringName = WeaponDefs.CLASS_OF.get(id, &"?")
		if not cls.has(c):
			cls[c] = []
		(cls[c] as Array).append(M.op_hp(0, 1) / M.weapon_dps(id, 0, 1))
	for c: StringName in cls:
		var a: Array = cls[c]
		a.sort()
		print("CLASS | %s | n %d | trooper ttk median %.2f s | min %.2f | max %.2f" % [c, a.size(), a[a.size() / 2], a[0], a[a.size() - 1]])
	print("BOSS | carbine ttk on NORMAL: min %.1f s max %.1f s" % [_boss_min(), _boss_max()])


func _boss_min() -> float:
	var t := 999.0
	for ch in BalanceModel.CHAPTERS:
		for b: Dictionary in BalanceModel.bosses_at(ch):
			t = minf(t, float(BalanceModel.boss_row(ch, 1, b["enemy"], b["hp_mult"])["ttk"]))
	return t


func _boss_max() -> float:
	var t := 0.0
	for ch in BalanceModel.CHAPTERS:
		for b: Dictionary in BalanceModel.bosses_at(ch):
			t = maxf(t, float(BalanceModel.boss_row(ch, 1, b["enemy"], b["hp_mult"])["ttk"]))
	return t
