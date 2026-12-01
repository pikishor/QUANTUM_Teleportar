class_name WeaponDefsW134
extends RefCounted
## Roster pack of wave 134 (owner round 9 item 4: "sci-fi energy weapons, Halo is the inspiration", original names, shapes, colours and sounds): four energy weapons of the ENERGY wheel class, merged
## into WeaponDefs by its PACKS hook (`tables()`, the format of weapon_defs_v3.gd). Their mechanics run in scripts/player/energy_w134.gd (hooks in PlayerWeapon marked w134-weapons):
##   w_solar   SOLAR BOLTCASTER   fast glowing amber bolts; every bolt adds heat (the bar under the crosshair), held too long it OVERHEATS and VENTS (side vents open, steam, 1.5 s locked); ALT vents at once.
##   w_hex     HEXCHARGE PISTOL   a quick tap fires a light violet bolt; hold to charge (0.85 s): the charged shot breaks a frontal shield and hits armour (heavies, drones, vehicles) x ARMOUR_K.
##   w_fang    EMBERFANG BLADE    melee: a single curved crimson blade from a ring hilt; a tap with a foe within LUNGE m in the aim cone LUNGES to him and strikes (a finisher); short reach, high damage.
##   w_zenith  ZENITH LONGBEAM  long range, scope (zoom 12), hold to charge (1.0 s): a teal beam that pierces up to 4 enemies in a line, heavy damage, slow.
## Pickups: one crate each on a city sidewalk (CITY_SPOTS, junctions no other crate uses), on the map like every crate; the demo grants them with the rest (DemoMode._grant_all walks WeaponDefs.IDS).
## This file must not read WeaponDefs while it builds (it is being built from it).

const IDS: Array[StringName] = [&"w_solar", &"w_hex", &"w_fang", &"w_zenith"]
## [junction x, junction z, corner sign x, corner sign z] of CityLayout (WeaponLadder.crate_pos); free junctions near the middle of the city.
const CITY_SPOTS: Array = [[7, 8, 1.0, 1.0], [9, 7, -1.0, -1.0], [6, 9, -1.0, -1.0], [10, 9, 1.0, -1.0]]
const LUNGE := 8.0                ## m: the blade's tap lunge reaches a foe this far
const ARMOUR_K := 2.0             ## the charged pistol shot against armour

const DEFS := {
	&"w_solar": {
		"name": "SOLAR BOLTCASTER", "tag": "SBC", "kind": "hit", "family": &"energy", "mag": 60, "reserve": 300, "interval": 0.0915, "damage": 14.5, "crit": 30.0, "pellets": 1,
		"pattern": [Vector2(0.0, 0.7), Vector2(0.35, 0.6), Vector2(-0.4, 0.6), Vector2(0.2, 0.5)], "shake": 0.02, "vol": -3.0, "pitch_lo": 0.97, "pitch_hi": 1.06, "eject": 0, "flash": 1.1,
		"ads_kick": 0.6, "ads_spread": 0.45, "spread_hip": 0.019, "spread_ads": 0.007, "spread_move": 0.012, "bloom": 0.0035, "bloom_max": 0.028, "snd": &"shot_w134_solar",
		"kick": 0.0045, "kick_end": 0.0035, "kick_yaw": 0.0035, "reload": 1.7, "range": 85.0, "falloff_from": 35.0,
		"tracer": Color(1.0, 0.62, 0.18), "look": Color(1.0, 0.55, 0.15), "look_size": Vector3(0.06, 0.06, 0.45), "zoom": 58.0, "price": 420, "pierce_shield": false,
		"spin_up": 0.02, "spin_ready": 0.0, "heat_per": 0.068, "heat_cool": 0.85, "heat_lock": 1.5, "vent": true, "bolt": true,
		"tier": 3, "role": "FAST PLASMA BOLTS  WATCH THE HEAT BAR  VENTS WHEN HELD TOO LONG", "mlen": 1.0, "model_seed": 1341,
	},
	&"w_hex": {
		"name": "HEXCHARGE PISTOL", "tag": "HXP", "kind": "charge", "family": &"energy", "mag": 24, "reserve": 120, "interval": 0.2215, "damage": 80.0, "crit": 120.0, "pellets": 1,
		"pattern": [Vector2(0.0, 1.0), Vector2(0.15, 0.9)], "shake": 0.05, "vol": -2.5, "pitch_lo": 0.97, "pitch_hi": 1.05, "eject": 0, "flash": 1.5, "ads_kick": 0.6, "ads_spread": 0.4,
		"spread_hip": 0.013, "spread_ads": 0.0035, "spread_move": 0.012, "bloom": 0.0, "bloom_max": 0.0, "snd": &"shot_w134_hex",
		"kick": 0.012, "kick_end": 0.012, "kick_yaw": 0.003, "reload": 1.3, "range": 110.0, "falloff_from": 9999.0,
		"tracer": Color(0.72, 0.38, 1.0), "look": Color(0.7, 0.35, 1.0), "look_size": Vector3(0.04, 0.04, 0.24), "zoom": 56.0, "price": 360, "pierce_shield": false,
		"charge_time": 0.85, "min_charge": 0.4, "tap_shot": 0.34, "charge_break": true, "armour_k": ARMOUR_K, "pierce_n": 1, "full_snd": &"shot_w134_hexfull",
		"tier": 2, "role": "TAP FOR QUICK BOLTS  HOLD TO CHARGE A SHOT THAT BREAKS SHIELDS AND ARMOUR", "mlen": 1.0, "model_seed": 1342,
	},
	&"w_fang": {
		"name": "EMBERFANG BLADE", "tag": "EFB", "kind": "melee", "family": &"energy", "mag": 1, "reserve": -1, "interval": 0.4525, "damage": 54.0, "crit": 54.0, "pellets": 1,
		"pattern": [Vector2(-0.8, 0.2), Vector2(0.8, 0.2), Vector2(0.0, 0.5)], "shake": 0.08, "vol": -2.0, "pitch_lo": 0.95, "pitch_hi": 1.05, "eject": 0, "flash": 0.0, "ads_kick": 1.0, "ads_spread": 1.0,
		"spread_hip": 0.0, "spread_ads": 0.0, "spread_move": 0.0, "bloom": 0.0, "bloom_max": 0.0, "snd": &"shot_w134_fang",
		"kick": 0.014, "kick_end": 0.014, "kick_yaw": 0.006, "reload": 1.0, "range": 2.6, "falloff_from": 9999.0,
		"tracer": Color(1.0, 0.25, 0.18), "look": Color(1.0, 0.22, 0.15), "look_size": Vector3(0.04, 0.04, 0.8), "zoom": 58.0, "price": 380, "pierce_shield": true,
		"reach": 2.6, "cone": 0.3, "combo": [1.0, 1.15, 1.8], "combo_window": 0.85, "lunge_tap": LUNGE, "lunge_cone": 0.82, "lunge_snd": &"wm_w134_lunge",
		"burn": 6.0, "burn_time": 1.5,
		"tier": 3, "role": "TAP A FOE IN REACH OF THE LUNGE  THE BLADE CLOSES THE GAP AND CUTS", "mlen": 1.0, "model_seed": 1343,
	},
	&"w_zenith": {
		"name": "ZENITH LONGBEAM", "tag": "ZLB", "kind": "charge", "family": &"energy", "mag": 5, "reserve": 20, "interval": 1.3135, "damage": 170.0, "crit": 300.0, "pellets": 1,
		"pattern": [Vector2(0.0, 1.0)], "shake": 0.22, "vol": 0.0, "pitch_lo": 0.97, "pitch_hi": 1.03, "eject": 0, "flash": 2.4, "ads_kick": 0.5, "ads_spread": 0.1,
		"spread_hip": 0.004, "spread_ads": 0.0004, "spread_move": 0.008, "bloom": 0.0, "bloom_max": 0.0, "snd": &"shot_w134_zenith",
		"kick": 0.055, "kick_end": 0.055, "kick_yaw": 0.004, "reload": 2.8, "range": 600.0, "falloff_from": 9999.0,
		"tracer": Color(0.3, 1.0, 0.85), "look": Color(0.25, 1.0, 0.8), "look_size": Vector3(0.05, 0.05, 0.9), "zoom": 12.0, "price": 520, "pierce_shield": true,
		"charge_time": 1.0, "min_charge": 0.55, "pierce_n": 4, "beam": true,
		"tier": 4, "role": "SCOPED CHARGE BEAM  PIERCES FOUR IN A LINE  ONE SHOT DROPS AN OFFICER", "mlen": 1.0, "model_seed": 1344,
	},
}


static func tables() -> Dictionary:
	if OS.get_environment(WeaponPowerW134.OFF_ENV) == "1":                     # W134W_OLD=1: the tree as it was before wave 134 (the failing run of the new checks)
		return {}
	var crates: Array = []
	var ladder: Array = []
	var shop: Array = []
	for i in IDS.size():
		var id: StringName = IDS[i]
		var sp: Array = CITY_SPOTS[i]
		var key := "w134_%s" % String(id)
		crates.append({"key": key, "weapon": id, "name": "%s CRATE" % String(DEFS[id]["name"]).split(" ")[0], "g": Vector2i(int(sp[0]), int(sp[1])), "sx": float(sp[2]), "sz": float(sp[3])})
		ladder.append({"id": id, "route": &"crate", "crate": key, "arg": 0, "tier": int(DEFS[id]["tier"])})
		shop.append(id)
	var price := {}
	var class_of := {}
	var family_of := {}
	for id: StringName in IDS:
		price[id] = int(DEFS[id]["price"])
		class_of[id] = &"energy"
		family_of[id] = &"energy"
	return {
		"defs": DEFS, "ids": IDS, "class_of": class_of, "family_of": family_of, "price": price, "shop": shop, "ladder": ladder, "crates": crates,
		"alts": {
			&"w_solar": {"name": "VENT", "kind": "vent", "cost": 0, "cd": 0.9},
			&"w_hex": {"name": "SNAP CHARGE", "kind": "quick", "cost": 2, "mult": 1.0, "cd": 1.6},
			&"w_fang": {"name": "LUNGE", "kind": "lunge", "cost": 0, "dist": LUNGE, "mult": 3.0, "cd": 1.2},
			&"w_zenith": {"name": "SNAP BEAM", "kind": "quick", "cost": 2, "mult": 1.0, "cd": 2.2},
		},
		"hit_snd": {&"w_solar": [1.4, -2.0, &""], &"w_hex": [1.2, -1.0, &""], &"w_fang": [1.0, 1.0, &"impact_metal"], &"w_zenith": [0.5, 3.0, &"impact_metal"]},
		"tilt": {&"w_solar": 1.5, &"w_hex": 1.2, &"w_fang": 0.5, &"w_zenith": 0.7},
		"ammo_pack": {&"w_solar": 60, &"w_hex": 24, &"w_fang": 1, &"w_zenith": 5},
		"acc": {&"w_solar": 0.42, &"w_hex": 0.6, &"w_fang": 0.85, &"w_zenith": 0.7},
		"stagger": {&"w_solar": 0.3, &"w_hex": 0.9, &"w_fang": 1.2, &"w_zenith": 1.6},
		"vfx_class": {&"w_solar": &"flux", &"w_hex": &"arc", &"w_fang": &"melee", &"w_zenith": &"beam"},
		"anim_class": {&"w_solar": "rifle", &"w_hex": "rifle", &"w_fang": "rifle", &"w_zenith": "rifle"},
		"spec": {
			&"w_solar": {"reach": 0.78, "gr": Vector3(0.0, -0.1, 0.5), "gl": Vector3(0.0, -0.075, 0.22)},
			&"w_hex": {"reach": 0.6, "gr": Vector3(0.0, -0.085, 0.2), "gl": Vector3(-0.025, -0.1, 0.14)},
			&"w_fang": {"reach": 1.0, "gr": Vector3(0.0, 0.0, 0.86), "gl": Vector3(0.0, 0.0, 0.98)},
			&"w_zenith": {"reach": 1.0, "gr": Vector3(0.0, -0.07, 0.86), "gl": Vector3(0.0, -0.06, 0.46)},
		},
	}
