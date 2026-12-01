class_name ShotgunW135
extends RefCounted
## WAVE 135 (w135-polish, critic w134: "g_twinbore needs 5 blasts at 10 m, it feels weak"). The TWIN BORE is a strong close-range double barrel: a choked pattern (the SAWN SPLITTER a little tighter too) (most of its 14 pellets
## land on a man at 10 m) and more damage per pellet (power 1.15 -> 1.3 of the carbine's sustained dps, inside the balance band), full damage to 12 m. Applied once to the merged defs before
## WeaponPowerW134 (hook in weapon_defs.gd). The knock of a pellet weapon is one push per blast (WeaponMech._push_once), not one per pellet.
## W135S_OLD=1 = the old numbers and the per-pellet knock (for the failing check, tests/test_shotgun_ttk_w135.gd).

const OFF_ENV := "W135S_OLD"
const TUNE := {
	&"g_twinbore": {"spread_hip": 0.05, "spread_ads": 0.033, "falloff_from": 12.0, "power_from": 1.15, "power_to": 1.3},
	&"sawn": {"spread_hip": 0.07, "spread_ads": 0.05, "falloff_from": 9.0},          # the other double barrel: 4 blasts and a reload (2.6 s) at 10 m before, a tighter pattern now
}


static func off() -> bool:
	return OS.get_environment(OFF_ENV) == "1"


static func tune(defs: Dictionary) -> Dictionary:
	if off():
		return defs
	for id: StringName in TUNE:
		if not defs.has(id):
			continue
		var t: Dictionary = TUNE[id]
		var d: Dictionary = (defs[id] as Dictionary).duplicate()
		var k := float(t.get("power_to", 1.0)) / float(t.get("power_from", 1.0))
		for key in ["damage", "crit"]:
			if d.has(key):
				var v := float(d[key]) * k
				d[key] = snappedf(v, 0.1 if v < 5.0 else (0.5 if v < 40.0 else 1.0))
		for key in ["spread_hip", "spread_ads", "falloff_from"]:
			if t.has(key):
				d[key] = t[key]
		defs[id] = d
	return defs
