class_name WeaponPowerW134
extends RefCounted
## OWNER ROUND 9 item 3 (wave 134): "the guns are good but I want more damage in them, or more guns having more damage". Applied once to the merged WeaponDefs.DEFS (hook in weapon_defs.gd):
##   1. every hero weapon hits BOOST x harder (damage, crit and the damage keys of its mechanics), so a trooper (80 hp) drops one body hit sooner with most guns;
##   2. the weak ones are lifted further: a weapon whose sustained dps (the BalanceModel formula) is under WEAK_BELOW of the carbine's climbs toward WEAK_TO (at most WEAK_MAX more), so no gun feels like a pea shooter;
##   3. HEAVY hitters (slow, big rounds) get HEAVY_K more per round on top, never above HEAVY_CAP of the carbine's dps (the balance band of tests/test_balance2.gd is 0.62 .. 1.7).
## The blast arsenal (defs with a `bid`) keeps its real numbers in BlastTable: its defs are scaled by BOOST for the cards and the model, and BlastTable._dmg_mult multiplies a hero blast by blast_k().
## Bosses keep their length: Difficulty.boss_hp gains BOSS_HP_K (bosses may get more health, never fewer phases). W134W_OLD=1 switches all of it off (the old numbers, for the failing check).

const BOOST := 1.25
## w141 quantum amp (docs/design/quantum_amped.md): every hero weapon hits AMP x harder on top, and no single round is below ROUND_FLOOR (pellet guns and melee excepted), so the weakest hero gun
## out-damages the strongest guns of other open-world shooters. Enemy health scales by ENEMY_HP_K (Progress.enemy_hp_mult) so fights stay fights; the hero's 40 hp per 2 s cap is untouched.
const AMP := 3.2
const ROUND_FLOOR := 50.0
const ENEMY_HP_K := 3.2
const WEAK_BELOW := 0.88
const WEAK_TO := 0.95
const WEAK_MAX := 2.0
const HEAVY_K := 1.2
const HEAVY_CAP := 1.6
const BOSS_HP_K := 1.1
## The heavy hitters of the old roster: one big round, a slow cycle.
const HEAVY: Array[StringName] = [&"magnum", &"revolver", &"amr", &"bolt", &"railgun", &"rail", &"scatter", &"sawn", &"xbow", &"emaul"]
## Weapons that already drop a trooper with one round and keep their numbers.
const KEEP: Array[StringName] = []
## The damage keys of the mechanics that scale with the round.
const KEYS: Array[String] = ["damage", "crit", "blast_damage", "splash_dmg", "stick_dmg", "shock_dmg"]
## The hero accuracy of the base roster (BalanceModel.ACC0 is the source; read here without touching BalanceModel while WeaponDefs builds).
const BASE_ACC := {
	&"carbine": 0.45, &"scatter": 0.55, &"lance": 0.70, &"grenade": 0.80, &"burst": 0.50, &"rail": 0.70, &"flux": 0.35, &"gravity": 0.80, &"minigun": 0.35,
	&"akimbo": 0.42, &"arc": 0.50, &"revolver": 0.55, &"whip": 0.85, &"blade": 0.85, &"pistol": 0.5, &"marksman": 0.65, &"breacher": 0.55, &"rocket": 0.8,
	&"swarm": 0.35, &"vector": 0.4, &"battle": 0.55, &"sawn": 0.55, &"auto": 0.5, &"bolt": 0.75, &"dmr": 0.6, &"knife": 0.85,
	&"magnum": 0.5, &"mpistol": 0.38, &"stun": 0.6, &"ranger": 0.45, &"bullpup": 0.5, &"lmg": 0.4, &"amr": 0.7, &"xbow": 0.8, &"flame": 0.5, &"katana": 0.85, &"bat": 0.85,
	&"qsuper": 0.5, &"qlink": 0.5, &"qcollapse": 0.8, &"qblink": 0.5, &"qphase": 0.45, &"qstasis": 0.5,
	&"eplasma": 0.5, &"erepeat": 0.4, &"espike": 0.5, &"ebeam": 0.7, &"eblade": 0.85, &"emaul": 0.85, &"epod": 0.7, &"railgun": 0.7, &"chaingun": 0.35, &"cmissile": 0.8, &"napalm": 0.8, &"sing": 0.8, &"orbital": 0.8, &"seeker": 0.85, &"tknife": 0.7,
}
const OFF_ENV := "W134W_OLD"

static var factors := {}        ## id -> the factor applied (tests and the TTK table read it)


static func off() -> bool:
	return OS.get_environment(OFF_ENV) == "1"


static func carbine_k() -> float:
	return 1.0 if off() else BOOST * AMP


static func blast_k() -> float:
	return 1.0 if off() else BOOST * AMP


static func enemy_hp_k() -> float:
	return 1.0 if off() else ENEMY_HP_K


static func boss_hp_k() -> float:
	return 1.0 if off() else BOSS_HP_K


## The merged defs with the round-9 damage applied (a new dictionary of new rows; the constant tables are not touched).
static func apply(defs: Dictionary, acc: Dictionary) -> Dictionary:
	if off():
		return defs
	var base := _dps(defs.get(&"carbine", {}), 0.45)
	var out := {}
	for id: StringName in defs:
		var d: Dictionary = (defs[id] as Dictionary).duplicate()
		if KEEP.has(id):                                                     # already a one-shot weapon: it keeps its numbers
			out[id] = d
			factors[id] = 1.0
			continue
		var f := BOOST * AMP
		if not d.has("bid") and base > 0.0:
			var r := _dps(d, float(acc.get(id, 0.5))) / base
			if r > 0.0 and r < WEAK_BELOW:
				f *= minf(WEAK_TO / r, WEAK_MAX)
			elif HEAVY.has(id) and r > 0.0:
				f *= clampf(HEAVY_CAP / r, 1.0, HEAVY_K)
		for k in KEYS:
			if d.has(k):
				var v := float(d[k]) * f
				d[k] = snappedf(v, 0.1 if v < 5.0 else (0.5 if v < 40.0 else 1.0))
		if d.has("damage") and not d.has("bid") and int(d.get("pellets", 1)) <= 1 and String(d.get("kind", "")) != "melee" and float(d.get("interval", 1.0)) >= 0.3 and float(d["damage"]) < ROUND_FLOOR:
			d["damage"] = ROUND_FLOOR
		factors[id] = f
		out[id] = d
	return out


## Sustained damage per second of a def (BalanceModel.weapon_dps without the hero gear), for the weak / heavy rules.
static func _dps(d: Dictionary, acc: float) -> float:
	if d.is_empty():
		return 0.0
	var kind := String(d["kind"])
	var dmg := float(d["damage"]) * float(d.get("pellets", 1))
	var interval := float(d["interval"])
	var mag := float(d["mag"])
	var reload := float(d["reload"])
	match kind:
		"charge":
			var cycle := interval + float(d.get("charge_time", 1.0)) * 0.7
			return dmg * acc / cycle * mag / (mag + reload / cycle)
		"throw":
			var well := float(d.get("well_dps", 0.0)) * float(d.get("well_time", 0.0)) * 0.5
			var cycle2 := interval + 0.3
			return (dmg + well) * acc / cycle2 * mag / (mag + reload / cycle2)
		"melee":
			var combo: Array = d.get("combo", [1.0])
			var avg := 0.0
			for c in combo:
				avg += float(c)
			return dmg * (avg / float(combo.size())) * acc / interval * 0.4
	var burst := float(d.get("burst", 1))
	var mag_time := mag * interval / burst
	var dps := dmg * burst * acc / interval * (mag_time / (mag_time + reload))
	if d.has("chain"):
		dps *= 1.0 + float(d["chain_k"]) * 0.5
	return dps
