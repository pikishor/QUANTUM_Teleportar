class_name Progress
extends Node
## Campaign progress (Game.progress, child of Missions): the credit wallet, shop upgrades, reputation, the sector to resume, the best score and the tutorial flag,
## saved with ConfigFile in user://save.cfg (settings and the best score for the title live in user://settings.cfg, written by the HUD's UiSettings).
##
## Credits come from score gains (a kill or a core is worth 40 % of its score in credits) and from contract rewards (add_credits). The shop (buy) spends them on the
## six Upgrades; reputation (-25..100) moves the shop price and the contract payout. Autosave: when a sector is cleared, on pause, on death and when the tutorial ends
## (never under Game.autostart, i.e. tools / tests / bots, unless a test turns `autosave_enabled` on and points `path` at a temp file).
## Campaign extras (scripts/missions/campaign_runner.gd): `unlocked` (how many chapters the chapter select offers: kept by new_campaign(), reset by a NEW GAME since w138, saved as campaign/unlocked, older saves get sector + 1) and
## `checkpoint` (the scripted chapter's last checkpoint {chapter, step, pos, tp, goal?}, saved in the [checkpoint] section and cleared when the chapter ends). Both are new optional keys of
## SAVE_VERSION 1+: files without them load as before, and builds that do not know them ignore them. start_chapter(i) (title / pause chapter select) replays an unlocked chapter keeping the wallet.
## Lifecycle: new_game starts a fresh campaign (credits, upgrades, reputation reset; the tutorial flag and the best score survive), continue_game() resumes the saved
## sector with its credits and upgrades. Upgrades go live through the static Upgrades class (also applied to the player's magazine on purchase).

signal changed
signal purchased(id: StringName, level: int)
signal saved
signal save_failed
signal reputation_changed(rep: int)
signal mission_result(result: Dictionary)      ## a mission was finished and MissionRewards paid it out (the result card shows it; scripts/progress/mission_rewards.gd)

## SAVE_VERSION 2 (save hardening wave): files of version 1 migrate on load (migrate_cf); a file written by a newer build is left alone. A good save is copied to path + ".bak"
## before each write and the backup is read when the main file is missing its header or damaged.
const SAVE_VERSION := 2
const MIN_VERSION := 1
const DEFAULT_PATH := "user://save.cfg"
const SCORE_TO_CREDITS := 0.4
const REP_MIN := -25
const REP_MAX := 100
const REP_TIERS: Array[String] = ["SUSPECT", "UNKNOWN", "TRUSTED", "LEGEND"]

var path := DEFAULT_PATH
var autosave_enabled := false
var save_gap_ms := 0                    ## > 0 in the live game (set in _ready): frequent autosaves are coalesced (soft_save)
var bak_gap_s := 0                      ## > 0 in the live game: the .bak is rotated at most this often
var _save_pending := false
var _last_save_ms := -1000000
var _fail_streak := 0
var credits := 0
var earned_total := 0                   ## every credit paid in this session (add_credits > 0); MissionRewards measures what one mission earned with it
var levels := {}                        ## id -> level (mirrors Upgrades.levels)
var reputation := 0
var sector := 0                         ## chapter index "Continue" resumes at
var best := 0
var tutorial_done := false
var cine_seen: Array[StringName] = []     ## one-time cinematics already shown (garage_reveal, teleporter_first); saved under [flags]
var contracts_done := 0
var contracts_failed := 0
var bosses_cleared: Array[int] = []      ## chapters whose Vael Overseer is down (saved)
var unlocked := 1                       ## chapters the chapter select offers (>= 1, saved, never lowered by a new campaign)
var checkpoint: Dictionary = {}          ## the running scripted chapter's checkpoint (see CampaignRunner), {} when none
var started := false                     ## w137: the campaign was played up to a pause or a death at least once: the title offers CONTINUE even before any credit or checkpoint
var roam_pos := Vector3.ZERO             ## w131-casual SAVE ANYWHERE: where the hero stood on foot in the open world at the last pause (CasualW131); ZERO = none
var side_done := {}                      ## side mission id -> completions (saved in [side])
var side_best := {}                      ## side mission id -> best time in seconds (saved in [side])
var heist_done := {}                      ## heist id -> completions (optional [heist] section)
var arena := {}                           ## boss rush / arena tallies (optional [arena] section): rush_<diff> best times, clear_<diff>, wave_best, score_best, runs
var story_done := {}                      ## THE LONG TOMORROW (docs/STORY.md, scripts/story/story_runner.gd): story mission id -> completions (optional [story] section; older files load as {} = mission 1)
var story_cp := {}                        ## the story mission under way {id, step}: a quit mid-mission resumes at that step ({} when none)
var story_seen: Array[StringName] = []    ## story cutscenes already played (brief_<id>, beat_<id>_<n>, end), so CONTINUE does not replay them
var safehouses_owned: Array[StringName] = []   ## owned safehouse ids (optional [safehouse] section, scripts/progress/safehouses.gd)
var safehouse_lv := {}                    ## "<house>:<upgrade>" -> level 1..2
var safehouse_save: StringName = &""       ## the house of the last fast save ("" none)
var faction_rep := {}                    ## camp id -> reputation -100..100 (Factions; optional [faction] section, older files load as {} = all neutral)
var companion_met := false              ## the Vael defector ally has been recruited at least once (optional [companion] section; older files load as false)
var last_save_ok := false
var collectibles: Collectibles                  ## I2: the 30 shards (saved in [collectibles])
var hero := HeroLook.new()                      ## G2: suit, colour scheme and accent of the hero (saved in [hero])
var garage := Garage.new()                      ## E3 / E6: the player's own car (saved in [garage])
var achievements: Achievements                  ## I3: 25 achievements (saved in [achievements] and [ach_stats])

var _last_score := 0
var _frac := 0.0
var _in_score := false
var _continue_pending := false
var _select_pending := false            ## start_chapter() is starting a run that keeps the wallet (no continued flag: the saved interior is not resumed)
static var W137M_QUIET_OFF := OS.get_environment("W137M_QUIET_OFF") == "1"     ## checker switch: the loud CONTINUE of the first w137 build (tests prove the quiet one against it)
const STORY_ACT_MAX := 6                ## w137-missions #2: the highest gate of the economy (HEIST_CHAPTER datacenter, SAFEHOUSE_CHAPTER bunker)
var fresh_game := false                 ## the last new_game was a NEW game (progress reset; the map forgets its discovery too)
var continued := false                  ## the last new_game was a CONTINUE (scripts/interiors_gameplay/ resumes the saved interior)


func _init() -> void:
	collectibles = Collectibles.new()
	add_child(collectibles)
	achievements = Achievements.new()
	add_child(achievements)
	hero.changed.connect(_on_hero_look)
	achievements.unlocked.connect(_on_achievement_cosmetic)
	collectibles.changed.connect(func(_n: int) -> void: achievements.evaluate(); changed.emit())


func _ready() -> void:
	Game.progress = self
	add_to_group(&"progress")
	autosave_enabled = not Game.autostart
	achievements.enabled = not Game.autostart
	if autosave_enabled:
		save_gap_ms = 2000
		bak_gap_s = 60
		load_file()
	set_process(false)
	save_failed.connect(func() -> void: Game.message.emit("SAVE FAILED - CHECK STORAGE", 3.0))
	Game.new_game.connect(_on_new_game)
	Game.score_changed.connect(_on_score)
	Game.state_changed.connect(_on_state)
	Game.sector_cleared.connect(_on_cleared)
	Game.player_died.connect(_on_died)


func _exit_tree() -> void:
	if _save_pending and autosave_enabled:
		save_file()
	if Game.progress == self:
		Game.progress = null
		Upgrades.reset()
		WeaponDefs.reset_unlocked()
		Attachments.reset()
		Gear.reset()
		SkillTree.reset()
		Crafting.reset()
		MissionRewards.reset()


# --- pure rules (static, tested) ------------------------------------------------------------------------------------

## 0 SUSPECT (< 0), 1 UNKNOWN (0..9), 2 TRUSTED (10..39), 3 LEGEND (40+).
static func rep_tier(rep: int) -> int:
	if rep < 0:
		return 0
	if rep < 10:
		return 1
	return 2 if rep < 40 else 3


static func rep_name(rep: int) -> String:
	return REP_TIERS[rep_tier(rep)]


## Shop price factor: SUSPECT pays 10 % more, TRUSTED gets 10 % off, LEGEND 20 % off.
static func rep_discount(rep: int) -> float:
	return [-0.10, 0.0, 0.10, 0.20][rep_tier(rep)]


## Contract payout factor: SUSPECT -10 %, TRUSTED +10 %, LEGEND +25 %.
static func rep_bonus(rep: int) -> float:
	return [-0.10, 0.0, 0.10, 0.25][rep_tier(rep)]


## Difficulty per sector (chapter index 0-based): enemy health, extra enemies per group, payout and time-limit factors.
static func difficulty(chapter: int) -> Dictionary:
	var c := float(maxi(chapter, 0))
	return {
		"hp": 1.0 + 0.10 * minf(c, 12.0),
		"extra": mini(int(c * 0.5), 3),
		"reward": (1.0 + 0.20 * minf(c, 12.0)) * Difficulty.mult("credits"),
		"time": maxf(0.7, 1.0 - 0.05 * c),
	}


## Enemy health factor of the current sector (EnemyManager.spawn applies it): 1.0 without a progress node.
static func enemy_hp_mult() -> float:
	var ch := 0
	if is_instance_valid(Game.story):
		ch = int(Game.story.get("chapter"))
	return float(difficulty(ch)["hp"]) * Difficulty.mult("hp")


## Boss health factor: the gentler boss curve times the difficulty setting.
static func boss_hp_mult() -> float:
	return Difficulty.boss_hp(Difficulty.story_chapter()) * Difficulty.mult("hp")


# --- hero look (G2) -------------------------------------------------------------------------------------------------

## An achievement's cosmetic is worn at once: the suit or colour scheme that waits for it is equipped (the look screen can change it back).
func _on_achievement_cosmetic(id: StringName) -> void:
	var cos := ""
	for d in Achievements.DEFS:
		if d[0] == id:
			cos = String(d[6])
	if cos == "":
		return
	var cl: Array = achievements.cosmetics
	for sid: StringName in HeroLook.SUIT_ORDER:
		if HeroLook.item_need("suit:%s" % sid) == cos:
			hero.equip_suit(sid, cl)
	for i in HeroLook.scheme_count():
		if HeroLook.item_need("scheme:%d" % i) == cos:
			hero.equip_scheme(i, cl)


func _on_hero_look() -> void:
	var pl := Game.player
	if is_instance_valid(pl) and pl.get(&"body") is PlayerBody:
		(pl.get(&"body") as PlayerBody).apply_look(hero)
	changed.emit()
	soft_save()


## Buys an item ("suit:<id>", "scheme:<i>", "accent") with credits. False when it is free, earned by achievement, owned, unknown or too dear.
func buy_look(key: String) -> bool:
	var price := HeroLook.item_price(key)
	if price <= 0 or HeroLook.item_need(key) != "" or hero.owned.has(key) or not spend(price):
		return false
	hero.grant(key)
	purchased.emit(StringName(key), 1)
	changed.emit()
	soft_save()
	return true


# --- wallet, shop ---------------------------------------------------------------------------------------------------

func add_credits(n: int) -> void:
	if n == 0:
		return
	if n > 0 and not _in_score:
		SkillTree.add_xp(int(float(n) / SkillTree.CREDITS_PER_XP))      # mission, contract and activity payouts
	credits = maxi(0, credits + n)
	if n > 0:
		earned_total += n
	changed.emit()


## Score that is not paid out in credits as well (a contract's bonus): the score-to-credits conversion skips it.
func bonus_score(n: int) -> void:
	_last_score += n
	Game.add_score(n)


func spend(n: int) -> bool:
	if n < 0 or n > credits:
		return false
	credits -= n
	changed.emit()
	return true


func level(id: StringName) -> int:
	return int(levels.get(id, 0))


## Shop price factor: the reputation tier plus the faction of the hero's district (Factions.price_discount: allied -10 %, hostile +15 %).
func shop_discount() -> float:
	return rep_discount(reputation) + Factions.price_discount(self)


func price(id: StringName) -> int:
	return Upgrades.price(id, level(id), shop_discount())


func can_buy(id: StringName) -> bool:
	if not id in Upgrades.IDS or level(id) >= Upgrades.MAX_LEVEL:
		return false
	return credits >= price(id)


## Buy the next level of an upgrade. Returns false at the top level, with too few credits or for an unknown id.
func buy(id: StringName) -> bool:
	if not can_buy(id):
		return false
	credits -= price(id)
	_set_level(id, level(id) + 1)
	purchased.emit(id, level(id))
	changed.emit()
	soft_save()
	return true


## A free level (contract reward). `id` empty = a random upgrade that is not maxed. Returns the id, or &"" when everything is maxed.
func grant_upgrade(id := &"", rng: RandomNumberGenerator = null) -> StringName:
	if id == &"" or level(id) >= Upgrades.MAX_LEVEL:
		var open: Array[StringName] = []
		for u: StringName in Upgrades.IDS:
			if level(u) < Upgrades.MAX_LEVEL:
				open.append(u)
		if open.is_empty():
			return &""
		var i := rng.randi() % open.size() if rng != null else randi() % open.size()
		id = open[i]
	_set_level(id, level(id) + 1)
	purchased.emit(id, level(id))
	changed.emit()
	return id


func _set_level(id: StringName, lvl: int) -> void:
	levels[id] = clampi(lvl, 0, Upgrades.MAX_LEVEL)
	levels = Upgrades.set_levels(levels)
	_apply_to_player(true)


## The magazine is the one upgrade that has to be pushed into live state (the others are read when used). `top_up` gives the new rounds at once (a purchase), otherwise the
## rounds are only clamped to the new size (a campaign reset).
func _apply_to_player(top_up := false) -> void:
	var p := Game.player
	if not is_instance_valid(p) or p.get(&"mag") == null:
		return
	if p.get(&"max_hp") != null:                                   # the HEALTH upgrade: a purchase raises the maximum and gives the extra health at once
		var old_max := float(p.get(&"max_hp"))
		var new_max := Upgrades.max_hp()
		if not is_equal_approx(old_max, new_max):
			p.set(&"max_hp", new_max)
			if top_up and new_max > old_max:
				p.set(&"hp", float(p.get(&"hp")) + new_max - old_max)
	var w: Variant = p.get(&"weapon")
	if w is PlayerWeapon:
		(w as PlayerWeapon).apply_upgrades(top_up)                 # every weapon's magazine follows its own base
		return
	var before := int(p.get(&"mag"))
	var size := Upgrades.mag_size()
	p.set(&"mag", size)
	var ammo := int(p.get(&"ammo"))
	p.set(&"ammo", ammo + maxi(size - before, 0) if top_up else mini(ammo, size))


## Weapons: the shop sells the three alien weapons (WeaponDefs.price, reputation discount); an owned weapon is saved with the campaign.
func weapon_price(id: StringName) -> int:
	return WeaponDefs.price(id, shop_discount())


## Skill tree (SkillTree): points come from levelling; the shop's respec refunds every rank for credits.
func buy_skill(id: StringName) -> bool:
	if not SkillTree.buy(id):
		return false
	Crafting.refresh_weapon()                               # crafted perks scale with the tree
	changed.emit()
	return true


func respec_skills() -> bool:
	var price := SkillTree.respec_price()
	if SkillTree.spent() == 0 or credits < price:
		return false
	credits -= price
	SkillTree.respec()
	Crafting.refresh_weapon()
	changed.emit()
	if not W137M.old:
		soft_save()                                                 # w137-missions #21: the credits spent on a respec were lost on a restart
	return true


## Throwables and gadgets (Gear): bought with credits (reputation discount), equipped into the two slots, four saved loadouts.
func gear_price(id: StringName) -> int:
	var base := Economy.gear_price(id)
	return 0 if base <= 0 else maxi(5, int(roundf(float(base) * (1.0 - shop_discount()) / 5.0)) * 5)


func buy_gear(id: StringName) -> bool:
	if not (Gear.is_throwable(id) or Gear.is_gadget(id)) or Gear.is_owned(id) or credits < gear_price(id):
		return false
	credits -= gear_price(id)
	Gear.give(id)
	changed.emit()
	soft_save()
	return true


## Equips an owned throwable / gadget (an unowned one is bought first). id "" empties the gadget slot.
func equip_gear(id: StringName) -> bool:
	if id != &"" and not Gear.is_owned(id) and not buy_gear(id):
		return false
	if not Gear.equip(id):
		return false
	changed.emit()
	soft_save()
	return true


func save_loadout(i: int) -> bool:
	if not Gear.save_loadout(i):
		return false
	soft_save()
	return true


func apply_loadout(i: int) -> bool:
	if not Gear.apply_loadout(i):
		return false
	changed.emit()
	soft_save()
	return true


## Attachments: bought with credits (reputation discount), equipped per weapon, saved in the "attachments" section.
func part_price(part: StringName) -> int:
	return Attachments.price(part, shop_discount())


func buy_part(part: StringName) -> bool:
	if not Attachments.PARTS.has(part) or Attachments.is_owned(part) or credits < part_price(part):
		return false
	credits -= part_price(part)
	Attachments.give(part)
	changed.emit()
	soft_save()
	return true


## Equip (or take off) an owned part and make the weapon in hand pick up the new numbers.
func equip_part(weapon: StringName, part: StringName) -> bool:
	if not Attachments.toggle(weapon, part):
		return false
	MissionRewards.clear_new(part)                              # touched in the loadout: no longer NEW
	var p := Game.player
	if is_instance_valid(p) and p.get(&"weapon") is PlayerWeapon:
		(p.get(&"weapon") as PlayerWeapon).apply_upgrades(false)
	soft_save()
	return true


func can_buy_weapon(id: StringName) -> bool:
	return WeaponDefs.DEFS.has(id) and id != &"carbine" and not WeaponDefs.is_owned(id) and credits >= weapon_price(id)


func buy_weapon(id: StringName) -> bool:
	if not can_buy_weapon(id):
		return false
	credits -= weapon_price(id)
	CrateReveal.next_source = "PURCHASED"
	_give_weapon(id)
	CrateReveal.next_source = ""
	changed.emit()
	soft_save()
	return true


## Unlock a weapon for free (a boss drop, a pickup, the shop after paying); the player's weapon node learns about it at once.
func _give_weapon(id: StringName) -> void:
	var p := Game.player
	if is_instance_valid(p) and p.get(&"weapon") is PlayerWeapon:
		(p.get(&"weapon") as PlayerWeapon).grant(id)
	elif WeaponDefs.unlock(id):
		CrateReveal.request(id)
	purchased.emit(id, 1)


func grant_weapon(id: StringName) -> bool:
	if WeaponDefs.is_owned(id) or not WeaponDefs.DEFS.has(id):
		return false
	CrateReveal.next_source = "MISSION REWARD"
	_give_weapon(id)
	CrateReveal.next_source = ""
	changed.emit()
	return true


func add_reputation(n: int) -> void:
	var before := reputation
	reputation = clampi(reputation + n, REP_MIN, REP_MAX)
	if reputation != before:
		reputation_changed.emit(reputation)
		changed.emit()


## A side mission was finished: pay, reputation, tally and best time.
func complete_side(mid: StringName, pay: int, rep: int, time: float) -> void:
	side_done[mid] = int(side_done.get(mid, 0)) + 1
	if not side_best.has(mid) or time < float(side_best[mid]):
		side_best[mid] = snappedf(time, 0.1)
	add_credits(int(roundf(float(pay) * Factions.pay_mult(self, mid))))
	add_reputation(rep)
	Crafting.award(&"side")
	if Factions.job_client(mid) != &"":
		Factions.add_rep(self, Factions.job_client(mid), Factions.JOB_REP)
	soft_save()


# --- lifecycle ------------------------------------------------------------------------------------------------------

func new_campaign() -> void:
	credits = 0
	levels = Upgrades.set_levels({})
	reputation = 0
	sector = 0
	contracts_done = 0
	contracts_failed = 0
	bosses_cleared.clear()
	side_done.clear()
	side_best.clear()
	companion_met = false
	faction_rep.clear()
	safehouses_owned.clear()
	safehouse_lv.clear()
	safehouse_save = &""
	heist_done.clear()
	story_done.clear()
	story_cp.clear()
	story_seen.clear()
	arena.clear()
	checkpoint.clear()
	roam_pos = Vector3.ZERO
	started = false
	var judge := achievements.enabled                   # w149: the resets below emit `changed`: judged half wiped, ARSENAL paid twice on a fresh profile and announced a level
	achievements.enabled = false                        # the SkillTree reset then took back. Judged once, when everything is wiped.
	collectibles.reset()
	achievements.reset()
	garage.reset()
	hero.reset()
	WeaponDefs.reset_unlocked()
	Attachments.reset()
	Gear.reset()
	SkillTree.reset()
	Crafting.reset()
	MissionRewards.reset()
	_frac = 0.0
	_apply_to_player()
	achievements.enabled = judge
	changed.emit()


## w137-stability: called by Game.start_new_game() BEFORE new_game is emitted, so a listener that connected before Progress (AlienWorld, InteriorGameplay, the roam
## modules) reads this run's fresh_game / continued, not the last run's. W137S_OLD=1 (ProfileFiles.on false): not primed (the old order-dependent flags).
func prime_new_game() -> void:
	if not ProfileFiles.on:
		return
	continued = _continue_pending
	fresh_game = not _continue_pending and not _select_pending


static var W138_NEW_GAME := OS.get_environment("W138N_OLD") != "1"     ## w138-vehicles: NEW GAME resets the unlocked chapters (W138N_OLD=1: kept, wave 137)


func _on_new_game() -> void:
	_last_score = 0
	_frac = 0.0
	continued = _continue_pending
	fresh_game = not _continue_pending and not _select_pending
	if _continue_pending:
		_continue_pending = false
	elif _select_pending:
		_select_pending = false
	else:
		new_campaign()
		if W138_NEW_GAME and not DemoMode.active:
			unlocked = 1                                            # w138: a NEW GAME starts over at chapter 1 (score_w137: unlocked stayed 3, and with it the DEPOT safehouse, which
			                                                        # Safehouses.chapter_ok reads from it, stayed open in the new game). new_campaign() alone still keeps it (CHAPTERS select)
		if not W137M.old and not DemoMode.active:
			ProfileFiles.wipe_side()                                # w137-missions #15: a NEW game forgets the side progress files as well
		if autosave_enabled and not DemoMode.active:
			FirstLight.begin()                                      # w149: a new game starts in the sun
		if autosave_enabled:
			save_file()


func _on_score(score: int) -> void:
	var delta := score - _last_score
	_last_score = score
	if delta <= 0:
		return
	_frac += float(delta) * SCORE_TO_CREDITS * Difficulty.mult("credits")
	var whole := int(_frac)
	if whole > 0:
		_frac -= float(whole)
		_in_score = true                                    # kills already pay XP through the hit signal: the score-to-credits payout does not
		add_credits(whole)
		_in_score = false
	best = maxi(best, score)


func _chapter() -> int:
	return int(Game.story.get("chapter")) if is_instance_valid(Game.story) else sector


func _on_state(s: StringName) -> void:
	if s == &"paused" or s == &"dead":
		started = true
		if s == &"paused" and not CasualW131.old:
			var spot := CasualW131.roam_spot()                         # w131-casual: save anywhere (on foot in the open world)
			if spot != Vector3.ZERO:
				roam_pos = spot
		sector = _chapter()
		unlock(sector)
		_autosave()


func _on_cleared() -> void:
	sector = _chapter() + 1
	unlock(sector)
	checkpoint.clear()
	_autosave()


func _on_died() -> void:
	best = maxi(best, Game.score)


## DEMO MODE (scripts/demo/demo_mode.gd): starts a run that keeps the wallet, weapons and unlocks just granted (no new campaign, no scripted chapter).
func begin_sandbox_run() -> void:
	_select_pending = true
	_continue_pending = false
	Game.start_new_game()
	_select_pending = false
	sector = 0
	checkpoint.clear()
	_apply_to_player()


func _autosave() -> void:                  ## checkpoints and state changes: always written now
	if autosave_enabled:
		save_file()


## Frequent autosave sites (credits, rewards, drops) call this: with `save_gap_ms` > 0 (the live game) writes are coalesced to one per gap (one more is queued and flushed
## by _process, on state changes and on exit), and after failed writes the gap grows (storage is full: do not hammer it). Tests keep gap 0 = immediate.
func soft_save() -> void:
	if not autosave_enabled:
		return
	var gap := save_gap_ms * (1 + mini(_fail_streak, 8) * 2) if save_gap_ms > 0 else 0
	if gap <= 0 or Time.get_ticks_msec() - _last_save_ms >= gap:
		save_file()
		return
	_save_pending = true
	set_process(true)


func _process(_dt: float) -> void:
	if not _save_pending:
		set_process(false)
		return
	var gap := save_gap_ms * (1 + mini(_fail_streak, 8) * 2)
	if Time.get_ticks_msec() - _last_save_ms >= gap:
		save_file()


# --- chapters, checkpoint -------------------------------------------------------------------------------------------

## Chapter `index` (0-based) and everything before it are selectable from now on.
func unlock(index: int) -> void:
	if index + 1 > unlocked:
		unlocked = clampi(index + 1, 1, 99)
		changed.emit()


## How many chapters the chapter select offers: unlocked ones, at most the story's chapters.
func chapters_unlocked() -> int:
	return mini(unlocked, CampaignRunner.chapter_count())


## The chapter select is worth showing from the second unlocked chapter on.
func can_select_chapter() -> bool:
	return chapters_unlocked() >= 2


## Stores the scripted chapter's checkpoint (the runner calls it after every step) and autosaves when saving is on.
func set_checkpoint(cp: Dictionary) -> void:
	checkpoint = cp.duplicate()
	soft_save()


func clear_checkpoint() -> void:
	if checkpoint.is_empty():
		return
	checkpoint.clear()
	soft_save()


## Title / pause chapter select: starts unlocked chapter `index` from its first step, keeping credits, upgrades, weapons and reputation. Only on the title or pause screen. False otherwise.
func start_chapter(index: int) -> bool:
	FreeRoam.end()                                                  # w149-freedom: picking a chapter is picking the story
	if Game.state != &"menu" and Game.state != &"paused":
		return false
	if index < 0 or index >= chapters_unlocked():
		return false
	_select_pending = true
	_continue_pending = false
	Game.start_new_game()
	_select_pending = false
	sector = index
	checkpoint.clear()
	_begin_chapter_run(index, {}, true)
	soft_save()
	return true


## Shared by CONTINUE and the chapter select after the run has started: the story, the cores and the scripted steps go to chapter `chapter`.
func _begin_chapter_run(chapter: int, cp := {}, explicit := false) -> void:
	var m := Game.missions as Missions
	if is_instance_valid(Game.story) and Game.story.has_method(&"set_chapter"):
		# w137-missions #2: the sector now follows the story missions, so CONTINUE past chapter 0 must not play the retired campaign's banner and intro of that number
		var quiet := not W137M_QUIET_OFF and not W137M.old and not explicit and chapter > 0 and m != null and m.board_mode and m.board != null and m.board.story_acts
		if quiet:
			Game.story.call(&"set_chapter", chapter, true)
		else:
			Game.story.call(&"set_chapter", chapter)                # (a stand-in story of a test or tool takes one argument)
	if m != null:
		m.rounds = chapter
		if not m.board_mode:
			m.new_round(mini(Missions.CORE_MAX, 6 + chapter))          # the Mission Board has no core hunt (board_mode, the live game)
		if m.campaign != null and m.campaign.enabled and not FreeRoam.on:          # off under tools / tests / bots (Game.autostart); w149: and in FREE ROAM
			if m.board_mode and not explicit and (cp.is_empty() or (not W137M.old and m.board != null and m.board.story_acts)):
				if not W137M.old:
					checkpoint.clear()                                # w137-missions #1: the live game never resumes a scripted chapter on CONTINUE (story missions resume through StoryRunner.story_cp)
				pass                                                 # CONTINUE after board missions: free roam, the board offers the story chapter as its highlighted card
			elif cp.is_empty() or not m.campaign.resume(cp):
				m.campaign.start_chapter(chapter)
	_apply_to_player()


# --- save / load ----------------------------------------------------------------------------------------------------

func snapshot() -> Dictionary:
	return {
		"version": SAVE_VERSION, "credits": credits, "levels": levels.duplicate(), "reputation": reputation, "sector": sector,
		"weapons": WeaponDefs.unlocked.duplicate(), "weapon": WeaponDefs.last_used, "attachments": Attachments.to_save(), "bosses": bosses_cleared.duplicate(),
		"best": maxi(best, Game.score), "tutorial_done": tutorial_done, "cine_seen": cine_seen.duplicate(), "ammo_type": ammo_type, "contracts_done": contracts_done, "contracts_failed": contracts_failed,
		"unlocked": unlocked, "checkpoint": checkpoint.duplicate(), "weather": Weather.current, "hour": DayNight.hour_now(),
	}


## A saved value as an Array whatever it was (a damaged file may hold a string, a number or nothing).
static func _arr(v: Variant) -> Array:
	if v is Array or v is PackedStringArray or v is PackedInt32Array or v is PackedInt64Array:
		return Array(v)
	return []


## A saved value as a finite int, `d` when it is not a number.
static func _num(v: Variant, d := 0) -> int:
	if v is int:
		return v
	if v is float and is_finite(v):
		return int(v)
	return d


## Loads `p` into a ConfigFile; null for a missing, empty, truncated or foreign file (never raises).
static func _read(p: String) -> ConfigFile:
	var cf := ConfigFile.new()
	if cf.load(p) != OK:
		return null
	return cf


## True when `cf` carries a version this build can read (1..SAVE_VERSION).
static func version_ok(cf: ConfigFile) -> bool:
	if cf == null:
		return false
	var v := _num(cf.get_value("meta", "version", 0))
	return v >= MIN_VERSION and v <= SAVE_VERSION


## Brings an older save up to SAVE_VERSION in place (the keys later waves derived at load time are written explicitly) and returns the version it started at.
static func migrate_cf(cf: ConfigFile) -> int:
	var from := _num(cf.get_value("meta", "version", 0))
	if from < 2:
		if not cf.has_section_key("campaign", "unlocked"):
			cf.set_value("campaign", "unlocked", clampi(_num(cf.get_value("campaign", "sector", 0)) + 1, 1, 99))
		cf.set_value("meta", "migrated_from", from)
	cf.set_value("meta", "version", SAVE_VERSION)
	return from


## The main file when it is a readable save, else the backup, else null. Migrated in memory (the file is rewritten by the next save).
func _read_save() -> ConfigFile:
	for p: String in [path, path + ".bak"]:
		var cf := _read(p)
		if version_ok(cf):
			migrate_cf(cf)
			return cf
	return null


## Low-storage safety. `inject_full` (tests) makes that many `ConfigFile.save` calls fail like a full disk. A save that cannot be written first frees the backup (the one
## copy that is not the live file) and retries once; the backup is rotated through its own temp file, only when it is older than `bak_gap_s` (0 = every write), and a failed
## backup copy never fails the save and never leaves a partial file.
static var inject_full := 0


static func _cf_save(cf: ConfigFile, p: String) -> bool:
	if inject_full > 0:
		inject_full -= 1
		return false
	return cf.save(p) == OK


static func _rm(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Writes `cf` to `dst` through a temp file: the temp must read back as a save before it is swapped in, the previous good file becomes the .bak. A full disk or a
## failed write leaves the old file untouched.
static func write_atomic(cf: ConfigFile, dst: String, bak_gap_s := 0) -> bool:
	DirAccess.make_dir_recursive_absolute(dst.get_base_dir())      # first launch: the user dir may not exist yet
	var tmp := dst + ".tmp"
	var bak := dst + ".bak"
	var g_tmp := ProjectSettings.globalize_path(tmp)
	var g_dst := ProjectSettings.globalize_path(dst)
	var wrote_bak_room := false
	if not _cf_save(cf, tmp) or not version_ok(_read(tmp)):
		DirAccess.remove_absolute(g_tmp)
		# Probably no space left: the backup is the one file that can go (the live file is intact), then try once more without rotating it.
		if not (FileAccess.file_exists(dst) and version_ok(_read(dst))):
			return false
		_rm(bak)
		_rm(bak + ".tmp")
		wrote_bak_room = true
		if not _cf_save(cf, tmp) or not version_ok(_read(tmp)):
			DirAccess.remove_absolute(g_tmp)
			return false
	if not wrote_bak_room and FileAccess.file_exists(dst) and version_ok(_read(dst)) and _bak_due(bak, bak_gap_s):
		if DirAccess.copy_absolute(g_dst, g_dst + ".bak.tmp") == OK and version_ok(_read(bak + ".tmp")):
			DirAccess.rename_absolute(g_dst + ".bak.tmp", g_dst + ".bak")
		_rm(bak + ".tmp")                                               # a failed copy leaves nothing behind
	if DirAccess.rename_absolute(g_tmp, g_dst) != OK:
		var ok := cf.save(dst) == OK
		DirAccess.remove_absolute(g_tmp)
		return ok
	return true


static func _bak_due(bak: String, gap_s: int) -> bool:
	if gap_s <= 0 or not FileAccess.file_exists(bak):
		return true
	return Time.get_unix_time_from_system() - float(FileAccess.get_modified_time(bak)) >= float(gap_s)


## RESET PROGRESS (options, title only): a fresh campaign plus the flags a new campaign keeps (tutorial, best score, cinematics, unlocked chapters), the save, backup, map,
## interior and activity files are deleted. No cloud save exists, so this is final.
func reset_progress() -> void:
	new_campaign()
	tutorial_done = false
	best = 0
	unlocked = 1
	cine_seen.clear()
	ammo_type = 0
	_save_pending = false
	_fail_streak = 0
	DayNight.restore_hour(DayNight.START_HOUR)              # w137-world: a wiped save starts at the first evening again
	for f: String in [path, path + ".bak", path + ".tmp", path + ".bak.tmp", "user://map.cfg", "user://interiors.cfg", "user://activities.cfg"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	if not W137M.old or ProfileFiles.on:
		ProfileFiles.wipe_side()                                    # w137-missions #15 / stability: every other progress file of the profile and its memory too (outskirts, alien
		                                                            # sites + parts, snakes, street jobs, world finds)
	changed.emit()


## w137-missions #3: NEW GAME over a save keeps a copy of it as `<save>.old` before the fresh campaign overwrites it. True when a copy was made.
func backup_old() -> bool:
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".old")) == OK


## Separate confirm in the options: the DEMO slot (its own save, backups, map, interiors and activities files) is erased too. Only when no demo runs.
static func reset_demo_slot() -> void:
	if DemoMode.active:
		return
	var files: Array[String] = DemoMode.FILES.duplicate()
	if ProfileFiles.on:
		files.append_array(ProfileFiles.demo_files())      # w137-stability: the demo's own module files
	for f: String in files:
		for g: String in [f, f + ".bak", f + ".bak.tmp"]:
			if FileAccess.file_exists(g):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(g))


static func demo_slot_exists() -> bool:
	for f: String in DemoMode.FILES:
		if FileAccess.file_exists(f) or FileAccess.file_exists(f + ".bak"):
			return true
	return false


func save_file() -> bool:
	var cf := ConfigFile.new()
	var d := snapshot()
	cf.set_value("meta", "version", SAVE_VERSION)
	cf.set_value("wallet", "credits", d["credits"])
	cf.set_value("wallet", "reputation", d["reputation"])
	for id: StringName in Upgrades.IDS:
		cf.set_value("upgrades", String(id), level(id))
	cf.set_value("campaign", "sector", d["sector"])
	cf.set_value("campaign", "best", d["best"])
	cf.set_value("campaign", "contracts_done", d["contracts_done"])
	cf.set_value("campaign", "contracts_failed", d["contracts_failed"])
	cf.set_value("flags", "tutorial_done", d["tutorial_done"])
	var cs := PackedStringArray()
	for c: StringName in d["cine_seen"]:
		cs.append(String(c))
	cf.set_value("flags", "cine_seen", cs)
	cf.set_value("weapons", "ammo_type", int(d["ammo_type"]))
	cf.set_value("weather", "state", String(d["weather"]))
	if WorldW137.fix("hour"):
		cf.set_value("weather", "hour", float(d["hour"]))      # w137-world: the time of day is part of the save (every launch began at 21:00)
	var names := PackedStringArray()
	for id: StringName in WeaponDefs.unlocked:
		names.append(String(id))
	cf.set_value("weapons", "unlocked", names)
	cf.set_value("weapons", "current", String(WeaponDefs.last_used))
	var wb := WeaponBrowser.to_save()
	cf.set_value("weapons", "favourites", wb["favourites"])
	cf.set_value("weapons", "recent", wb["recent"])
	cf.set_value("weapons", "seen", wb["seen"])                              # the NEW filter of the Arsenal (wave 114)
	cf.set_value("weapons", "slots", wb["slots"])                             # the carried slots (36 since wave 128)
	var att := Attachments.to_save()
	cf.set_value("attachments", "owned", att["owned"])
	cf.set_value("attachments", "equipped", att["equipped"])
	var gd0 := Gear.to_save()
	for gk: String in gd0:
		cf.set_value("gear", gk, gd0[gk])
	var sk := SkillTree.to_save()
	for sk_k: String in sk:
		cf.set_value("skills", sk_k, sk[sk_k])
	var crd := Crafting.to_save()
	for crk: String in crd:
		cf.set_value("crafting", crk, crd[crk])
	var mrd := MissionRewards.to_save()
	for mrk: String in mrd:
		cf.set_value("rewards", mrk, mrd[mrk])
	cf.set_value("campaign", "bosses", PackedInt32Array(bosses_cleared))
	cf.set_value("campaign", "unlocked", unlocked)
	cf.set_value("collectibles", "got", collectibles.to_save())
	var hd := hero.to_save()
	for hk: String in hd:
		cf.set_value("hero", hk, hd[hk])
	var ad := achievements.to_save()
	cf.set_value("achievements", "done", ad["done"])
	cf.set_value("achievements", "cosmetics", ad["cosmetics"])
	for k: String in ad["stats"]:
		cf.set_value("ach_stats", k, ad["stats"][k])
	if garage.has_car():
		var gd := garage.to_save()
		cf.set_value("garage", "kind", gd["kind"])
		cf.set_value("garage", "paint", gd["paint"])
		for st in Garage.STATS:
			cf.set_value("garage", "lv_%s" % st, garage.level(st))
	for sid: StringName in side_done:
		cf.set_value("side", "done_%s" % sid, int(side_done[sid]))
		if side_best.has(sid):
			cf.set_value("side", "best_%s" % sid, float(side_best[sid]))
	if companion_met:
		cf.set_value("companion", "met", 1)
	for fid: StringName in Factions.IDS:
		if float(faction_rep.get(fid, 0.0)) != 0.0:
			cf.set_value("faction", "rep_%s" % fid, float(faction_rep[fid]))
	for shid: StringName in safehouses_owned:
		cf.set_value("safehouse", "own_%s" % shid, 1)
		for up: StringName in SafehouseData.UPS:
			var slv := int(safehouse_lv.get("%s:%s" % [shid, up], 0))
			if slv > 0:
				cf.set_value("safehouse", "lv_%s_%s" % [shid, up], mini(slv, SafehouseData.MAX_LEVEL))
	if safehouse_save != &"":
		cf.set_value("safehouse", "save_at", String(safehouse_save))
	for hid: StringName in heist_done:
		cf.set_value("heist", "done_%s" % hid, int(heist_done[hid]))
	for sid: String in story_done:
		cf.set_value("story", "done_%s" % sid, int(story_done[sid]))
	if not story_cp.is_empty():
		cf.set_value("story", "cp_id", str(story_cp.get("id", "")))
		cf.set_value("story", "cp_step", int(story_cp.get("step", 0)))
	if not story_seen.is_empty():
		var sn := PackedStringArray()
		for sv: StringName in story_seen:
			sn.append(String(sv))
		cf.set_value("story", "seen", sn)
	for adf: StringName in ArenaScripts.DIFFS:
		if arena.has("rush_%s" % adf):
			cf.set_value("arena", "rush_%s" % adf, PackedFloat32Array(arena["rush_%s" % adf]))
		if int(arena.get("clear_%s" % adf, 0)) > 0:
			cf.set_value("arena", "clear_%s" % adf, int(arena["clear_%s" % adf]))
	for ak: String in ["wave_best", "score_best", "runs"]:
		if int(arena.get(ak, 0)) > 0:
			cf.set_value("arena", ak, int(arena[ak]))
	if not checkpoint.is_empty():
		cf.set_value("checkpoint", "chapter", int(checkpoint.get("chapter", 0)))
		cf.set_value("checkpoint", "step", int(checkpoint.get("step", 0)))
		cf.set_value("checkpoint", "pos", checkpoint.get("pos", Vector3.ZERO))
		cf.set_value("checkpoint", "tp", bool(checkpoint.get("tp", false)))
		if checkpoint.get("goal", null) is Vector3:
			cf.set_value("checkpoint", "goal", checkpoint["goal"])
		if bool(checkpoint.get("custom", false)):
			cf.set_value("checkpoint", "custom", true)                # w137-missions #1: a board / story / heist run's checkpoint (CONTINUE drops it)
	if roam_pos != Vector3.ZERO:
		cf.set_value("roam", "pos", roam_pos)
	cf.set_value("meta", "started", started)
	last_save_ok = write_atomic(cf, path, bak_gap_s)
	_save_pending = false
	_last_save_ms = Time.get_ticks_msec()
	if last_save_ok:
		_fail_streak = 0
		saved.emit()
	else:
		_fail_streak += 1
		if _fail_streak == 1 or _fail_streak % 10 == 0:         # one toast per streak, not one per pickup
			save_failed.emit()
	return last_save_ok


## True when `path` holds a usable save of this version with progress worth continuing (a sector past 0, credits, upgrades or reputation).
func has_save() -> bool:
	var cf := _read_save()
	if cf == null:
		return false
	if _num(cf.get_value("campaign", "sector", 0)) > 0 or _num(cf.get_value("wallet", "credits", 0)) > 0 or _num(cf.get_value("wallet", "reputation", 0)) != 0:
		return true
	if _num(cf.get_value("checkpoint", "step", 0)) > 0:
		return true
	if cf.get_value("meta", "started", false) == true or cf.has_section_key("roam", "pos"):
		return true                                              # w137: an early quit (played, paused, left) is a run to continue; the title showed PLAY and a tap started over
	for id: StringName in Upgrades.IDS:
		if _num(cf.get_value("upgrades", String(id), 0)) > 0:
			return true
	return _arr(cf.get_value("weapons", "unlocked", PackedStringArray(["carbine"]))).size() > 1


## Loads the file into this node (and the static Upgrades state). Returns false (and changes nothing) for a missing, foreign or damaged file.
func load_file() -> bool:
	var cf := _read_save()
	if cf == null:
		return false
	credits = maxi(0, _num(cf.get_value("wallet", "credits", 0)))
	reputation = clampi(_num(cf.get_value("wallet", "reputation", 0)), REP_MIN, REP_MAX)
	var lv := {}
	for id: StringName in Upgrades.IDS:
		lv[id] = _num(cf.get_value("upgrades", String(id), 0))
	levels = Upgrades.set_levels(lv)
	sector = clampi(_num(cf.get_value("campaign", "sector", 0)), 0, 99)
	best = maxi(0, _num(cf.get_value("campaign", "best", 0)))
	contracts_done = maxi(0, _num(cf.get_value("campaign", "contracts_done", 0)))
	contracts_failed = maxi(0, _num(cf.get_value("campaign", "contracts_failed", 0)))
	tutorial_done = bool(cf.get_value("flags", "tutorial_done", false))
	cine_seen.clear()
	for c in _arr(cf.get_value("flags", "cine_seen", PackedStringArray())):
		cine_seen.append(StringName(str(c)))
	ammo_type = clampi(_num(cf.get_value("weapons", "ammo_type", 0)), 0, WeaponDefs.AMMO_TYPES.size() - 1)
	WeaponDefs.set_unlocked(_arr(cf.get_value("weapons", "unlocked", PackedStringArray(["carbine"]))))
	var cur := StringName(str(cf.get_value("weapons", "current", "carbine")))
	WeaponDefs.last_used = cur if WeaponDefs.is_unlocked(cur) else &"carbine"
	var wb_d := {"favourites": _arr(cf.get_value("weapons", "favourites", PackedStringArray())), "recent": _arr(cf.get_value("weapons", "recent", PackedStringArray()))}
	if cf.has_section_key("weapons", "seen"):
		wb_d["seen"] = _arr(cf.get_value("weapons", "seen", PackedStringArray()))
	if cf.has_section_key("weapons", "slots"):
		wb_d["slots"] = _arr(cf.get_value("weapons", "slots", PackedStringArray()))
	WeaponBrowser.from_save(wb_d)
	Attachments.from_save({"owned": _arr(cf.get_value("attachments", "owned", PackedStringArray())), "equipped": cf.get_value("attachments", "equipped", {}) if cf.get_value("attachments", "equipped", {}) is Dictionary else {}})
	var gear_d := {}
	if cf.has_section("gear"):
		for gk in cf.get_section_keys("gear"):
			gear_d[gk] = cf.get_value("gear", gk)
	Gear.from_save(gear_d)                                  # older saves have no [gear] section: defaults
	var skill_d := {}
	if cf.has_section("skills"):
		for sk_k in cf.get_section_keys("skills"):
			skill_d[sk_k] = cf.get_value("skills", sk_k)
	SkillTree.from_save(skill_d)                            # older saves have no [skills] section: level 1, no ranks
	var craft_d := {}
	if cf.has_section("crafting"):
		for crk in cf.get_section_keys("crafting"):
			craft_d[crk] = cf.get_value("crafting", crk)
	Crafting.from_save(craft_d)                             # older saves have no [crafting] section: the starter blueprints, no parts
	var rew_d := {}
	if cf.has_section("rewards"):
		for rwk in cf.get_section_keys("rewards"):
			rew_d[rwk] = cf.get_value("rewards", rwk)
	MissionRewards.from_save(rew_d)                         # older saves have no [rewards] section: no missions done yet
	bosses_cleared.clear()
	for b: Variant in _arr(cf.get_value("campaign", "bosses", PackedInt32Array())):
		if b is int and int(b) >= 0 and int(b) < 99 and not bosses_cleared.has(int(b)):
			bosses_cleared.append(int(b))
	unlocked = clampi(maxi(_num(cf.get_value("campaign", "unlocked", 1)), sector + 1), 1, 99)     # a save from before the chapter select has no key: every chapter up to the saved sector
	checkpoint = _load_checkpoint(cf)
	var rp: Variant = cf.get_value("roam", "pos", Vector2.ZERO)            # w131-casual: the optional [roam] section (older saves have none)
	roam_pos = rp if rp is Vector3 and (rp as Vector3).is_finite() else Vector3.ZERO
	started = cf.get_value("meta", "started", false) == true
	collectibles.from_save(cf.get_value("collectibles", "got", PackedInt32Array()))
	var ast := {}
	if cf.has_section("ach_stats"):
		for k in cf.get_section_keys("ach_stats"):
			ast[k] = cf.get_value("ach_stats", k, 0)
	achievements.from_save({"done": _arr(cf.get_value("achievements", "done", PackedStringArray())), "cosmetics": _arr(cf.get_value("achievements", "cosmetics", PackedStringArray())), "stats": ast})
	var hd := {}
	if cf.has_section("hero"):
		for hk in cf.get_section_keys("hero"):
			hd[hk] = cf.get_value("hero", hk)
	hero.from_save(hd, achievements.cosmetics)
	var gd := {"kind": str(cf.get_value("garage", "kind", "")), "paint": cf.get_value("garage", "paint", Garage.DEFAULT_PAINT), "levels": {}}
	for st in Garage.STATS:
		gd["levels"][String(st)] = cf.get_value("garage", "lv_%s" % st, 0)
	garage.from_save(gd)
	side_done.clear()
	side_best.clear()
	for sid: StringName in SideMissions.ORDER:
		var n: Variant = cf.get_value("side", "done_%s" % sid, 0)
		if n is int and int(n) > 0:
			side_done[sid] = mini(int(n), 9999)
			var b: Variant = cf.get_value("side", "best_%s" % sid, 0.0)
			if (b is float or b is int) and float(b) > 0.0 and is_finite(float(b)):
				side_best[sid] = float(b)
	companion_met = int(_num(cf.get_value("companion", "met", 0))) == 1
	faction_rep.clear()
	for fid: StringName in Factions.IDS:
		var raw: Variant = cf.get_value("faction", "rep_%s" % fid, 0.0)
		if (raw is float or raw is int) and is_finite(float(raw)) and float(raw) != 0.0:
			faction_rep[fid] = clampf(float(raw), Factions.REP_MIN, Factions.REP_MAX)
	safehouses_owned.clear()
	safehouse_lv.clear()
	for shid: StringName in SafehouseData.IDS:
		if int(_num(cf.get_value("safehouse", "own_%s" % shid, 0))) == 1:
			safehouses_owned.append(shid)
			for up: StringName in SafehouseData.UPS:
				var shl := clampi(int(_num(cf.get_value("safehouse", "lv_%s_%s" % [shid, up], 0))), 0, SafehouseData.MAX_LEVEL)
				if shl > 0:
					safehouse_lv["%s:%s" % [shid, up]] = shl
	var sat := StringName(str(cf.get_value("safehouse", "save_at", "")))
	safehouse_save = sat if safehouses_owned.has(sat) else &""
	story_done.clear()
	story_cp.clear()
	story_seen.clear()
	for sm: Dictionary in StoryActs.MISSIONS:
		var sdn: Variant = cf.get_value("story", "done_%s" % str(sm["id"]), 0)
		if sdn is int and int(sdn) > 0:
			story_done[str(sm["id"])] = mini(int(sdn), 9999)
	var cpid := str(cf.get_value("story", "cp_id", ""))
	if cpid != "" and StoryActs.index_of(cpid) >= 0 and int(story_done.get(cpid, 0)) <= 0:
		story_cp = {"id": cpid, "step": clampi(_num(cf.get_value("story", "cp_step", 0)), 0, 9)}
	for sv2 in _arr(cf.get_value("story", "seen", PackedStringArray())):
		if str(sv2).length() < 40 and not story_seen.has(StringName(str(sv2))):
			story_seen.append(StringName(str(sv2)))
	heist_done.clear()
	for hid: StringName in HeistScripts.IDS:
		var hn: Variant = cf.get_value("heist", "done_%s" % hid, 0)
		if hn is int and int(hn) > 0:
			heist_done[hid] = mini(int(hn), 9999)
	arena.clear()
	for ad: StringName in ArenaScripts.DIFFS:
		var rt: Variant = cf.get_value("arena", "rush_%s" % ad, PackedFloat32Array())
		if rt is PackedFloat32Array and not (rt as PackedFloat32Array).is_empty():
			arena["rush_%s" % ad] = ArenaScripts.insert_time(Array(rt as PackedFloat32Array), 1.0e9).filter(func(v: float) -> bool: return v < 1.0e9)
		var cn: Variant = cf.get_value("arena", "clear_%s" % ad, 0)
		if cn is int and int(cn) > 0:
			arena["clear_%s" % ad] = mini(int(cn), 9999)
	for ak: String in ["wave_best", "score_best", "runs"]:
		var av: Variant = cf.get_value("arena", ak, 0)
		if av is int and int(av) > 0:
			arena[ak] = mini(int(av), 99999999)
	var hv: Variant = cf.get_value("weather", "hour", -1.0)
	if WorldW137.fix("hour") and (hv is float or hv is int) and is_finite(float(hv)) and float(hv) >= 0.0 and float(hv) <= 24.0:
		DayNight.restore_hour(float(hv))
	var ws := StringName(str(cf.get_value("weather", "state", "rain")))
	if Weather.PRESETS.has(ws):
		var wn: Weather = Game.atmosphere.get(&"weather") if is_instance_valid(Game.atmosphere) else null
		if wn:
			wn.set_state(ws, true)
		else:
			Weather.pending = ws
	changed.emit()
	var pl := Game.player
	if is_instance_valid(pl) and pl.get(&"weapon") is PlayerWeapon:
		var w := pl.get(&"weapon") as PlayerWeapon
		w.switch_to(WeaponDefs.last_used, true)
	return true


## The [checkpoint] section as a dictionary, {} when absent or damaged (wrong types or negative numbers).
static func _load_checkpoint(cf: ConfigFile) -> Dictionary:
	if not cf.has_section("checkpoint"):
		return {}
	var ch: Variant = cf.get_value("checkpoint", "chapter", -1)
	var st: Variant = cf.get_value("checkpoint", "step", -1)
	var at: Variant = cf.get_value("checkpoint", "pos", Vector2.ZERO)        # (a Vector2 default is no valid position: a missing key damages the section)
	if not (ch is int) or not (st is int) or int(ch) < 0 or int(st) < 0 or not (at is Vector3) or not (at as Vector3).is_finite():
		return {}
	var cp := {"chapter": int(ch), "step": int(st), "pos": at, "tp": bool(cf.get_value("checkpoint", "tp", false))}
	var g: Variant = cf.get_value("checkpoint", "goal", Vector2.ZERO)
	if g is Vector3 and (g as Vector3).is_finite():
		cp["goal"] = g
	if bool(cf.get_value("checkpoint", "custom", false)):
		cp["custom"] = true
	return cp


## The saved ammo type index (PlayerWeapon.ammo_type reads it on spawn and writes it back through set_ammo_type).
var ammo_type := 0


func set_ammo_type(i: int) -> void:
	i = clampi(i, 0, WeaponDefs.AMMO_TYPES.size() - 1)
	if i != ammo_type:
		ammo_type = i
		_autosave()


## True once for each one-time cinematic id (and records it); false when it was already shown.
## THE LONG TOMORROW (scripts/story/story_runner.gd): a story mission is finished (its saved step is dropped), a cutscene was seen, the running mission reached `step`.
func story_finish(id: String) -> void:
	story_done[id] = mini(int(story_done.get(id, 0)) + 1, 9999)
	if str(story_cp.get("id", "")) == id:
		story_cp = {}
	if not W137M.old:
		advance_story_act()
	_autosave()


## w137-missions #2: the progression index of THE LONG TOMORROW, one step for every two story missions finished (0..6): it is the sector the heists, side jobs, stealth jobs,
## safehouses, the mission bonus and the chapter select read (they were keyed to the old campaign's chapters, which the live game never finishes).
func story_act() -> int:
	return clampi(StoryActs.done_count(story_done) / 2, 0, STORY_ACT_MAX)


## Pushes story_act() into the sector, the unlocked chapters and the story's chapter (never backwards). Called when a story mission is finished.
func advance_story_act() -> void:
	var act := story_act()
	if act > sector:
		sector = act
	unlock(sector)
	if is_instance_valid(Game.story) and Game.story.get("chapter") != null and int(Game.story.get("chapter")) < act:
		Game.story.set("chapter", act)                              # quietly: no chapter banner or intro of the old campaign
	changed.emit()


func story_mark_seen(key: StringName) -> bool:
	if story_seen.has(key):
		return false
	story_seen.append(key)
	return true


func story_checkpoint(id: String, step: int) -> void:
	story_cp = {"id": id, "step": maxi(step, 0)}
	_autosave()


func story_clear_checkpoint() -> void:
	if not story_cp.is_empty():
		story_cp = {}
		_autosave()


func mark_cine(id: StringName) -> bool:
	if cine_seen.has(id):
		return false
	cine_seen.append(id)
	_autosave()
	return true


func mark_tutorial_done() -> void:
	if not tutorial_done:
		tutorial_done = true
		_autosave()


## CONTINUE on the title screen: starts a run at the saved sector with the saved credits, upgrades and reputation. Returns false without a save.
func continue_game() -> bool:
	if Game.state != &"menu":
		return false
	if not load_file() and autosave_enabled:
		return false
	_continue_pending = true
	var cp := checkpoint.duplicate()
	Game.start_new_game()
	_continue_pending = false
	if not W137M.old:
		sector = maxi(sector, story_act())                               # w137-missions #2: a save from before the fix gets the progression its finished story missions earned
		unlock(sector)
		if bool(cp.get("custom", false)):
			cp = {}                                                      # w137-missions #1: a board / story / heist run's checkpoint: its chapter is gone after a restart
	var chapter := sector
	checkpoint = cp if int(cp.get("chapter", -1)) == chapter else {}          # a checkpoint of another chapter is stale (the chapter select replayed one)
	_begin_chapter_run(chapter, checkpoint)
	CasualW131.place_after_continue(self)                              # w131-casual: back where the game was left
	return true
