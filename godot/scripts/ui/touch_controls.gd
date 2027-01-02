class_name TouchControls
extends CanvasLayer
## On-screen controls for phones (shown on touchscreens, or with --touch): a floating move stick (full push = sprint), a look drag (also from the FIRE
## finger), buttons FIRE / AIM / JUMP / RELOAD, the quantum powers BLINK / LINK / SUPER and USE (each only when its module exists), a pause button and a
## perf readout (FPS, draws, tris, texture memory; tap it to cycle the graphics tier). It only presses the input actions the keyboard drives and calls
## CameraRig.add_look, so the Player needs no changes. The HUD (scripts/ui/hud.gd) owns everything else on screen and instances this node as a child.

signal pause_requested
signal wheel_requested              ## kept for the controller path (Hud.open_wheel); the touch WEAPON button opens its own radial wheel

const LOOK_SENS := 0.003            ## radians per canvas pixel of finger travel
const STICK_RADIUS := 100.0         ## canvas px at the 720 px base height
const STICK_DEAD := 0.12
const SPRINT_AT := 0.94             ## pushing the stick this far means sprint
const BASE_H := 720.0
const USE_REACH := 4.2              ## metres: a vehicle this close enables USE
## WAVE 118 (owner: "all controls come as options on screen like gta. It should not be cluttered but like 5 circle for driving etc."): ONE SMALL SET OF ROUND BUTTONS PER MODE.
## Every action of the mode the hero is in is a round button on screen; each mode shows only its own set. The slots (canvas px at the base height, from the bottom-right corner):
##   MAIN (150,165) the big one   UPPER (150,355)   LOW (340,110)   MID (305,270)   FAR (500,105)   OUT (465,250)   DOOR (150,500)
##   on foot      FIRE   ZIP      JUMP    SWING    -       BLAST  ENTER / USE (only with something in reach)    edge chips: CROUCH RELOAD ABILITY / FLY    top: PAUSE MORE WEAPON
##                (w140-controls: BLAST has the OUT slot to itself and ENTER the DOOR slot; until wave 139 they shared the DOOR slot and it swapped under the thumb)
##                (wave 119, owner "like 5 circle": exactly 5 round action buttons; AIM on the street = auto-aim (AimAssist while FIRE is held), the task's fallback; RELOAD a chip, the magazine also reloads by itself)
##                one SNAKE button for swing + zip + fly was tried on paper and dropped: the hold IS the rope (a held swing chains), so a hold cannot also be FLY, and tap-zip next to
##                tap-swing near an anchor is the wave 117 bug (SWING on the street zipped); SWING and ZIP stay two buttons, FLY = the chip or a held SWING with nothing to bite
##   snake flight FIRE   AIM      UP      BOOST    DOWN    -      LAND
##   car / boat   GAS    FIRE*    BRAKE   HANDBRAKE -      -      EXIT                          left row: HORN VIEW                  (* an armed car only)
##   tank         FIRE   2nd gun  BRAKE   -        -       -      EXIT                          left row: VIEW SHELL
##   heli / plane FIRE   ARM*     UP      FLARE**  DOWN    -      EXIT                          top chips: ARMS (next arm) VIEW       (w126-air: * ROCKET / MISSILE / BOMB / DROP with its count, ** when it carries flares)
##   indoors      FIRE   AIM      JUMP    USE      -       -      LEAVE
## The DOOR slot is the way out of the mode in every mode (ENTER / EXIT / LAND / LEAVE). The stick (left thumb) walks, steers and flies; a drag on the open screen looks around
## and turns a turret. MORE (top) holds only the rare extras (ALT, MELEE, THROW, GADGET, CALL CAR, RADIO, GARAGE, ally orders): nothing a mode needs is behind it.
## Fields: action, dx / dy (centre from the bottom-right corner; "side": &"left" = dx from the LEFT edge; "top": true = dy from the TOP edge), r, label, need.
const R_MAIN := 52.0                ## the least radius of a main action: 56 px across on an 844x390 phone
const R_SMALL := 41.0               ## the least radius of a secondary button: 44 px across
const PAUSE_R := 41.0
const BUTTONS := [
	{"action": &"fire", "dx": 150.0, "dy": 165.0, "r": 86.0, "fs": 32, "label": "FIRE", "need": &"fire"},
	{"action": &"fire", "dx": 150.0, "dy": 355.0, "r": 56.0, "fs": 26, "label": "FIRE", "need": &"car_fire"},       # an armed car: the big slot is the GAS pedal
	{"action": &"move_forward", "dx": 150.0, "dy": 165.0, "r": 86.0, "fs": 32, "label": "GAS", "need": &"pedals"},
	{"action": &"move_back", "dx": 340.0, "dy": 110.0, "r": 62.0, "fs": 24, "label": "BRAKE", "need": &"pedals"},      # brakes, then reverses
	{"action": &"aim", "dx": 150.0, "dy": 355.0, "r": 56.0, "label": "AIM", "need": &"aim_btn"},       # snake flight and indoors; on the street AIM is auto-aim (AimAssist while FIRE is held, wave 119: no AIM button there)
	{"action": &"aim", "dx": 150.0, "dy": 355.0, "r": 56.0, "fs": 22, "label": "ROCKET", "need": &"arms2"},       # a gunship, a jet, a tank: rockets / missiles / the second gun (VehicleWeapons.tick_alt)
	{"action": &"jump", "dx": 340.0, "dy": 110.0, "r": 62.0, "label": "JUMP", "need": &"jump"},
	{"action": &"jump", "dx": 305.0, "dy": 270.0, "r": 56.0, "fs": 20, "label": "HAND BRAKE", "need": &"handbrake"},
	{"action": &"snake", "dx": 305.0, "dy": 270.0, "r": 56.0, "fs": 26, "label": "SWING", "need": &"snake"},       # QUANTUM SNAKE (scripts/quantum/snake_traversal.gd): SWING on the street and in the air, CLIMB at a wall, LET GO on a rope, BOOST in flight
	{"action": &"snake_zip", "dx": 150.0, "dy": 355.0, "r": 52.0, "fs": 26, "label": "ZIP", "need": &"zip"},       # wave 119: the UPPER slot (AIM is a chip on the street)       # the snake zip line to what the crosshair is on: its own button (wave 117: SNAKE on the street zipped instead of swinging)
	{"action": &"fly", "dx": 62.0, "dy": 452.0, "r": 42.0, "fs": 18, "label": "FLY", "need": &"fly", "side": &"left", "chip": true},       # take off, from the ground too (wave 119: an edge chip; a held SWING with nothing to bite flies too)
	{"action": &"fly", "dx": 150.0, "dy": 500.0, "r": 52.0, "fs": 24, "label": "LAND", "need": &"land"},              # in snake flight: the way out sits in the DOOR slot
	{"action": &"crouch", "dx": 500.0, "dy": 105.0, "r": 52.0, "fs": 24, "label": "DOWN", "need": &"down"},       # snake flight, helicopter, plane: descend (the LOW slot reads UP)
	{"action": &"interact", "dx": 150.0, "dy": 500.0, "r": 52.0, "fs": 24, "label": "USE", "need": &"vehicle"},     # the DOOR slot: ENTER beside a vehicle, EXIT in one
	{"action": &"snake_blast", "dx": 465.0, "dy": 250.0, "r": 52.0, "fs": 22, "label": "BLAST", "need": &"blast"},     # SNAKE BLAST (w119-blasts reads the action). w140-controls: the OUT slot, its own place, always there on the street (it shared the DOOR slot with ENTER and a thumb meant for BLAST got a car); a swipe down has 130 px of glass under it on a phone
	{"action": &"leave_building", "dx": 150.0, "dy": 500.0, "r": 52.0, "fs": 22, "label": "LEAVE", "need": &"interior"},       # inside a building: out from anywhere (a job in progress asks to tap twice)
	{"action": &"interact", "dx": 305.0, "dy": 270.0, "r": 56.0, "fs": 24, "label": "USE", "need": &"use_in"},      # inside a building: TALK, CRACK, FREE ... at the spot that offers it
	{"action": &"swap", "dx": 268.0, "dy": 118.0, "r": 50.0, "fs": 22, "label": "WEAPON", "need": &"weapon", "top": true},
	{"action": &"more", "dx": 154.0, "dy": 118.0, "r": 41.0, "fs": 20, "label": "MORE", "need": &"more_btn", "fn": &"more", "top": true},
	{"action": &"crouch", "dx": 62.0, "dy": 352.0, "r": 42.0, "fs": 18, "label": "CROUCH", "need": &"foot_ground", "side": &"left", "chip": true},
	{"action": &"ability", "dx": 278.0, "dy": 352.0, "r": 42.0, "fs": 18, "label": "ABILITY", "need": &"quantum", "fn": &"wheel_ability", "side": &"left", "chip": true},
	{"action": &"reload", "dx": 172.0, "dy": 352.0, "r": 42.0, "fs": 18, "label": "RELOAD", "need": &"reload_chip", "side": &"left", "chip": true},       # wave 119: an edge chip (the magazine also reloads by itself when empty); w137-combat: in snake flight too
	{"action": &"aim", "dx": 172.0, "dy": 452.0, "r": 42.0, "fs": 18, "label": "AIM", "need": &"foot_aim", "side": &"left", "chip": true},       # wave 137: AIM on the street, a chip for the LEFT thumb: a tap latches it (the scope stays up while the right thumb looks and fires), a second tap or a hold-and-release lets go; w137-combat: it is the street SCOPE of a scoped weapon
	{"action": &"blink", "dx": 278.0, "dy": 452.0, "r": 42.0, "fs": 16, "label": "TELEPORT", "need": &"teleport", "ability": 0, "side": &"left", "chip": true},       # wave 137: QUANTUM TELEPORT, the title mechanic, one touch: hold = aim (drag the same finger to look), release = go; a tap throws / uses the beacon
	{"action": &"horn", "dx": 62.0, "dy": 352.0, "r": 42.0, "fs": 20, "label": "HORN", "need": &"horn", "fn": &"horn", "side": &"left"},
	{"action": &"veh_view", "dx": 168.0, "dy": 352.0, "r": 42.0, "fs": 20, "label": "VIEW", "need": &"view_ground", "side": &"left"},     # driving camera: chase / far / hood
	{"action": &"veh_view", "dx": 382.0, "dy": 118.0, "r": 42.0, "fs": 18, "label": "VIEW", "need": &"view_air", "top": true, "chip": true},       # an aircraft: the flight instruments stand where the left row is; w126-air: a top chip beside ARMS (the MID slot is FLARE: the owner's circle count holds)
	{"action": &"ammo_type", "dx": 278.0, "dy": 352.0, "r": 42.0, "fs": 20, "label": "SHELL", "need": &"shell", "side": &"left"},     # a shell gun (tank, artillery): the next shell type
	{"action": &"altfire", "dx": 476.0, "dy": 222.0, "r": 41.0, "fs": 22, "label": "ALT", "need": &"more", "top": true},
	{"action": &"melee", "dx": 268.0, "dy": 222.0, "r": 46.0, "fs": 22, "label": "MELEE", "need": &"more", "top": true},
	{"action": &"throw_item", "dx": 372.0, "dy": 222.0, "r": 44.0, "fs": 20, "label": "THROW", "need": &"more", "top": true},
	{"action": &"gadget", "dx": 580.0, "dy": 250.0, "r": 44.0, "fs": 20, "label": "GADGET", "need": &"more_gadget", "top": true},
	{"action": &"ammo_type", "dx": 372.0, "dy": 322.0, "r": 44.0, "fs": 22, "label": "AMMO", "need": &"more_ammo", "top": true},          # the next ammo type of the weapon (incendiary, shock, piercing ...): only for a weapon that carries more than one
	{"action": &"garage_call", "dx": 268.0, "dy": 322.0, "r": 46.0, "fs": 20, "label": "CALL", "need": &"more_garage", "fn": &"summon", "top": true},
	{"action": &"charge_place", "dx": 476.0, "dy": 322.0, "r": 44.0, "fs": 22, "label": "C4", "need": &"more_c4", "top": true},
	{"action": &"ultimate", "dx": 588.0, "dy": 150.0, "r": 46.0, "fs": 20, "label": "ULT", "need": &"more_ult", "top": true},       # the hero's blast ultimate (BlastOps._poll_input): only once one is unlocked (skill level 5, or hero mode)
	{"action": &"detonate", "dx": 612.0, "dy": 110.0, "r": 50.0, "fs": 20, "label": "DETONATE", "need": &"detonate"},
	{"action": &"companion_hold", "dx": 380.0, "dy": 118.0, "r": 46.0, "fs": 22, "label": "HOLD", "need": &"more_companion", "fn": &"ally_hold", "top": true},
	{"action": &"companion_attack", "dx": 484.0, "dy": 118.0, "r": 46.0, "fs": 20, "label": "ATTACK", "need": &"more_companion", "fn": &"ally_attack", "top": true},
	{"action": &"grab", "dx": 620.0, "dy": 225.0, "r": 50.0, "fs": 22, "label": "GRAB", "need": &"grab"},
	{"action": &"takedown", "dx": 620.0, "dy": 345.0, "r": 50.0, "fs": 20, "label": "TAKEDOWN", "need": &"takedown"},
	{"action": &"garage_open", "dx": 372.0, "dy": 222.0, "r": 46.0, "fs": 22, "label": "GARAGE", "need": &"garage_open", "fn": &"garage", "top": true},      # driving: only while MORE is open
	{"action": &"skip_piece", "dx": 290.0, "dy": 78.0, "r": 46.0, "fs": 16, "label": "SKIP SET PIECE", "need": &"skip_piece", "fn": &"skip", "top": true, "side": &"left"},
	{"action": &"radio_next", "dx": 268.0, "dy": 222.0, "r": 46.0, "fs": 22, "label": "RADIO", "need": &"radio", "call": true, "top": true},
	{"action": &"look_back", "dx": 476.0, "dy": 222.0, "r": 46.0, "fs": 22, "label": "BACK", "need": &"drive_more", "top": true},       # held: look behind the car (MORE while driving)
	{"action": &"flare", "dx": 305.0, "dy": 270.0, "r": 48.0, "fs": 22, "label": "FLARE", "need": &"flare"},       # w126-air: the MID slot in the air: a burst of flares fools the missiles homing on the aircraft (AirArms)
	{"action": &"ammo_type", "dx": 268.0, "dy": 118.0, "r": 44.0, "fs": 18, "label": "ARMS", "need": &"arms_cycle", "top": true, "chip": true},       # w126-air: where WEAPON sits on foot: the next arm of the aircraft (ROCKET -> MISSILE -> BOMB ...)
	{"action": &"arms_next", "dx": 268.0, "dy": 118.0, "r": 44.0, "fs": 18, "label": "ARMS", "need": &"tank_arms", "top": true, "chip": true},       # w127-arms: the next arm of a military vehicle (COAX -> ROOF MG -> ATGM ...)
	{"action": &"flare", "dx": 305.0, "dy": 270.0, "r": 48.0, "fs": 22, "label": "SMOKE", "need": &"smoke"},       # w127-arms: the MID slot in a tank: the smoke launchers (TankArms)
	{"action": &"pulse", "dx": 240.0, "dy": 52.0, "r": 44.0, "fs": 20, "label": "PULSE", "need": &"pulse"},       # w148-play: the second weapon verb (scripts/combat/pulse.gd), WARP in the air: one slot in every mode, beside the big one
	{"action": &"jump", "dx": 340.0, "dy": 110.0, "r": 62.0, "label": "JUMP", "need": &"jump_v"},       # w150: the LOW slot of a tank (BRAKE) and an aircraft (UP): a row of its own, JUMP on foot has another place in the SIMPLE layout
	{"action": &"crouch", "dx": 500.0, "dy": 105.0, "r": 52.0, "fs": 24, "label": "DOWN", "need": &"down_fly"},       # w150: DOWN of the snake flight (an aircraft keeps its own)
	{"action": &"teleport_now", "dx": 352.0, "dy": 124.0, "r": 74.0, "fs": 26, "label": "TELEPORT", "need": &"tp"},       # w150: the large TELEPORT under the right thumb: tap = there at once, hold = aim further (QuickBlink)
	{"action": &"slam_now", "dx": 302.0, "dy": 446.0, "r": 52.0, "fs": 24, "label": "SLAM", "need": &"slam"},       # w150: in the air, from any move
	{"action": &"sprint", "dx": 500.0, "dy": 105.0, "r": 52.0, "fs": 22, "label": "NITRO", "need": &"nitro"},       # w137 #3: the FAR slot of a car / boat / bike: the nitro (the ring is the tank); a full push of the stick no longer fires it
]
## WAVE 150, the SIMPLE layout (the default; OPTIONS > CONTROLS > BUTTON LAYOUT > BUTTONS: ALL brings the wave 149 set back whole). At rest on foot: FIRE, TELEPORT, JUMP, SWING, POWERS,
## WEAPON, MORE (and the small CROUCH chip). The rest comes when it can be used: SLAM and FLY in the air, ZIP with a ledge under the crosshair, BLAST in a fight, RELOAD with a magazine that is
## not full, ENTER, GRAB, AIM as before. Every other power and every snake type is in the POWERS wheel (scripts/ui/power_wheel.gd).
##   MAIN (150,165) FIRE   LOW (352,124) TELEPORT   UPPER (150,352) JUMP   MID (322,288) SWING   OUT (506,256) POWERS   FAR (520,105) FLY / DOWN   (302,446) SLAM or ZIP   (470,408) BLAST   DOOR as before
## need -> what differs from the row of the table above. W150H_OLD=1: the wave 149 layout for everybody (fail-first runs).
const SIMPLE_AT := {
	&"jump": {"dx": 150.0, "dy": 352.0, "r": 58.0},
	&"snake": {"dx": 322.0, "dy": 288.0, "r": 60.0},
	&"zip": {"dx": 302.0, "dy": 446.0, "r": 52.0, "fs": 24},
	&"blast": {"dx": 470.0, "dy": 408.0, "r": 52.0},
	&"fly": {"dx": 520.0, "dy": 105.0, "r": 50.0, "fs": 24, "side": &"", "chip": false},
	&"quantum": {"dx": 506.0, "dy": 256.0, "r": 58.0, "fs": 24, "side": &"", "chip": false, "label": "POWERS"},
	&"aim_btn": {"dx": 176.0, "dy": 466.0, "r": 53.0, "fs": 24, "side": &"left"},
	&"down_fly": {"dx": 520.0, "r": 50.0},
	&"detonate": {"dx": 642.0, "dy": 110.0},
}
const SIMPLE_ONLY: Array[StringName] = [&"tp", &"slam"]
static var W150 := OS.get_environment("W150H_OLD") != "1"
static var _spots := {}
static var all_forced := false              ## tests of the wave 149 set (BUTTONS: ALL), whatever the settings file says


static func simple() -> bool:
	return W150 and not UiSettings.s_all_buttons and not all_forced


## Row `b` as the layout in use places it (the same dictionary when nothing differs).
static func spot(b: Dictionary) -> Dictionary:
	if not simple():
		return b
	var n: StringName = b.get("need", &"")
	if not SIMPLE_AT.has(n):
		return b
	if not _spots.has(n):
		var m := b.duplicate()
		m.merge(SIMPLE_AT[n], true)
		m["simple"] = true                                # TouchLayout.key_of: this place has an offset of its own
		_spots[n] = m
	return _spots[n]


## The modes a `need` can show in (the sets of the table above). Two buttons that share no mode are never on screen together and may share a slot.
const ALL_MODES: Array[StringName] = [&"foot", &"flight", &"interior", &"car", &"boat", &"tank", &"air"]
const ON_FOOT: Array[StringName] = [&"foot", &"flight", &"interior"]
const DRIVEN: Array[StringName] = [&"car", &"boat", &"tank", &"air"]
const NEED_MODES := {
	&"fire": [&"foot", &"flight", &"interior", &"tank", &"air"], &"car_fire": [&"car", &"boat"], &"pedals": [&"car", &"boat"], &"foot": ON_FOOT, &"aim_btn": [&"flight", &"interior"], &"foot_aim": [&"foot"], &"teleport": [&"foot", &"interior"], &"reload_chip": [&"foot", &"flight", &"interior"], &"blast": [&"foot"], &"arms2": [&"tank", &"air"],
	&"jump": [&"foot", &"flight", &"interior"], &"jump_v": [&"tank", &"air"], &"down_fly": [&"flight"], &"tp": [&"foot", &"flight", &"interior"], &"slam": [&"foot", &"flight"], &"handbrake": [&"car"], &"snake": [&"foot", &"flight"], &"zip": [&"foot"], &"fly": [&"foot"], &"land": [&"flight"],
	&"down": [&"air"], &"vehicle": [&"foot", &"interior", &"car", &"boat", &"tank", &"air"], &"interior": [&"interior"], &"use_in": [&"interior"], &"weapon": ON_FOOT, &"quantum": ON_FOOT,
	&"foot_ground": [&"foot", &"interior"], &"horn": [&"car"], &"view_ground": [&"car", &"boat", &"tank"], &"view_air": [&"air"], &"shell": [&"tank"],
	&"more": ON_FOOT, &"more_gadget": ON_FOOT, &"more_ammo": ON_FOOT, &"more_c4": ON_FOOT, &"more_ult": ON_FOOT, &"more_companion": ON_FOOT, &"more_garage": [&"foot", &"flight"],
	&"grab": ON_FOOT, &"garage_open": DRIVEN, &"radio": DRIVEN, &"drive_more": DRIVEN, &"flare": [&"air"], &"arms_cycle": [&"air"],
	&"tank_arms": [&"tank"], &"smoke": [&"tank"], &"nitro": [&"car", &"boat"], &"pulse": ALL_MODES,
}


const MOMENT: Array[StringName] = [&"zip", &"slam", &"blast"]       ## w150: the buttons that stand where the MORE tray opens: they step aside for it

## True when buttons `a` and `b` (rows of BUTTONS) can never be on screen together.
static func exclusive(a: Dictionary, b: Dictionary) -> bool:
	if not W140C and ((a["need"] == &"vehicle" and b["need"] == &"blast") or (b["need"] == &"vehicle" and a["need"] == &"blast")):
		return true                                  # wave 119 to 139: the context slot was ENTER / USE with something in reach, SNAKE BLAST without (w140: two places, both can be up)
	if (a["need"] == &"vehicle" and b["need"] == &"interior") or (a["need"] == &"interior" and b["need"] == &"vehicle"):
		return true                                  # the DOOR slot indoors: LEAVE (leave_building) everywhere but at the door, where USE says LEAVE
	if simple():                                     # w150: one place, never at the same time: ZIP (on the ground) and SLAM (in the air); what MORE opens and the buttons of the moment
		var na := String(a["need"])
		var nb := String(b["need"])
		if (na == "zip" and nb == "slam") or (na == "slam" and nb == "zip"):
			return true
		if (MOMENT.has(a["need"]) and nb.begins_with("more") and nb != "more_btn") or (MOMENT.has(b["need"]) and na.begins_with("more") and na != "more_btn"):
			return true
		if na == "teleport" or nb == "teleport":
			return true
	elif SIMPLE_ONLY.has(a["need"]) or SIMPLE_ONLY.has(b["need"]):
		return true
	var ma: Array = NEED_MODES.get(a["need"], ALL_MODES)
	for m: StringName in NEED_MODES.get(b["need"], ALL_MODES):
		if ma.has(m):
			return false
	return true


## The ABILITY wheel: the seven quantum verbs, plain names. `ui` indexes UiUtil.ABILITIES (the four classic verbs), `verb` is a QuantumVerbs id.
const WHEEL_ABILITIES := [
	{"id": &"blink", "label": "QUANTUM TELEPORT", "ui": 0},
	{"id": &"superpose", "label": "SUPERPOSITION", "ui": 2},
	{"id": &"entangle", "label": "ENTANGLE", "ui": 1},
	{"id": &"collapse", "label": "COLLAPSE", "ui": 3},
	{"id": &"shield", "label": "PHASE SHIELD", "verb": &"shield"},
	{"id": &"slip", "label": "TIME SLIP", "verb": &"slip"},
	{"id": &"arc", "label": "ARC", "verb": &"arc"},
]
## Wave 115: four more discs on the ABILITY wheel, quick casts of the snake powers (scripts/quantum/snake_ui.gd); they work with a gun in hand.
const SNAKE_ABILITIES := [
	{"id": &"snake_pull", "label": "SNAKE PULL", "snake": true},
	{"id": &"snake_net", "label": "SNAKE NET", "snake": true},
	{"id": &"snake_shield", "label": "SNAKE SHIELD", "snake": true},
	{"id": &"snake_kind", "label": "SNAKE TYPE", "snake": true},       # wave 119 (w119-blasts): picks the species of the SNAKE BLAST button (a ring of six); the old SNAKE BOMB quick cast threw blind (no ring) at a point in the air
]
const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back", &"sprint"]
const TIER_NAMES: Array[String] = ["LOW", "MED", "HIGH"]
const LONG_PRESS := 0.6             ## seconds: a finger held STILL on the FPS corner this long shows the readout, then the panel (TEST MENU in test mode), then hides both
const WHEEL_DWELL := 0.45           ## seconds on the QUANTUM TELEPORT disc of the open wheel before the finger takes it (hold to aim)
const AIM_TAP := 0.3                ## seconds: a press on AIM shorter than this (and not a look drag) is a tap, it latches AIM; a longer press aims while it is held
const AIM_TOGGLE: Array[StringName] = [&"foot_aim", &"aim_btn"]       ## the AIM buttons a tap latches (ROCKET in a tank or an aircraft presses the same action and is a plain hold)
const DRAG_TAP := 24.0              ## base px a finger may travel and still be a tap
## Wave 137: a finger that is still down when the game comes back to play (pause, a cutscene, a card) has these actions again; a one-shot action (ENTER, JUMP, SWING) is not pressed a second time.
const RESUME_ACTIONS: Array[StringName] = [&"fire", &"move_forward", &"move_back", &"look_back"]
## The QUANTUM TELEPORT disc of the ABILITY wheel under a finger that stays down: the same hold as the TELEPORT chip (aim, drag to look, release = go).
const WHEEL_BLINK := {"action": &"blink", "need": &"wheel_hold", "r": 42.0, "dx": 0.0, "dy": 0.0, "label": "TELEPORT"}
const GRAB_SHOW := 6.0              ## metres: an enemy or a car this close in front shows GRAB
const GRAB_SHOW_PROP := 3.5
const FUEL_GRAB_SHOW := 13.0        ## w146: metres a FIRESTORM fuel truck shows GRAB from (HeroVerbs.fuel_hurl)
const PULSE := 0.14                ## seconds a wheel pick holds its action
const WHEEL_HOLD := 0.4             ## seconds SWAP is held before the wheel opens (a short tap cycles the weapon)
const ERROR_ROWS := 9               ## newest error lines shown in the panel

var horns := 0                      ## times the HORN button sounded (tests)
var more_open := false:             ## the collapsed secondary cluster (ALT, MELEE, THROW, CROUCH, GADGET, CALL CAR, ally orders) is shown
	set(v):
		if v != more_open:
			_more_idle = 0.0                       # w145: a tray that opens (or closes) starts its idle clock again
			_more_fold_t = -1.0
		more_open = v
## w145-city-world (score_w144: "the ULT frame shows about 16 buttons"): the MORE tray folds itself away so a fight is not watched through a 3 x 3 grid of discs.
## (1) A finger that lets go of a CAST button of the tray (ULT, C4, THROW, GADGET) folds it MORE_CAST_FOLD s later: the blast is seen, not the tray.
## (2) A tray nobody touches for MORE_IDLE_FOLD s folds by itself. Nothing is removed: one tap on MORE brings every button back. W145H_OLD=1: the tray stays open.
static var W145H := OS.get_environment("W145H_OLD") != "1"
const MORE_CAST_FOLD := 0.35
const MORE_IDLE_FOLD := 8.0
const MORE_CASTS: Array[StringName] = [&"ultimate", &"charge_place", &"throw_item", &"gadget"]
var _more_idle := 0.0
var _more_fold_t := -1.0
## w146-more-fights (score_w145: "the heli / plane and tank HUDs still show 8 to 10 discs"): the vehicle HUD gets the on-foot tray's rule. A tank, a helicopter or a plane shows its
## rare extras (VIEW, ARMS, SHELL: VEH_EXTRAS) when the hero boards it, so they are seen and learned, and they fold into MORE. A finger on MORE brings every one of them back.
## FIRE, the second arm, UP / DOWN or BRAKE, EXIT and the FLARE / SMOKE defence never fold: nothing a fight needs is behind MORE. A car and a boat keep their set (the owner's
## seven circles). W146V_OLD=1: wave 145.
## w148-play (score_w146: "tray folds only on a timer"): NO CLOCK. The extras stay until the hero DRIVES (a new push of the stick, a pedal or FIRE; lifting off with UP is not yet flying: ARMS is still there to pick from), and a tray opened at
## the wheel or in the cockpit stays until he taps MORE again or starts a new drive input: what is on screen changes only when a finger does something. A held stick is not new.
## w148 integration: FIRE is not a drive input (a tank commander picks SHELL and ARMS between shots), and in the cockpit view VIEW, the way out of it, never folds.
static var W146V := OS.get_environment("W146V_OLD") != "1"
const VEH_DRIVE: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right"]
const VEH_EXTRAS: Array[StringName] = [&"view_ground", &"view_air", &"shell", &"arms_cycle", &"tank_arms"]
var _veh_folded := false
var _veh_driving_now := false
var _veh_was: Object = null
var veh_folds := 0                  ## times the vehicle extras folded into MORE (tests)
var more_folds := 0                 ## times the tray folded itself (tests)
var wheel := RadialWheel.new()      ## the ABILITY / WEAPON radial wheel
const SCRIM := 0.62                                 ## alpha of the dark scrim behind an open wheel ...
const SCRIM_WEAPON := 0.86                          ## ... and behind the weapon wheel, whose title box cuts the objective line in half (wave 114 critic): the line is all but gone
var controls_on := false            ## the touch controls are drawn and active
var touch_capable := false          ## the device has a touchscreen (controls_on while no controller is in use)
var perf_on := false                ## the perf readout is drawn (always with the controls, or with --perf)
var errors_on := false              ## the on-device error panel is shown (long-press the FPS box)
var perf_shown := false             ## the FPS readout is on screen: hidden by default, a long-press on its corner (under the minimap) shows it, long-press again opens the report panel, once more hides both

var _canvas: Control
var _last_state: StringName = &""
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_id := -1
var _held := {}                     ## finger index -> button dictionary
var aim_latched := false            ## wave 137: AIM was tapped: the aim action stays pressed (scope up, ADS spread and sensitivity) until the next tap on AIM
var _aim_tap := {}                  ## finger index on a latching AIM button -> [press msec, press position, AIM was latched before, the finger dragged]
static var aim_shown := false       ## an AIM button that latches is on the screen now (FirstUse: the AIM hint waits for it)
static var pause_tap_frame := -1    ## Engine.get_process_frames() of the last finger on PAUSE (Hud.tap ignores a press of that frame: it is the press that opened the menu)
var _perf_text := ""
var _copied_t := 0.0                ## seconds the COPY REPORT button shows COPIED
var _perf_t := 0.0
var _win_t := 0.0
var _win_n := 0
var _win_worst := 0.0
var _avg_fps := 0.0
var _min_fps := 0.0
var _use_near := false
var _slot_enter := false           ## w119-critic: what the outdoor context slot shows (ENTER or SNAKE BLAST), settled: see _settle_slot
var _slot_t := 0.0
static var CRITIC_OLD := OS.get_environment("W119C_OLD") == "1"     ## w119-critic fixes off (the fail-first run of tests/test_w119_critic.gd)
## w140-controls (score_w139: "a finger meant for BLAST seated the hero in a car in 3 of 6 snake runs"): BLAST and ENTER / HIJACK are two buttons in two places. BLAST never
## leaves its place while the hero is on foot, ENTER comes and goes in the DOOR slot, and neither ever stands where the other was. A swipe on BLAST is a quick flick off the
## button (BLAST_SWIPE within BLAST_SWIPE_TIME of the press); a thumb that drifts on a held aim no longer changes the species and loses the throw.
## W140C_OLD=1: the wave 139 controls (one shared slot, the 34 px swipe at any time) for the fail-first run of tests/test_w140_controls.gd.
static var W140C := OS.get_environment("W140C_OLD") != "1"
const OLD_BLAST_AT := Vector2(150.0, 500.0)      ## where BLAST stood until wave 139 (the DOOR slot)
const SLOT_SETTLE := 0.25           ## seconds a new ENTER / BLAST choice must hold before the slot changes (traffic in reach flipped it under the thumb: an ENTER tap threw a snake)
const SLOT_BLAST_KEEP := 2.5        ## seconds after a snake throw the slot stays SNAKE BLAST (a passing car took the button between two throws)
var _use_t := 0.0
var _shown_use: StringName = &""   ## w137 #11: the UseRouter target whose word the USE button showed at its last draw
var _swap_finger := -1              ## the finger on SWAP, or -1
var _swap_held := 0.0
var _swap_from := Vector2.ZERO
var _swap_slid := false             ## w148: the SWAP finger is off the button now (a lift there cancels)
static var W148T := OS.get_environment("W148T_OLD") != "1"
var _wheel_finger := -1             ## the finger dragging a wheel open from its button, or -1
var _wheel_held := 0.0
var _wheel_from_pos := Vector2.ZERO
var _wheel_moved := false
var _wheel_dwell := 0.0             ## seconds the dragging finger has rested on the QUANTUM TELEPORT disc
var _pulse_action: StringName = &""   ## the action a wheel pick holds pressed for PULSE seconds
var _pulse_t := 0.0
var _grab_near := false             ## something to GRAB is in front of the hero
var _grab_t := 0.0
var _swap_pulse := 0.0              ## seconds the swap action stays pressed after a tap
var _hot_finger := -1               ## the finger held on the readout's corner, shown or hidden (it still drives the stick or the look, the readout only listens); never a finger that pressed a button
var _hot_held := 0.0
var _hot_from := Vector2.ZERO
var _hot_tap := false               ## the press went down on the SHOWN readout: its lift cycles the tier
var _was_driving := false
## Wave 116 touch audit: a tap that goes down and up inside ONE rendered frame (a quick thumb at the 13 to 30 FPS the owner measured: both events arrive in the same input flush)
## pressed and released its action before any physics tick ran, so everything that polls Input.is_action_pressed (SNAKE, FLY / LAND, FIRE, the vehicle weapons) never saw it:
## the button did nothing. The release of such a tap now waits until one physics tick and one process frame have seen the action down. false = the old behaviour (tests).
static var hold_fast_taps := true
static var _chip_tex: Texture2D
static var door_air_fix := true               ## w118 critic: false = the old door label (EXIT while flying, where it cannot work)
var _blast_from := {}               ## w139-snakes: finger index -> where it went down on BLAST (a swipe up / down changes the species)
var draw_stats := {}                ## w140: what the last frame of the buttons drew: {arcs, sizes (the label sizes: a glyph atlas and a draw call each), sprites, labels} (tests)
var _blast_at := {}                 ## w140: finger index -> msec of its press on BLAST
const BLAST_SWIPE_OLD := 34.0       ## w139-snakes: px (at scale 1) of vertical travel that was a species swipe (3 mm on a phone: a held aim that drifted lost its throw)
const BLAST_SWIPE := 60.0           ## w140: px (at scale 1) of vertical travel of a species swipe: the thumb leaves the disc (r 52)
const DOOR_SNAP := 4                ## w140: px (at scale 1) the on-foot door label may shrink to share a label size already on screen
const BLAST_SWIPE_TIME := 0.45      ## w140: s after the press in which that travel is a swipe; later the press is a held aim, whatever the thumb does
var _press_at := {}                 ## finger index -> [physics frame, process frame] of the press
var _late := {}                     ## action -> [physics frame, process frame]: releases that wait for the game to see the press


func _ready() -> void:
	AirArms.ensure_actions()                       # w126-air: the FLARE button's action
	TankArms.ensure_actions()                      # w127-arms: the tank's ARMS chip action
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	controls_on = Game.force_touch or DisplayServer.is_touchscreen_available()
	touch_capable = controls_on
	perf_on = controls_on or OS.get_cmdline_user_args().has("--perf")
	perf_shown = OS.get_cmdline_user_args().has("--perf")
	for act: StringName in [&"snake_zip", &"horn", &"snake_blast", &"pulse"]:           # wave 118: buttons of their own (ZIP beside SWING, HORN; w148 PULSE); no key is bound here
		if not InputMap.has_action(act):
			InputMap.add_action(act)
	SnakeTraversal.split_buttons = controls_on
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.draw.connect(_draw_ui)
	Game.state_changed.connect(_on_state)
	var ms := MapScreen.new()                       # H3: tracks discovered cells even while closed; opened by a minimap tap or key M
	ms.name = "MapScreen"
	add_child(ms)
	set_process(controls_on or perf_on)


## A controller took over (true) or a finger / key came back (false): the touch overlay hides and shows itself (ControllerInput calls this).
func set_pad_mode(on: bool) -> void:
	controls_on = touch_capable and not on
	SnakeTraversal.split_buttons = controls_on            # a controller has ONE snake button again (contextual: zip at a target, else swing)
	if on:
		release_all()
	if _canvas != null:
		_canvas.queue_redraw()


## A held finger never survives losing the app (no touch-up event comes): everything is let go when the app is paused or loses focus.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_all()


func _exit_tree() -> void:
	release_all()
	SnakeTraversal.split_buttons = false


var _redraw_t := 0.0
var _fit_cache := {}                  ## button action -> [radius, scale, label, font size]: measuring a label is text shaping, it must not run for every button on every redraw


## The font size of a button label (fitted inside the disc), measured once per radius / scale / label.
func _label_size(b: Dictionary, font: Font, r: float, s: float) -> int:
	var label := _label_of(b)
	var e: Variant = _fit_cache.get(b["action"])
	if e != null and e[0] == r and e[1] == s and e[2] == label:
		return e[3]
	var fs := int(spot(b).get("fs", 26))
	for word: String in (label.split(" ") if two_lines(label) else PackedStringArray([label])):
		fs = mini(fs, int(UiUtil.fit_size(font, word, r * 2.0 - 10.0 * s, int(float(fs) * s)) / s))
	_fit_cache[b["action"]] = [r, s, label, fs]
	return fs


## A label of exactly two words is drawn on two lines (HAND / BRAKE, CALL / CAR, LET / GO): each word as large as the disc allows instead of one line at half the size.
static func two_lines(label: String) -> bool:
	return label.count(" ") == 1


var _story_hidden := false


func _process(delta: float) -> void:
	if not _late.is_empty():
		_flush_late()
	if (layer > 9) != wheel.is_open:                                       # an open wheel (and its scrim) is drawn above every plate and prompt of the HUD layer (10): nothing shows over a disc
		layer = 11 if wheel.is_open else 9
	if wheel.is_open != _story_hidden:                                  # the chapter banner and the radio subtitles step aside while the wheel is up (director review 4, #4: the wheel opened under the CHAPTER 1 title)
		_story_hidden = wheel.is_open
		if is_instance_valid(Game.story) and Game.story.get(&"view") != null:
			(Game.story.get(&"view") as Control).visible = not _story_hidden
	if _swap_pulse > 0.0:
		_swap_pulse -= delta
		if _swap_pulse <= 0.0:
			Input.action_release(&"swap")
	if _swap_finger != -1:
		_swap_held += delta / maxf(Engine.time_scale, 0.05)
		if _swap_held >= WHEEL_HOLD:
			var f := _swap_finger
			_swap_finger = -1
			_open_wheel(&"weapon", f, _swap_from)
	if _wheel_finger != -1:
		_wheel_held += delta / maxf(Engine.time_scale, 0.05)
		# wave 137 (controls audit 4): the thumb that opened ABILITY and RESTS on the QUANTUM TELEPORT disc takes it: the wheel closes, blink is held by that finger, the finger
		# looks, the lift teleports (one gesture: press ABILITY, slide, hold, aim, let go). A slide across the disc on the way to another one is not a rest.
		_tick_power(delta)
		var on_tp := wheel.is_open and wheel.kind == &"ability" and wheel.sel >= 0 and wheel.item_id(wheel.sel) == &"blink" and _wheel_moved
		if wheel.kind != &"power":
			_wheel_dwell = _wheel_dwell + delta / maxf(Engine.time_scale, 0.05) if on_tp else 0.0
		if _wheel_dwell >= WHEEL_DWELL and wheel.kind != &"power":
			var wf := _wheel_finger
			_wheel_finger = -1
			_wheel_dwell = 0.0
			_wheel_pick(wheel.sel, wf)
			wheel.close()
	if _pulse_t > 0.0:
		_pulse_t -= delta
		if _pulse_t <= 0.0 and _pulse_action != &"":
			Input.action_release(_pulse_action)
			_pulse_action = &""
	var drv := _driving()
	wheel.slow(delta, UiSettings.s_reduce_motion)
	if drv != _was_driving:                          # getting in or out starts with the secondary cluster closed
		_was_driving = drv
		more_open = false
	if W145H and more_open and not drv:            # w148: at the wheel no clock closes the tray (_veh_tick does, on a drive input)
		_more_tick(delta)
	_veh_tick()
	_tick_moment(delta)
	_grab_t -= delta
	if _grab_t <= 0.0:
		_grab_t = 0.25
		_grab_near = _grab_in_front()
	var aim_btn := _aim_toggle_shown()
	aim_shown = controls_on and aim_btn
	if aim_latched and not aim_btn:       # the hero got into a car, took off or walked through a door: the latch never follows him into another set of buttons (aim is ROCKET in a tank)
		_unlatch_aim()
	if _hot_finger != -1:
		_hot_held += delta / maxf(Engine.time_scale, 0.05)
		if _hot_held >= LONG_PRESS:
			_hot_finger = -1                             # one step for one press
			if not perf_shown:
				if Game.state == &"play":
					show_perf(true)
			else:
				var menu := get_tree().get_first_node_in_group(&"test_menu") if TestMode.available() else null
				if errors_on:
					errors_on = false                        # the panel is open: this press closes it and the readout
					show_perf(false)
				elif menu != null:
					menu.call(&"open")                       # test mode: the TEST MENU (it has the error panel switch); a release build keeps the error panel
				else:
					errors_on = true
			_canvas.queue_redraw()
	_win_t += delta
	_win_n += 1
	_win_worst = maxf(_win_worst, delta)
	if _win_t >= 1.0:
		_avg_fps = _win_n / _win_t
		_min_fps = 1.0 / maxf(_win_worst, 0.0001)
		_win_t = 0.0
		_win_n = 0
		_win_worst = 0.0
	_copied_t = maxf(_copied_t - delta, 0.0)
	_perf_t -= delta
	if _perf_t <= 0.0:
		_perf_t = 0.5
		_refresh_perf()
	_use_t -= delta
	if _use_t <= 0.0:
		_use_t = 0.15
		if _router_on() and not InteriorGameplay.active:
			_use_near = UseRouter.target() != &""            # w137 #12: the slot shows ENTER / GO IN / SIT ... exactly when a USE press does something (one decision, UseRouter)
		else:
			_use_near = _vehicle_in_reach() or InteriorGameplay.prompt != "" or RideUse.prompt() != "" or ShopFronts.prompt() != ""       # w122-shops: BUY beside a shopkeeper
	_settle_slot(delta)
	_redraw_t -= delta
	if Game.state == &"play" or Game.state == &"paused" or _last_state == &"play" or _last_state == &"paused":
		if _redraw_t <= 0.0 or Game.state != _last_state:         # LOW redraws the touch layer 20 times a second, LOW+ 12; a state change always redraws
			_redraw_t = LowPlus.hud_interval()
			_canvas.queue_redraw()      # one extra redraw after leaving play, so the dead screen does not keep the dimmed buttons
	_last_state = Game.state


## w119-critic: the outdoor context slot (ENTER or SNAKE BLAST) turns to ENTER only when a car has stayed in reach SLOT_SETTLE seconds (back to BLAST at once), never under a finger on it, and stays SNAKE BLAST while
## aiming and SLOT_BLAST_KEEP seconds after a throw. A change redraws at once, so the word drawn is the action a finger gets (the old slot followed every car that came within reach).
func _settle_slot(delta: float) -> void:
	if CRITIC_OLD:
		_slot_enter = _use_near
		return
	var sbi := SnakeBlasts.instance
	var keep := not W140C and is_instance_valid(sbi) and (sbi.aiming or sbi.since_throw < SLOT_BLAST_KEEP)       # w140: BLAST has its own place, ENTER need not wait for it
	var want := _use_near and not keep
	if want == _slot_enter:
		_slot_t = 0.0
		return
	_slot_t += delta
	if (_slot_t >= SLOT_SETTLE or not want) and (W140C or not _action_held(&"snake_blast")) and not _action_held(&"interact"):
		_slot_enter = want
		_slot_t = 0.0
		if _canvas != null:
			_canvas.queue_redraw()


## Wave 137: the game left play (pause, a cutscene, a reward card) or came back. Leaving lets go of every ACTION but keeps which finger is the stick, the look finger and the
## finger on a button: the old code forgot them, so a thumb that never left the glass steered and fired nothing until it was lifted ("the joystick stopped").
func _on_state(st: StringName) -> void:
	if st != &"play":
		release_all(true)
		return
	for b: Dictionary in _held.values():
		if b["action"] in RESUME_ACTIONS:
			Input.action_press(b["action"])
	if _stick_id != -1:
		_apply_stick()


## Forgets finger `id` (it went down again, so whatever it held before was lifted without a touch-up reaching this layer).
func _forget(id: int) -> void:
	if id == _stick_id:
		_stick_id = -1
	if id == _look_id:
		_look_id = -1
	_blast_from.erase(id)
	_blast_at.erase(id)
	if _held.has(id):
		if W145H and more_open and more_cast(_held[id] as Dictionary):
			_more_fold_t = MORE_CAST_FOLD                 # w145: the cast is away, the tray folds
		var act: StringName = (_held[id] as Dictionary)["action"]
		_held.erase(id)
		_press_at.erase(id)
		_aim_tap.erase(id)
		if not _action_held(act):
			Input.action_release(act)


func _unlatch_aim() -> void:
	aim_latched = false
	if not _action_held(&"aim"):
		Input.action_release(&"aim")
	if _canvas != null:
		_canvas.queue_redraw()


## A latching AIM button is on screen (the chip on the street, the AIM circle indoors and in snake flight).
func _aim_toggle_shown() -> bool:
	for b: Dictionary in BUTTONS:
		if b["need"] in AIM_TOGGLE and button_visible(b):
			return true
	return false


## Lets go of every action this layer pressed (exit, focus loss, a controller, tests). `keep_fingers` (a state change): the fingers keep their roles, see _on_state.
func release_all(keep_fingers := false) -> void:
	_swap_finger = -1
	aim_latched = false
	for a: StringName in MOVE_ACTIONS:
		Input.action_release(a)
	for b: Dictionary in BUTTONS:
		if not b.get("call", false) and not b.has("fn"):   # call and fn buttons (RADIO) press no action, and its action only exists once a radio does
			Input.action_release(b["action"])
	if _pulse_action != &"":
		Input.action_release(_pulse_action)
		_pulse_action = &""
	wheel.close()
	_wheel_finger = -1
	_swap_pulse = 0.0
	_late.clear()
	_aim_tap.clear()
	_hot_finger = -1
	if keep_fingers:
		for f: int in _held.keys():                       # a finger on a one-shot button (ENTER, JUMP, SWING) has nothing to come back to
			if not ((_held[f] as Dictionary)["action"] in RESUME_ACTIONS):
				_held.erase(f)
				_press_at.erase(f)
		return
	_held.clear()
	_press_at.clear()
	_stick_id = -1
	_look_id = -1


# ---------------------------------------------------------------------------------------------------------------------
# input
# ---------------------------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not controls_on and not perf_on:
		return
	if MapScreen.up and not (event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed):
		return                                                      # the open map owns the fingers (a lift still reaches touch_up so no finger stays held)
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			touch_down(t.index, t.position)
		else:
			touch_up(t.index, hold_fast_taps)                        # a real finger: a tap inside one frame is held until the game has seen it
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		touch_move(d.index, d.position, d.relative)


const PRESS_TICK_MS := 18         ## the haptic tick of a touch button press
var press_ticks := 0               ## button presses that asked for the tick (tests)


func touch_down(id: int, pos: Vector2) -> void:
	_forget(id)
	if controls_on and Game.is_playing() and wheel.is_open and wheel.sticky:       # a wheel a tap left open: a disc picks, anything else closes it (and is not a stick or look touch)
		var wi := wheel.hit(pos)                                        # (before the FPS box: wave 118, the ring may stand over it and a tap on a disc cycled the graphics tier)
		if wi >= 0 and _wheel_pick(wi, id):
			return                                                      # a class ring (WeaponWheel.ring_items) took its place: the wheel stays open
		wheel.close()
		return
	if perf_visible() and errors_on and _copy_rect().has_point(pos):
		var po := get_tree().get_first_node_in_group(&"perf_overlay")      # COPY REPORT (debug panel): the device report to the clipboard and user://perf_log.txt
		if po != null:
			_copied_t = 2.0
			(po as PerfOverlay).copy_report()
		return
	var live := controls_on and Game.is_playing()
	if live and pos.distance_to(_pause_center()) <= PAUSE_R * _scale() * 1.3:
		pause_tap_frame = Engine.get_process_frames()
		get_viewport().set_input_as_handled()                           # wave 137: the press is PAUSE's alone (Hud saw the same press with the pause menu already up)
		pause_requested.emit()
		return
	if live and not wheel.is_open:
		var hit := button_under(pos)                                    # the buttons first: before the minimap (LEFT HAND put MORE on it and a tap opened the map) and before the FPS corner
		if not hit.is_empty():
			_press_button(hit, id, pos)
			return
	if live and _minimap_rect().has_point(pos):                         # H3: a tap on the minimap opens the full map
		get_viewport().set_input_as_handled()
		Sfx.play(&"ui_tap")
		open_map()
		return
	if perf_on and (perf_visible() or (controls_on and Game.state == &"play")) and _perf_box().has_point(pos):
		_hot_finger = id                                # the FPS corner: a long STILL hold steps the readout (the press is NOT taken, the finger keeps playing). Wave 137: only a press that hit no button arms it
		_hot_held = 0.0
		_hot_from = pos
		_hot_tap = perf_visible()
		if _hot_tap:
			return                                      # the readout is up: the press is its own (a short tap cycles the tier, as before; no button's answering area reaches the strip and a button wins the press: audit 5)
	if not live:
		return
	var stick_side := pos.x > _vp_size().x * 0.58 if UiSettings.s_left_hand else pos.x < _vp_size().x * 0.42
	if stick_side and _stick_id == -1:
		_stick_id = id
		_stick_origin = pos
		_stick_pos = pos
	elif _look_id == -1:
		_look_id = id


## The visible button a finger at `pos` means, {} for none. Wave 137: of all the buttons whose answering circle holds the finger it is the one whose DRAWN edge is nearest
## (the first row of the table used to win: FIRE took the rim of JUMP at BUTTONS 140%, GADGET the lower edge of ULT).
func button_under(pos: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for b: Dictionary in BUTTONS:
		if not button_visible(b):
			continue
		var d := pos.distance_to(_button_center(b))
		if d <= hit_radius(b) and d - draw_radius(b) < best_d:
			best = b
			best_d = d - draw_radius(b)
	return best


## w145: the MORE tray's own clock (see MORE_CAST_FOLD / MORE_IDLE_FOLD). A finger on MORE or on a tray button keeps it open.
func _more_tick(delta: float) -> void:
	if not Game.is_playing():
		return
	var touched := false
	for hid: int in _held:
		if String((_held[hid] as Dictionary).get("need", &"")).begins_with("more"):
			touched = true
	if touched:
		_more_idle = 0.0
	else:
		_more_idle += delta / maxf(Engine.time_scale, 0.05)
	if _more_fold_t > 0.0:
		_more_fold_t -= delta / maxf(Engine.time_scale, 0.05)
		if _more_fold_t <= 0.0 and not touched:
			more_open = false
			more_folds += 1
			if _canvas != null:
				_canvas.queue_redraw()
			return
	if _more_idle >= MORE_IDLE_FOLD:
		more_open = false
		more_folds += 1
		if _canvas != null:
			_canvas.queue_redraw()


## w148: the vehicle extras and tray fold on the hero's own next drive input, never on a clock (see VEH_DRIVE).
func _veh_tick() -> void:
	var v: Object = Game.player.get("vehicle") if is_instance_valid(Game.player) else null
	var now := false
	for a: StringName in VEH_DRIVE:
		now = now or Input.is_action_pressed(a)
	if v != _veh_was:
		_veh_was = v
		_veh_folded = false
		_veh_driving_now = now
		return
	var fresh := now and not _veh_driving_now
	_veh_driving_now = now
	if v == null or not fresh or not Game.is_playing() or not W146V:
		return
	if more_open:
		more_open = false
		more_folds += 1
	if not _veh_folded and _craft_class() in [&"heli", &"plane", &"tank"]:
		_veh_folded = true
		veh_folds += 1
	if _canvas != null:
		_canvas.queue_redraw()


## w146: a tank, a helicopter or a plane shows its rare extras (VIEW, ARMS, SHELL) now: from boarding until the first drive input, and while MORE is open.
func veh_extras_shown() -> bool:
	if not W146V or more_open or not _veh_folded:
		return true
	return not (_craft_class() in [&"heli", &"plane", &"tank"])


## True when the button is one of the tray's CAST buttons (ULT, C4, THROW, GADGET): letting go of it folds the tray.
static func more_cast(b: Dictionary) -> bool:
	return String(b.get("need", &"")).begins_with("more") and MORE_CASTS.has(b.get("action", &""))


func _press_button(b: Dictionary, id: int, pos: Vector2) -> void:
	if String(b.get("need", &"")).begins_with("more") or b.get("fn", &"") == &"more":
		_more_idle = 0.0
	if VEH_EXTRAS.has(b.get("need", &"")):
		_more_idle = 0.0                                       # w146: a finger on a vehicle extra keeps an open tray up
	if b.get("action", &"") != &"fire":                        # w137-audio A14: a glass button has no travel: a very short tick says the press landed (FIRE kicks with every shot already)
		press_ticks += 1
		if b.get("action", &"") != &"teleport_now":              # w150: the teleport itself is felt
			Haptics.play(&"ui")
	if b.get("fn", &"") == &"wheel_ability":                   # ABILITY: press opens the wheel, drag and release picks, a quick tap leaves it open
		_open_wheel(&"ability", id, pos)
		return
	if b.has("fn"):                                            # CALL CAR / GARAGE / MORE: one tap, no action press
		if b["fn"] != &"horn":
			Sfx.play(&"ui_tap")
		if b["fn"] == &"skip":
			get_parent().call(&"skip_set_piece")
		elif b["fn"] == &"more":
			more_open = not more_open
		elif b["fn"] == &"horn":
			horn()
		elif b["fn"] == &"ally_hold":
			Companion.current.command(&"hold")
		elif b["fn"] == &"ally_attack":
			Companion.current.command(&"attack")
		elif b["fn"] == &"summon":
			CallIn.toggle()                          # wave 118 (w118-armour): the CALL-IN list: CAR (garage car or hover-bike, VehicleManager.summon_any), TANK, HELICOPTER, PLANE
		else:
			_open_garage()
		return
	if b.get("call", false):                                   # RADIO: one tap = Game.vehicles.radio.cycle() (no action press, so the key path cannot double-cycle)
		Game.vehicles.radio.cycle()
		Sfx.play(&"ui_tap")
		return
	if b["action"] == &"swap":                                 # a tap cycles (on release), a hold opens the wheel
		_swap_finger = id
		_swap_slid = false
		_swap_held = 0.0
		_swap_from = pos
		return
	if b["need"] in AIM_TOGGLE:
		_aim_tap[id] = [Time.get_ticks_msec(), pos, aim_latched, false]
	_held[id] = b
	if b["action"] == &"snake_blast":
		_blast_from[id] = pos
		_blast_at[id] = Time.get_ticks_msec()
	_press_at[id] = [Engine.get_physics_frames(), Engine.get_process_frames()]
	_late.erase(b["action"])
	Input.action_press(b["action"])
	if b["action"] == &"interact":
		Sfx.play(&"ui_tap")                                    # USE (enter / exit a car) answers with a soft tap
		if _router_on() and not _driving() and not InteriorGameplay.active:
			UseRouter.lock_to(_shown_use if _shown_use != &"" else UseRouter.target())       # w137 #11: the press does what the button showed when the finger went down


## Wave 137: the camera turns from a finger that holds one of these (it always did for FIRE, SWING, ZIP and FLY): AIM (a held AIM froze the view: aim, adjust, shoot needed a third
## thumb), ROCKET, the TELEPORT hold (the look IS the aim), and the held UP / DOWN of a flight.
func _looks(b: Dictionary) -> bool:
	if b["action"] in [&"fire", &"snake", &"snake_zip", &"fly", &"aim", &"blink", &"teleport_now"]:
		return true
	return b["need"] in [&"down", &"down_fly"] or (b["action"] == &"jump" and (_flying() or (_driving() and _craft_class() in [&"heli", &"plane"])))


func touch_move(id: int, pos: Vector2, rel: Vector2) -> void:
	if id == _hot_finger and pos.distance_to(_hot_from) > 48.0 * _scale():
		_hot_finger = -1                                # a stick drag or a look swipe is not a long press
	if id == _wheel_finger:
		_finger_at = pos
		wheel.sel = wheel.wedge(wheel.centre + (pos - _wheel_from_pos))       # the drag is read from where the thumb went down (the ring may sit beside it: see _open_wheel)
		if pos.distance_to(_wheel_from_pos) > 24.0 * _scale():
			_wheel_moved = true
		return
	if id == _swap_finger:
		for sb: Dictionary in BUTTONS:
			if sb["action"] == &"swap":
				_swap_slid = pos.distance_to(_button_center(sb)) > hit_radius(sb) * 1.5
	if _blast_from.has(id) and _held.has(id) and is_instance_valid(SnakeBlasts.instance):      # w139-snakes: a swipe on BLAST: up = the next species, down = the one before
		var from: Vector2 = _blast_from[id]
		var dv: Vector2 = pos - from
		var swipe := absf(dv.y) > BLAST_SWIPE_OLD * _scale() and absf(dv.y) > absf(dv.x) * 1.2
		if W140C:          # a quick flick off the disc, up or down (a thumb's arc leans sideways: mostly vertical is enough); a slow drift on a held aim is not a swipe
			var quick := float(Time.get_ticks_msec() - int(_blast_at.get(id, 0))) <= BLAST_SWIPE_TIME * 1000.0
			if SnakeSpecies.live() and from != Vector2.INF and quick and absf(dv.x) > BLAST_SWIPE * _scale() and absf(dv.x) > absf(dv.y) * 1.3:      # w149: a flick to the LEFT opens the ring of all snake types (flick, tap: any type in two touches), to the RIGHT throws a WEB SHOT
				_blast_from[id] = Vector2.INF
				SnakeBlasts.instance.open_ring()
				if dv.x < 0.0:
					var ba := pos
					for bb: Dictionary in BUTTONS:
						if bb["action"] == &"snake_blast":
							ba = _button_center(bb)
					wheel.open_at(&"ability", SnakeBlasts.ring_items(), wheel_centre(ba), _scale(), true, wheel_bounds())
					Sfx.play(&"ui_tap")
				elif SnakeWar.instance != null:
					SnakeWar.instance.cast(&"sv_web")
				_canvas.queue_redraw()
				return
			swipe = absf(dv.y) > BLAST_SWIPE * _scale() and absf(dv.y) >= absf(dv.x) and float(Time.get_ticks_msec() - int(_blast_at.get(id, 0))) <= BLAST_SWIPE_TIME * 1000.0
		if from != Vector2.INF and swipe:
			SnakeBlasts.instance.cycle(1 if dv.y < 0.0 else -1)
			_blast_from[id] = Vector2.INF                       # one swipe, one species: the next change needs a new swipe
			_canvas.queue_redraw()
		return
	if _aim_tap.has(id) and pos.distance_to((_aim_tap[id] as Array)[1]) > DRAG_TAP * _scale():
		(_aim_tap[id] as Array)[3] = true               # a look drag from AIM is a hold, not a tap
	if id == _stick_id:
		_stick_pos = pos
		if Game.is_playing():
			_apply_stick()
	elif id == _look_id or (_held.has(id) and _looks(_held[id])):       # the camera also turns from a finger that holds FIRE or SNAKE: swing and steer with one thumb
		_look(rel)


## `keep_fast` (the real input path): a press that no physics tick has seen yet is let go one tick later (see hold_fast_taps). A direct call lets go at once.
func touch_up(id: int, keep_fast := false) -> void:
	if id == _hot_finger:
		_hot_finger = -1
		if _hot_tap:                                    # a short tap on the SHOWN readout: the next graphics tier (a long press already took the finger away: _process)
			_hot_tap = false
			if perf_tap_cycles():                       # w137 (ui #11): only a developer's build cycles the tier; a player's stray tap changed the graphics, unsaved
				Game.set_tier_index((Game.tier_index() + 1) % Game.TIER_LABELS.size())
				_perf_t = 0.0
			return
	if id == _wheel_finger:
		_wheel_finger = -1
		if wheel.is_open:
			if wheel.kind in [&"ability", &"power"] and _wheel_held < RadialWheel.TAP_TIME and not _wheel_moved:
				wheel.sticky = true                                    # a tap: the wheel stays, the next tap picks
				wheel.sel = -1
			else:
				if wheel.sel >= 0 and _wheel_pick(wheel.sel):
					return                                              # the pick opened a class ring: it stays until a tap picks a weapon or closes it
				wheel.close()
		return
	if id == _swap_finger:
		_swap_finger = -1
		if W148T and _swap_slid:                              # w148: a finger that slid off the button and lifted elsewhere changed its mind: no weapon change
			_swap_slid = false
			return
		Input.action_press(&"swap")
		_swap_pulse = 0.12
		return
	if id == _stick_id:
		_stick_id = -1
		_stick_pos = _stick_origin
		if Game.is_playing():
			_apply_stick()
	if id == _look_id:
		_look_id = -1
	if _aim_tap.has(id):                                 # AIM: a tap flips the latch, a hold (or a look drag from it) aims only while it lasts
		var at0: Array = _aim_tap[id]
		_aim_tap.erase(id)
		var tapped := not bool(at0[3]) and float(Time.get_ticks_msec() - int(at0[0])) < AIM_TAP * 1000.0
		aim_latched = tapped and not bool(at0[2]) and Game.is_playing()
		_canvas.queue_redraw()
	_blast_from.erase(id)
	_blast_at.erase(id)
	if _held.has(id):
		if W145H and more_open and more_cast(_held[id] as Dictionary):
			_more_fold_t = MORE_CAST_FOLD                 # w145: the cast is away, the tray folds
		var act: StringName = (_held[id] as Dictionary)["action"]
		var at: Array = _press_at.get(id, [-1, -1])
		_held.erase(id)
		_press_at.erase(id)
		if keep_fast and Game.state == &"play" and (Engine.get_physics_frames() <= int(at[0]) or Engine.get_process_frames() <= int(at[1])):
			_late[act] = at                              # nothing has seen this press yet: _flush_late lets it go one tick later
		elif not _action_held(act):
			Input.action_release(act)
			if act in MOVE_ACTIONS and _stick_id != -1:
				_apply_stick()                           # a pedal was let go while the stick is pushed: the stick has the action again


## True while another finger still holds a button of the same action.
func _action_held(act: StringName) -> bool:
	if act == &"aim" and aim_latched:
		return true
	for b: Dictionary in _held.values():
		if b["action"] == act:
			return true
	return false


## Lets go of the fast taps (see hold_fast_taps) once a physics tick and a process frame have run with the action down.
func _flush_late() -> void:
	for act: StringName in _late.keys():
		var at: Array = _late[act]
		if Engine.get_physics_frames() > int(at[0]) and Engine.get_process_frames() > int(at[1]):
			_late.erase(act)
			if not _action_held(act):
				Input.action_release(act)
				if act in MOVE_ACTIONS and _stick_id != -1:
					_apply_stick()


func _apply_stick() -> void:
	var radius := STICK_RADIUS * _scale()
	var raw := _stick_pos - _stick_origin
	if raw.length() > radius:                       # a floating stick: the origin follows a finger that goes past the rim
		_stick_origin += raw.normalized() * (raw.length() - radius)
		raw = _stick_pos - _stick_origin
	var v := raw / radius
	if v.length() < STICK_DEAD:
		v = Vector2.ZERO
	_press(&"move_right", maxf(v.x, 0.0))
	_press(&"move_left", maxf(-v.x, 0.0))
	_press(&"move_back", maxf(v.y, 0.0))
	_press(&"move_forward", maxf(-v.y, 0.0))
	_press(&"sprint", 1.0 if v.length() >= SPRINT_AT and not (VehicleManager.W137 and _driving()) else 0.0)       # w137 #3: driving, a full push is a hard turn, not the nitro (the NITRO button is)


func _press(action: StringName, strength: float) -> void:
	if _action_held(action):                          # a pedal button (GAS / BRAKE) holds this action: the stick does not let it go
		Input.action_press(action, 1.0)
	elif strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _look(rel: Vector2) -> void:
	var p: Node = Game.player
	if not is_instance_valid(p) or not Game.is_playing():
		return
	var rig: Object = p.get("camera_rig")
	if rig != null and rig.has_method("add_look"):
		var ak := lerpf(1.0, UiSettings.s_ads, clampf(float(rig.call("get_ads_amount")), 0.0, 1.0)) if rig.has_method("get_ads_amount") else 1.0
		rig.call("add_look", rel.x * LOOK_SENS * UiSettings.s_look_x * ak, rel.y * LOOK_SENS * UiSettings.s_look_y * ak)


# ---------------------------------------------------------------------------------------------------------------------
# which buttons exist
# ---------------------------------------------------------------------------------------------------------------------

## A button is shown only when what it needs exists: the quantum powers need `player.quantum`, USE needs the vehicle module and a car in reach (or being in one).
func button_visible(b: Dictionary) -> bool:
	if simple():
		match b["need"]:
			&"teleport":                                     # the chip of wave 137: the big one took its place
				return false
			&"tp":
				return is_instance_valid(Game.player) and Game.player.get("quantum") != null and not _driving()
			&"slam":
				return not more_open and is_instance_valid(Game.player) and not _driving() and not InteriorGameplay.active and _airborne()
			&"zip":                                          # a ledge or a roof under the crosshair: settled (_zip_t), so a look that sweeps the street does not blink it
				if more_open or _airborne() or _zip_t <= 0.0:
					return false
			&"blast":
				if more_open or not (_fight or _action_held(&"snake_blast") or hint_action() == &"snake_blast"):
					return false
			&"fly":
				if not _airborne():
					return false
			&"reload_chip":
				var rw := Game.player.get("weapon") as PlayerWeapon if is_instance_valid(Game.player) else null
				if not more_open and not _action_held(&"reload") and hint_action() != &"reload" and (rw == null or not _mag_low(rw)):
					return false
	elif SIMPLE_ONLY.has(b["need"]):
		return false
	match b["need"]:
		&"quantum":
			return is_instance_valid(Game.player) and Game.player.get("quantum") != null and not _driving()
		&"weapon":
			return is_instance_valid(Game.player) and not _driving()
		&"more":
			return more_open and is_instance_valid(Game.player) and not _driving()
		&"more_c4":
			return more_open and is_instance_valid(Game.player) and not _driving() and Charges.current != null
		&"more_ult":
			return more_open and is_instance_valid(Game.player) and not _driving() and BlastOps.ultimates_open()
		&"detonate":
			return Charges.current != null and Charges.current.armed()
		&"more_gadget":
			return more_open and is_instance_valid(Game.player) and not _driving() and Gear.gadget != &""
		&"more_ammo":
			var aw: Variant = Game.player.get("weapon") if is_instance_valid(Game.player) else null
			return more_open and not _driving() and aw is PlayerWeapon and String((aw as PlayerWeapon).def["kind"]) == "hit" and (aw as PlayerWeapon).mech.allowed_ammo().size() > 1
		&"more_garage":
			return more_open and is_instance_valid(Game.vehicles) and Game.vehicles.has_method(&"summon_any") and not _driving() and not InteriorGameplay.active
		&"more_companion":
			return more_open and not _driving() and Companion.controllable()
		&"grab":
			return is_instance_valid(Game.player) and not _driving() and ((_grab_near and not _use_near) or _grab_held())       # a car in ENTER reach shows ENTER alone: one contextual button, not two
		&"interior":         # the DOOR slot indoors: LEAVE from anywhere (at the door the USE button stands in the same slot with the same word: one button, not two)
			return InteriorGameplay.active and not InteriorGameplay.vendor_open and is_instance_valid(InteriorGameplay.instance) and not InteriorGameplay.instance.busy and not _driving() \
					and not InteriorGameplay.prompt.begins_with("LEAVE")
		&"use_in":           # indoors, at a spot that offers something (TALK, CRACK, FREE): the MID slot
			return InteriorGameplay.active and not _driving() and InteriorGameplay.prompt != "" and not InteriorGameplay.prompt.begins_with("LEAVE") and not InteriorGameplay.vendor_open
		&"vehicle":          # the DOOR slot outdoors: ENTER beside a vehicle (or a ride), EXIT in one
			if InteriorGameplay.active and not _driving():
				return is_instance_valid(Game.vehicles) and _use_near and InteriorGameplay.prompt.begins_with("LEAVE")       # indoors only at the door: LEAVE
			return is_instance_valid(Game.vehicles) and ((_slot_enter and not _flying()) or _driving())       # in snake flight the DOOR slot is LAND
		&"driving":
			return is_instance_valid(Game.vehicles) and _driving()
		&"view_ground":
			return is_instance_valid(Game.vehicles) and _driving() and not (_craft_class() in [&"heli", &"plane"]) and veh_extras_shown()
		&"view_air":
			return is_instance_valid(Game.vehicles) and _driving() and _craft_class() in [&"heli", &"plane"] and (veh_extras_shown() or HeliCockpit.active())
		&"pedals":           # GAS and BRAKE: everything with wheels or a hull (a tank and the aircraft are driven by the stick alone)
			return is_instance_valid(Game.vehicles) and _driving() and not (_craft_class() in [&"heli", &"plane", &"tank"])
		&"handbrake":
			return is_instance_valid(Game.vehicles) and _driving() and not (_craft_class() in [&"heli", &"plane", &"tank", &"boat"])
		&"horn":
			return is_instance_valid(Game.vehicles) and _driving() and not (_craft_class() in [&"heli", &"plane", &"tank", &"boat"])
		&"jump":             # the LOW slot: JUMP on foot, UP in the air, BRAKE in a tank
			return not _driving()
		&"jump_v":
			return _driving() and _craft_class() in [&"heli", &"plane", &"tank"]
		&"shell":
			return _driving() and _car_armed() and BlastOps.is_shell_gun(Game.player.get("vehicle").get("kind")) and InputMap.has_action(&"ammo_type") and veh_extras_shown()
		&"arms2":            # the driven craft carries rockets, missiles or a second gun
			var dv: Object = Game.player.get("vehicle") if is_instance_valid(Game.player) else null
			return dv != null and dv.get("weapons") != null and bool(dv.get("weapons").call(&"has_alt")) and _craft_class() in [&"heli", &"plane", &"tank"]
		&"flare", &"arms_cycle":       # w126-air: the aircraft's flares / more than one arm to pick from
			var fa := _air_arms()
			if fa == null:
				return false
			return fa.has_flare if b["need"] == &"flare" else (fa.list.size() > 1 and veh_extras_shown())
		&"tank_arms", &"smoke":        # w127-arms: a military vehicle's smoke launchers / more than one arm to pick from
			var ta := _tank_arms()
			if ta == null:
				return false
			return ta.has_smoke if b["need"] == &"smoke" else (ta.list.size() > 1 and veh_extras_shown())
		&"down":             # helicopter, plane, snake flight: the second vertical button
			return is_instance_valid(Game.vehicles) and _driving() and _craft_class() in [&"heli", &"plane"]
		&"down_fly":
			return _flying()
		&"drive_more":       # the driving extras behind MORE: BACK, RADIO, GARAGE
			return more_open and is_instance_valid(Game.vehicles) and _driving()
		&"snake":
			return is_instance_valid(Game.player) and not _driving() and Game.player.get("snake") != null and (Game.player.get("snake") as SnakeTraversal).button_shown()
		&"zip":
			return is_instance_valid(Game.player) and not _driving() and not _flying() and Game.player.get("snake") != null and (Game.player.get("snake") as SnakeTraversal).button_shown()
		&"fly":              # FLY: on the ground and in the air, until the hero flies (then the DOOR slot reads LAND)
			return is_instance_valid(Game.player) and not _driving() and not _flying() and Game.player.get("snake") != null and (Game.player.get("snake") as SnakeTraversal).fly_button_shown()
		&"land":
			return _flying()
		&"fire":
			return not _driving() or (_car_armed() and _craft_class() in [&"heli", &"plane", &"tank"])
		&"car_fire":
			return _driving() and _car_armed() and not (_craft_class() in [&"heli", &"plane", &"tank"])
		&"more_btn":
			return is_instance_valid(Game.player)
		&"pulse":            # w148-play: there while there is something to use it on, and always in the MORE tray (the frame at rest keeps the owner's circles)
			var pu := Pulse.of_hero()
			return pu != null and Pulse.on and (more_open or pu.near())
		&"foot":
			return is_instance_valid(Game.player) and not _driving()
		&"aim_btn":          # the AIM circle: snake flight and indoors
			return is_instance_valid(Game.player) and not _driving() and (_flying() or InteriorGameplay.active)
		&"foot_aim":         # wave 137: the AIM chip, on the street (indoors and in snake flight AIM is a circle of its own). A default play frame stays at its 16 controls
			                 # (tests/test_hud_declutter.gd): the chip comes with a SCOPED weapon in hand (the one that could not be aimed at all), or always when the player asks (AIM BUTTON ALWAYS)
			return is_instance_valid(Game.player) and not _driving() and not _flying() and not InteriorGameplay.active and (UiSettings.s_touch_aim or aim_latched or scoped())
		&"teleport":         # wave 137: the QUANTUM TELEPORT chip of its own, when the player asks for it (TELEPORT BUTTON ON; else the ABILITY wheel: a finger kept on its disc aims).
			                 # On foot, with the quantum module; in snake flight the wheel keeps it (a held chip there would teleport the hero out of his flight)
			return UiSettings.s_touch_teleport and is_instance_valid(Game.player) and Game.player.get("quantum") != null and not _driving() and not _flying()
		&"reload_chip":      # the RELOAD chip: on foot and in snake flight (w137-combat: FIRE and AIM show in flight, a half magazine could not be topped up there)
			return is_instance_valid(Game.player) and not _driving()
		&"blast":            # SNAKE BLAST: on the street, always (w140: its own place; until wave 139 only while the shared slot was not ENTER)
			return is_instance_valid(Game.player) and not _driving() and not _flying() and (W140C or not _slot_enter) and InputMap.has_action(&"snake_blast") \
					and Game.player.get("snake") != null and (Game.player.get("snake") as SnakeTraversal).button_shown()
		&"foot_ground":      # CROUCH: on foot and not in snake flight (there the same action is the DOWN button)
			return is_instance_valid(Game.player) and not _driving() and not _flying()
		&"takedown":
			var pc: Object = Game.player.get("cover") if is_instance_valid(Game.player) else null
			return pc != null and pc.get("target") != null and is_instance_valid(pc.get("target"))
		&"garage_open":      # GARAGE: while driving, behind MORE
			return more_open and is_instance_valid(Game.vehicles) and Game.vehicles.has_method(&"get_garage") and _driving()
		&"skip_piece":       # SKIP SET PIECE: only inside an optional set piece
			var hud := get_parent()
			return hud != null and hud.has_method(&"skip_available") and bool(hud.call(&"skip_available"))
		&"radio":
			return more_open and is_instance_valid(Game.vehicles) and Game.vehicles.get("radio") != null and _driving()
		&"nitro":            # w137 #3: everything with wheels or a hull that has a nitro tank (not the aircraft or a tank). w137 integration: only while GAS (or the nitro itself)
			return VehicleManager.W137 and is_instance_valid(Game.vehicles) and _driving() and not (_craft_class() in [&"heli", &"plane", &"tank"]) \
					and (Input.is_action_pressed(&"move_forward") or Input.is_action_pressed(&"sprint"))       # is held: the nitro only burns under throttle, and the frame at rest stays the owner's seven circles (test_director_round2_c)
	return true


## w150: the hero is off the ground (a jump, a fall, a rope, a zip, a flight), long enough that the buttons of the air do not blink at every kerb.
func _airborne() -> bool:
	return _air_t > 0.0


var _air_t := 0.0                   ## s the buttons of the air stay (they come 0.12 s after the feet leave the ground)
var _zip_t := 0.0                   ## s ZIP stays after the last ledge under the crosshair
var _fight := false                 ## an enemy who knows about the hero is near
var _fight_t := 0.0


func _tick_moment(delta: float) -> void:
	_air_t = maxf(0.0, _air_t - delta)
	_zip_t = maxf(0.0, _zip_t - delta)
	var p := Game.player as Player if is_instance_valid(Game.player) else null
	if p == null or p.snake == null:
		_fight = false
		return
	if p.snake.mode == SnakeTraversal.Mode.FLY or p.snake.mode == SnakeTraversal.Mode.SWING or p.snake.mode == SnakeTraversal.Mode.CLIMB or (p.air_time > 0.12 and p.snake.mode == SnakeTraversal.Mode.NONE):
		_air_t = 0.15
	if p.snake.zip_ready and p.snake.mode == SnakeTraversal.Mode.NONE:
		_zip_t = 0.6
	_fight_t -= delta
	if _fight_t <= 0.0:
		_fight_t = 0.3
		var near := false
		if is_instance_valid(Game.enemies):
			for d: Variant in Game.enemies.get(&"list"):
				if is_instance_valid(d) and d is Drone and (d as Drone).active and not (d as Drone).dead and (d as Drone).aware and (d as Drone).global_position.distance_squared_to(p.global_position) < 3600.0:
					near = true
					break
		_fight = near


func _mag_low(w: PlayerWeapon) -> bool:
	var mag := int(w.get(&"mag"))
	return w.is_reloading() or (mag > 1 and int(w.get(&"ammo")) < mag)


## Wave 137 (controls audit 8): the action of the button the hint or the training step on screen names, &"" for none (FirstUse.button, Tutorial.button).
static func hint_action() -> StringName:
	if PowerTry.up():                                     # w150: TRY IT and the first lesson ring the button of the move
		return PowerTry.button()
	if not is_instance_valid(Game.story):
		return &""
	var tut: Object = Game.story.get(&"tutorial")
	if tut != null and tut.call(&"button") != &"":
		return tut.call(&"button")
	var fu: Object = Game.story.get(&"first_use")
	return fu.call(&"button") if fu != null else &""


## The edge chip's plate: a dark translucent rounded rectangle with a bright rim, white so that modulate tints it (the shape the StyleBoxFlat of wave 119 drew: 2.24 r by 2 r,
## corners of 0.32 of the height, a 2 px rim). Canvas rectangles of one texture batch into one draw call.
static func chip_sprite() -> Texture2D:
	if _chip_tex != null:
		return _chip_tex
	var w := 144
	var hgt := 128
	var img := Image.create(w, hgt, false, Image.FORMAT_RGBA8)
	var half := Vector2(w, hgt) * 0.5
	var rad := float(hgt) * 0.32
	var rim_w := 3.2
	for y in hgt:
		for x in w:
			var q := (Vector2(x + 0.5, y + 0.5) - half).abs() - (half - Vector2(rad, rad))
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - rad      # signed distance to the rounded edge: 0 on it, negative inside
			var inside := clampf(0.5 - d, 0.0, 1.0)
			var rim := clampf(0.5 - d, 0.0, 1.0) * clampf(d + rim_w + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.05, 0.1, 0.16, 0.74 * inside).lerp(Color(1, 1, 1, 1.0), rim))
	_chip_tex = ImageTexture.create_from_image(img)
	return _chip_tex


## The weapon in hand is a scoped one (its aimed view is the lens of ScopeView): on the street it has the AIM chip.
static func scoped() -> bool:
	if not is_instance_valid(Game.player):
		return false
	var rig := Game.player.get("camera_rig") as CameraRig
	return rig != null and rig.ads_fov <= ScopeView.SCOPED_FOV


## The label a button shows, in the active language (w137: the whole touch layer drew English whatever OPTIONS > LANGUAGE said).
func _label_of(b: Dictionary) -> String:
	return Tr.t_count(label_en(b))


## The English label of a button: USE reads ENTER on foot and EXIT in a car. DYNAMIC_LABELS lists every word this can return beside the table's own labels.
const DYNAMIC_LABELS: Array[String] = ["USE", "BUY", "LAND FIRST", "EXIT", "ENTER", "JAMMED", "NO ANCHOR", "UP", "BRAKE", "HAND BRAKE", "SKIP STEP", "FLY", "LAND", "LET GO", "CLIMB", "BOOST", "SWING", "PULSE", "WARP",
	"LEAVE", "TALK", "CRACK", "FREE", "SIT", "STAND", "TAKE", "MAN", "ROCKET", "MISSILE", "BOMB", "DROP", "LOCKED", "COAX", "MINIGUN", "QUANTUM", "QBOMB", "SMOKE", "FLARE", "COPIED", "SEND REPORT",
	"WATCH", "DANCE", "HEAL", "FRESHEN", "REST", "CHANGE", "HACK", "WIPE", "ROB", "BREAK", "PICK", "PLAY", "LIFT", "STOP"]          # w149-freedom: the things to do in a room


func label_en(b: Dictionary) -> String:
	if b["action"] == &"pulse" and Pulse.of_hero() != null:
		return Pulse.of_hero().label()                             # PULSE / WARP, the seconds while it charges
	if b["action"] == &"snake_blast":
		return SnakeBlasts.button_label()                          # wave 119 (w119-blasts): "FIRE 3", the species and the charges
	if b["action"] == &"interact":
		if _router_on() and not _driving() and not InteriorGameplay.active:
			_shown_use = UseRouter.target()
		if not _driving() and InteriorGameplay.active and InteriorGameplay.prompt != "":
			return str(InteriorGameplay.prompt).split(" ")[0]         # inside a building the button says what it does: LEAVE, TALK, CRACK, FREE (not ENTER)
		if not _driving() and InteriorGameplay.active:
			return "USE"                                      # nothing to do at this spot: never ENTER (a street word) inside a room
		if not _driving() and ShopFronts.prompt() != "":
			return "BUY"                                      # w122-shops: beside the shopkeeper of a walk-in shop
		var ride := RideUse.prompt()
		if not _driving() and ride != "":
			return ride.split(" ")[0]                         # CLIMB, SIT, STAND, TAKE, MAN, LEAVE
		if door_air_fix and _driving():
			var dv := Game.player.get("vehicle") as Vehicle
			if dv != null and not VehicleCraft.can_exit(dv):
				if VehicleManager.W137 and VehicleCraft.can_bail(dv):
					return "BAIL OUT"                         # w137 #19: in the air the door jumps clear (the snake glide), it no longer only says LAND FIRST
				return "LAND FIRST"                           # w118 critic: in the air the door said EXIT and a finger on it did nothing visible (243 m up)
		if _router_on() and not _driving():
			var rl := UseRouter.label_for(_shown_use)
			if rl != "":
				return rl                                     # w137 #4: GO IN at a street door, ENTER at a car: the word is the router's pick
		return "EXIT" if _driving() else "ENTER"
	if b["action"] == &"snake" and is_instance_valid(Game.player) and Game.player.get("snake") != null:
		return (Game.player.get("snake") as SnakeTraversal).button_label()
	if b["action"] == &"fly" and is_instance_valid(Game.player) and Game.player.get("snake") != null:
		var sfl := Game.player.get("snake") as SnakeTraversal
		return sfl.flight.button_label() if sfl.mode == SnakeTraversal.Mode.FLY else "FLY"       # LAND; FLY again once a landing can be called off (wave 116 critic)
	if b["action"] == &"snake_zip" and is_instance_valid(Game.player) and Game.player.get("snake") != null:
		var sz := Game.player.get("snake") as SnakeTraversal
		if sz.jam_t > 0.0:
			return "JAMMED"
		if sz.whiff_action == &"snake_zip" and SnakeFx.label_cue() != "":
			return SnakeFx.label_cue()                   # NO ANCHOR for a second after a ZIP that found nothing
	if b["action"] == &"jump" and not _driving() and is_instance_valid(Game.player) and Game.player.get("snake") != null and (Game.player.get("snake") as SnakeTraversal).mode == SnakeTraversal.Mode.FLY:
		return "UP"                                      # in snake flight the JUMP button climbs
	if b["action"] == &"jump" and _driving():
		var cc := _craft_class()
		if cc == &"heli" or cc == &"plane":
			return "UP"                                  # climb / nose up
		return "BRAKE" if cc == &"boat" or cc == &"tank" else "HAND BRAKE"
	if b.get("need", &"") == &"flare" and _air_arms() != null:
		return _air_arms().flare_label()                 # FLARE 12
	if b.get("need", &"") == &"smoke" and _tank_arms() != null:
		return _tank_arms().smoke_label()                # SMOKE 3
	if b.get("need", &"") == &"arms2" and _tank_arms() != null and _tank_arms().current() != &"":
		return _tank_arms().label()                      # w127-arms: COAX 300 / ATGM 4 / LOCKED 4 / SALVO 18
	if b.get("need", &"") == &"arms2" and _air_arms() != null and _air_arms().current() != &"":
		return _air_arms().label()                       # w126-air: MISSILE 8 / LOCKED 8 / BOMB 6 / DROP 3
	if b["action"] == &"aim" and b.get("need", &"") == &"arms2" and is_instance_valid(Game.vehicles):           # the secondary weapon says what it is: ROCKET, MISSILE, COAX
		var dv: Object = Game.vehicles.get("driven")
		var wp: Object = dv.get("weapons") if dv != null else null
		if wp != null and wp.get("alt_def") is Dictionary:
			return String((wp.get("alt_def") as Dictionary).get("short", "ROCKET"))
	if b["action"] == &"throw_item" and is_instance_valid(Game.player) and Game.player.get("throwables") is Throwables:
		return "THROW %d" % (Game.player.get("throwables") as Throwables).count()          # w137-combat: what is left (THROW / 2); a refused throw says why (CombatCue)
	if b["action"] == &"gadget" and is_instance_valid(Game.player) and Game.player.get("gadgets") is Gadgets:
		var gcd := (Game.player.get("gadgets") as Gadgets).cooldown(Gear.gadget)
		if gcd > 0.0:
			return "GADGET %ds" % ceili(gcd)                 # w137-combat: still cooling (GADGET / 9s, and the sweep around the disc)
	if b["action"] == &"skip_piece":
		var hud := get_parent()
		if hud != null and hud.has_method(&"step_skip_offered") and bool(hud.call(&"step_skip_offered")):
			return "SKIP STEP"
	return str(spot(b)["label"])


## True while the hero holds something (the GRAB button stays so it can be released).
func _grab_held() -> bool:
	var vb: Object = Game.player.get("verbs") if is_instance_valid(Game.player) else null
	return vb != null and vb.get("holding") == true


## Something the hero could GRAB is in front (polled 4 times a second: it scans the enemy, vehicle and prop groups).
func _grab_in_front() -> bool:
	if not controls_on or Game.state != &"play" or not is_instance_valid(Game.player) or _driving():
		return false
	var vb: Object = Game.player.get("verbs")
	if vb == null or not vb.has_method(&"find_target"):
		return false
	var t: Dictionary = vb.call(&"find_target")
	if t.is_empty():
		return false
	var d := ((t["pos"] as Vector3) - (Game.player as Node3D).global_position).length()
	if HeroVerbs.is_fuel_truck(t.get("node")):
		return d <= FUEL_GRAB_SHOW                                  # w146 HURL: a FIRESTORM fuel truck shows GRAB from farther (it is about to burn: a finger keeps its distance)
	return d <= (GRAB_SHOW if t["kind"] != &"prop" else GRAB_SHOW_PROP)           # a prop has to be close: the button must not sit on screen all the time


## Opens the radial wheel for `kind` while `finger` holds its button at `pos`. The wheel is laid out AROUND THE THUMB (the centre of the button that opened it) in the free
## arc that stays on the screen; every other button is hidden while it is open (scripts/ui/radial_wheel.gd, tests/test_menu_cut.gd).
func _open_wheel(kind: StringName, finger: int, pos: Vector2) -> void:
	if kind == &"ability" and simple():                          # w150: the POWERS wheel: two rings round the middle of the screen, the slide of the thumb picks
		_open_power(&"", finger, pos)
		return
	var at := pos
	var want: StringName = &"swap" if kind == &"weapon" else &"ability"
	for b: Dictionary in BUTTONS:
		if b["action"] == want:
			at = _button_center(b)                                   # the thumb sits on its button: the wheel opens around it
	at = wheel_centre(at)
	wheel.open_at(kind, wheel_items(kind), at, _scale(), false, wheel_bounds())
	_wheel_finger = finger if wheel.is_open else -1
	_wheel_held = 0.0
	_wheel_moved = false
	_wheel_from_pos = pos
	Sfx.play(&"ui_tap")
	_canvas.queue_redraw()


## The middle of the glass between the notches: where both rings of the POWERS wheel fit.
func power_centre() -> Vector2:
	var vp := _vp_size()
	var ins := _insets()
	return Vector2((ins.x + vp.x - ins.y) * 0.5, vp.y * 0.5)


## Opens the POWERS wheel (or one of its pages, &"verbs" / &"bombs") under finger `finger` (-1: it stays open for a tap).
func _open_power(page: StringName, finger: int, pos: Vector2) -> void:
	wheel.open_power(PowerCatalog.wheel_items(page), power_centre(), _scale(), finger < 0)
	_wheel_finger = finger if wheel.is_open else -1
	_wheel_held = 0.0 if page == &"" else 1.0
	_wheel_moved = page != &""
	_wheel_from_pos = pos
	_power_sel = -1
	_wheel_dwell = 0.0
	wheels_opened += 1
	Sfx.play(&"ui_tap")
	Haptics.play(&"wheel_open")
	_canvas.queue_redraw()


var wheels_opened := 0              ## POWERS wheels opened (tests, the lesson)
var last_power: StringName = &""    ## the last disc picked from it
var _power_sel := -1
const PAGE_DWELL := 0.3             ## s a finger rests on MORE SNAKES or BOMBS before their ring opens under it


## w150: a marker plate (or a round mark) never lies on a button: the nearest free place for a rect `r` (canvas px), looked for left, then down and up. Every marker that is pinned to
## something in the world asks here (InteriorPrompts, the waypoint of a step). Without the touch layer `r` comes back as it is.
static func clear_of_buttons(r: Rect2, node: Node) -> Rect2:
	var hud := node.get_tree().get_first_node_in_group(&"hud") as Hud if node != null and node.is_inside_tree() else null
	var tc := hud.touch as TouchControls if hud != null else null
	if tc == null or not tc.controls_on or Game.state != &"play":
		return r
	var spots: Array[Vector3] = [Vector3(tc._pause_center().x, tc._pause_center().y, PAUSE_R * tc._scale())]
	for b: Dictionary in BUTTONS:
		if tc.button_visible(b):
			var c := tc._button_center(b)
			spots.append(Vector3(c.x, c.y, tc.draw_radius(b) * (1.12 if spot(b).get("chip", false) else 1.0)))
	var s := tc._scale()
	var vp := tc._vp_size()
	var tries: Array[Vector2] = [Vector2.ZERO]
	for k in range(1, 15):
		var d := 30.0 * s * float(k)
		tries.append_array([Vector2(0.0, d), Vector2(-d, 0.0), Vector2(d, 0.0), Vector2(0.0, -d), Vector2(-d, d), Vector2(-d, -d)])
	for off in tries:
		var q := Rect2(r.position + off, r.size)
		if q.position.x < 6.0 or q.position.y < 6.0 or q.end.x > vp.x - 6.0 or q.end.y > vp.y - 6.0:
			continue
		var ok := true
		for c in spots:
			var at := Vector2(c.x, c.y)
			if Vector2(clampf(at.x, q.position.x, q.end.x), clampf(at.y, q.position.y, q.end.y)).distance_to(at) < c.z + 3.0 * s:
				ok = false
				break
		if ok:
			return q
	return r


## The finger on the POWERS wheel: a tick in the hand at every disc it crosses; a rest on MORE SNAKES / BOMBS opens that ring without lifting.
func _tick_power(delta: float) -> void:
	if not wheel.is_open or wheel.kind != &"power":
		return
	if wheel.sel != _power_sel:
		_power_sel = wheel.sel
		_wheel_dwell = 0.0
		if wheel.sel >= 0:
			Haptics.play(&"wheel_tick")
		_canvas.queue_redraw()
	if _wheel_finger != -1 and wheel.sel >= 0 and bool((wheel.items[wheel.sel] as Dictionary).get("opens", false)):
		_wheel_dwell += delta / maxf(Engine.time_scale, 0.05)
		if _wheel_dwell >= PAGE_DWELL:
			_open_power(wheel.item_id(wheel.sel), _wheel_finger, _finger_at)


var _finger_at := Vector2.ZERO


## Wave 118 (wave 116 list: eleven ability discs of 38 px): a wheel opened beside a screen edge fanned out over the free arc and its discs shrank to 62 %. The ring now
## opens where the whole circle fits (the point nearest the thumb), so the discs keep their size; the drag is read from where the thumb went down. false = the old place (tests).
static var wheel_fits := true


func wheel_centre(at: Vector2) -> Vector2:
	if not wheel_fits:
		return at
	var wb := wheel_bounds().grow(-RadialWheel.RADIUS * _scale() - 1.0)
	if wb.size.x <= 0.0 or wb.size.y <= 0.0:
		return at
	return Vector2(clampf(at.x, wb.position.x, wb.end.x), clampf(at.y, wb.position.y, wb.end.y))


## Where the centre of a wheel disc may sit (canvas px): the screen less the notch insets and an 8 px margin, less one disc radius.
func wheel_bounds() -> Rect2:
	var vp := _vp_size()
	var s := _scale()
	var m := (RadialWheel.ITEM_R + RadialWheel.EDGE) * s
	var ins := _insets()
	var top := UiUtil.insets_v(vp).x
	var bot := UiUtil.insets_v(vp).y
	return Rect2(Vector2(ins.x + m, top + m), Vector2(maxf(vp.x - ins.x - ins.y - 2.0 * m, 1.0), maxf(vp.y - top - bot - 2.0 * m, 1.0)))


## The discs of a wheel: {id, label, ready, active, cd, current}.
func wheel_items(kind: StringName) -> Array:
	var out: Array = []
	var p: Node = Game.player if is_instance_valid(Game.player) else null
	if p == null:
		return out
	if kind == &"weapon":
		return WeaponWheel.items() + SnakeUi.wheel_items()                 # the weapon classes, then the SNAKE and SNAKE BOMB wedges (wave 115)
	var qv: Object = p.get("qverbs")
	for d: Dictionary in WHEEL_ABILITIES + SNAKE_ABILITIES:
		var st := {"ready": true, "active": false, "cd": 0.0}
		if d.has("ui"):
			if p.get("quantum") == null:
				continue
			st = UiUtil.ability_state(p, UiUtil.ABILITIES[int(d["ui"])])
		elif d.has("snake"):
			st = SnakeUi.ability_state(d["id"])
		else:
			if qv == null:
				continue
			st = (qv as QuantumVerbs).ui_state(d["verb"])
		out.append({"id": d["id"], "type": &"snake" if d["id"] == SnakeBlasts.KIND_ACTION else &"ability", "label": SnakeUi.ability_label(d["id"]) if d.has("snake") else d["label"], "ready": bool(st["ready"]), "active": bool(st["active"]), "cd": float(st["cd"]), "current": false})
	return out


## A wheel pick: an ability holds its action for a moment (the same press the key makes), a weapon switches at once. Returns true when a class ring took the wheel's place (it stays open).
func _wheel_pick(i: int, finger := -1) -> bool:
	var id := wheel.item_id(i)
	if id == &"":
		return false
	if wheel.kind == &"weapon":
		var p: Node = Game.player if is_instance_valid(Game.player) else null
		if p != null and p.get("weapon") is PlayerWeapon:
			var pw := p.get("weapon") as PlayerWeapon
			var nxt := WeaponWheel.activate(wheel.items[i], pw)
			Sfx.play(&"ui_tap")
			if not nxt.is_empty():
				wheel.open_at(&"weapon", WeaponWheel.ring_items(StringName(nxt["tab"]), int(nxt["page"]), pw.current), wheel.centre, wheel.scale, true, wheel_bounds())
				return wheel.is_open
			return false
	elif wheel.kind == &"power":
		last_power = id
		var ready := bool((wheel.items[i] as Dictionary).get("ready", true))
		var res := PowerCatalog.pick(id)
		if res.has("page"):
			_open_power(res["page"], -1, wheel.centre)
			return true
		if not ready:
			Haptics.play(&"denied")
		if res.has("press"):
			var act: StringName = res["press"]
			if _pulse_action != &"":
				Input.action_release(_pulse_action)
			Input.action_press(act)
			_pulse_action = act
			_pulse_t = PULSE
	else:
		var sbp := SnakeBlasts.wheel_pick(self, id)                  # wave 119: SNAKE TYPE opens the ring of species, a species disc picks it
		if sbp != 0:
			return sbp == 2
		if _pulse_action != &"":
			Input.action_release(_pulse_action)
			_pulse_action = &""
		if id == &"blink" and finger >= 0:                           # wave 137: a finger DOWN on the QUANTUM TELEPORT disc holds blink as long as it stays (the 0.14 s pulse never reached the 0.22 s of hold-to-aim:
			_held[finger] = WHEEL_BLINK                              # the title mechanic could not be aimed on a phone). A quick tap is still the beacon; hold = aim, drag = look, release = go
			_press_at[finger] = [Engine.get_physics_frames(), Engine.get_process_frames()]
			_late.erase(id)
			Input.action_press(id)
			Sfx.play(&"ui_tap")
			return false
		Input.action_press(id)
		_pulse_action = id
		_pulse_t = PULSE
	Sfx.play(&"ui_tap")
	return false


## The WEAPON button face: the weapon's silhouette and "30 / 30" (reload shows RELOADING) instead of a text label.
func _weapon_face(c: Control, font: Font, centre: Vector2, r: float, s: float, labels: Array) -> void:
	var p: Node = Game.player if is_instance_valid(Game.player) else null
	if p == null or not (p.get("weapon") is PlayerWeapon):
		return
	var hud := get_parent()
	var ammo := str(hud.call(&"ammo_text")) if hud != null and hud.has_method(&"ammo_text") else ""
	if ammo == "RELOADING":
		ammo = "RELOAD"                                  # "..." said nothing (director review 3, #10)
	WeaponIcons.draw(c, SnakeUi.shown((p.get("weapon") as PlayerWeapon).current), Rect2(centre.x - r * 0.8, centre.y - r * 0.78, r * 1.6, r * 0.8), Color(UiUtil.CYAN, 0.95))
	labels.append([centre + Vector2(-r, r * 0.62), ammo, r * 2.0, 1.0, int(18.0)])


## The POWERS wheel: two rings of pictures, the picked one large in the middle with its name and one line of what it does.
func _draw_power(c: Control, font: Font, s: float) -> void:
	var vp := _vp_size()
	c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.0, 0.015, 0.04, 0.66))
	var disc := UiUtil.sprite(&"disc")
	var btn := UiUtil.sprite(&"button")
	c.draw_texture_rect(disc, Rect2(wheel.centre - Vector2.ONE * 356.0 * s, Vector2.ONE * 712.0 * s), false, Color(0.01, 0.05, 0.09, 0.72))
	for g in 2:
		c.draw_arc(wheel.centre, RadialWheel.POWER_R[g] * s, 0.0, TAU, 72, Color(UiUtil.CYAN, 0.14), 2.0 * s, false)
	var n := wheel.items.size()
	for i in n:                                                     # plates first, then pictures, then words: one batch each
		var it: Dictionary = wheel.items[i]
		var ic := wheel.item_centre(i)
		var r := wheel.item_r(i) * (1.16 if i == wheel.sel else 1.0)
		var tint: Color = it.get("color", UiUtil.CYAN)
		var dim := 1.0 if bool(it["ready"]) or bool(it["active"]) else 0.4
		if i == wheel.sel or bool(it["active"]):
			c.draw_texture_rect(disc, Rect2(ic - Vector2.ONE * r * 1.14, Vector2.ONE * r * 2.28), false, Color(tint, 0.75))
		c.draw_texture_rect(disc, Rect2(ic - Vector2.ONE * r * 0.97, Vector2.ONE * r * 1.94), false, Color(tint.r * 0.16, tint.g * 0.16, tint.b * 0.2, 1.0) if i != wheel.sel else Color(tint.r * 0.5, tint.g * 0.5, tint.b * 0.5, 1.0))
		c.draw_texture_rect(btn, Rect2(ic - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(tint, 0.95 * dim))
	for i in n:
		var it: Dictionary = wheel.items[i]
		var ic := wheel.item_centre(i)
		var r := wheel.item_r(i) * (1.16 if i == wheel.sel else 1.0)
		var dim := 1.0 if bool(it["ready"]) or bool(it["active"]) else 0.4
		PowerCatalog.draw_icon(c, it["icon"], ic - Vector2(0.0, r * 0.2), r * 0.56, Color((it.get("color", Color.WHITE) as Color).lerp(Color.WHITE, 0.75), dim))
		if float(it["cd"]) > 0.0:
			c.draw_arc(ic, r + 3.0 * s, -PI * 0.5, -PI * 0.5 + TAU * float(it["cd"]), 24, Color(UiUtil.AMBER, 0.9), 3.0 * s, false)
	for i in n:
		var it: Dictionary = wheel.items[i]
		var ic := wheel.item_centre(i)
		var r := wheel.item_r(i) * (1.16 if i == wheel.sel else 1.0)
		var dim := 1.0 if bool(it["ready"]) or bool(it["active"]) else 0.5
		var words := Tr.t(str(it["label"])).split(" ")
		var fs := 17
		for w: String in words:
			fs = mini(fs, int(UiUtil.fit_size(font, w, r * 1.8, int(17.0 * s)) / s))
		var y := ic.y + r * (0.66 if words.size() == 1 else 0.52)
		for k in mini(words.size(), 2):
			c.draw_string(font, Vector2(ic.x - r, y + float(k) * float(fs) * 0.95 * s), words[k], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(float(fs) * s), Color(1, 1, 1, 0.98 * dim))
	var head := Tr.t("POWERS")
	var line := Tr.t("Slide to a power and let go")
	var hc := UiUtil.CYAN
	if wheel.sel >= 0 and wheel.sel < n:
		var it: Dictionary = wheel.items[wheel.sel]
		head = Tr.t(str(it["label"]))
		line = Tr.t(str(it["how"]))
		hc = it.get("color", UiUtil.CYAN)
		PowerCatalog.draw_icon(c, it["icon"], wheel.centre - Vector2(0.0, 52.0 * s), 30.0 * s, hc)
	var wmax := 206.0 * s
	var hs := UiUtil.fit_size(font, head, wmax, int(30.0 * s))
	c.draw_string(font, wheel.centre + Vector2(-wmax * 0.5, 4.0 * s), head, HORIZONTAL_ALIGNMENT_CENTER, wmax, hs, hc)
	c.draw_multiline_string(font, wheel.centre + Vector2(-wmax * 0.5, 28.0 * s), line, HORIZONTAL_ALIGNMENT_CENTER, wmax, int(18.0 * s), 4, Color(1, 1, 1, 0.92))


## The radial wheel: a faint disc behind, one button sprite per item (name or weapon silhouette), the picked wedge bright.
func _draw_wheel(c: Control, font: Font, s: float) -> void:
	if wheel.kind == &"power":
		_draw_power(c, font, s)
		return
	var n := wheel.items.size()
	c.draw_rect(Rect2(Vector2.ZERO, _vp_size()), Color(0.0, 0.02, 0.04, SCRIM_WEAPON if wheel.kind == &"weapon" else SCRIM))             # a scrim: the buttons and plates under the wheel step back instead of showing through the discs (the weapon wheel's title box covers the middle of the objective line: wave 114 critic, the line is all but gone behind it)
	var ring := RadialWheel.RADIUS * s
	c.draw_arc(wheel.centre, ring, 0.0, TAU, 64, Color(UiUtil.CYAN, 0.16), 3.0 * s, false)  # the track the discs sit on, and the thumb's own dot in the middle
	c.draw_texture_rect(UiUtil.sprite(&"disc"), Rect2(wheel.centre - Vector2.ONE * 30.0 * s, Vector2.ONE * 60.0 * s), false, Color(UiUtil.CYAN, 0.22))
	var r := RadialWheel.ITEM_R * s * wheel.disc_scale()                    # a dozen wedges or a narrow fan make the discs a little smaller so that they never overlap
	var texts: Array = []
	var cap := ""
	for i in n:
		var it: Dictionary = wheel.items[i]
		var ic := wheel.item_centre(i)
		var tint := UiUtil.CYAN
		var dim := 1.0
		if bool(it["active"]) or i == wheel.sel:
			tint = UiUtil.AMBER
		elif not bool(it["ready"]):
			dim = 0.45
		if it.has("color") and i != wheel.sel:                                    # w149: a snake type wears its own colour; the one in use glows
			tint = it["color"]
			if bool(it["active"]):
				c.draw_texture_rect(UiUtil.sprite(&"disc"), Rect2(ic - Vector2.ONE * r * 1.16, Vector2.ONE * r * 2.32), false, Color(tint, 0.6))
		if i == wheel.sel:
			c.draw_texture_rect(UiUtil.sprite(&"disc"), Rect2(ic - Vector2.ONE * r * 1.12, Vector2.ONE * r * 2.24), false, Color(tint, 0.35))
		c.draw_texture_rect(UiUtil.sprite(&"disc"), Rect2(ic - Vector2.ONE * r * 0.98, Vector2.ONE * r * 1.96), false, Color(0.02, 0.05, 0.08, 0.97))      # opaque: RELOAD / ABILITY never show through a disc
		c.draw_texture_rect(UiUtil.sprite(&"button"), Rect2(ic - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(tint, 0.95 * dim))
		if float(it["cd"]) > 0.0:
			c.draw_arc(ic, r + 4.0 * s, -PI * 0.5, -PI * 0.5 + TAU * float(it["cd"]), 28, Color(tint, 0.9), 3.0 * s, false)
		if wheel.kind == &"weapon":
			# director review 5, defect 9: the picture fills the disc, the label is the class in full words (PISTOL, SHOTGUN), a badge counts the weapons owned in the class
			if StringName(it.get("type", &"")) == &"page":                          # the NEXT disc of a class ring: an arrow and the page
				var pc := ic + Vector2(0.0, -r * 0.18)
				c.draw_colored_polygon(PackedVector2Array([pc + Vector2(-r * 0.34, -r * 0.42), pc + Vector2(r * 0.42, 0.0), pc + Vector2(-r * 0.34, r * 0.42)]), Color(tint, 0.97))
			else:
				WeaponIcons.draw(c, StringName(it.get("icon", it["id"])), Rect2(ic.x - r * 0.92, ic.y - r * 0.86, r * 1.84, r * 1.1), Color(1, 1, 1, 0.97 * dim))
			texts.append([ic + Vector2(-r, r * 0.66), str(it.get("cname", it["label"])), r * 2.0, 17.0 if str(it.get("cname", "")).length() < 7 else (14.5 if str(it.get("cname", "")).length() < 10 else 12.5), dim])
			if bool(it.get("fav", false)):                                            # a starred weapon in a ring
				var sc := ic + Vector2(-r * 0.7, -r * 0.7)
				var spts := PackedVector2Array()
				for q in 10:
					var ang := -PI * 0.5 + TAU * float(q) / 10.0
					spts.append(sc + Vector2(cos(ang), sin(ang)) * (14.0 if q % 2 == 0 else 6.0) * s)
				c.draw_colored_polygon(spts, Color(UiUtil.AMBER, 0.97))
			if int(it.get("owned", 1)) > 1:
				var outward := (ic - wheel.centre).normalized() if ic.distance_to(wheel.centre) > 1.0 else Vector2(0.7, -0.7)
				var side := 1.0 if outward.x >= -0.15 else -1.0                           # the count sits at an upper corner of the disc: outside the ring for the discs of the upper half, inside it for the lower half,
				if outward.y > 0.2:                                                       # so that on a crowded ring it never covers the name of the disc next to it
					side = -side
				var bc := ic + Vector2(side * r * 0.8, -r * 0.8)
				var br := (13.0 if r < RadialWheel.ITEM_R * s * 0.9 else 15.0) * s
				c.draw_texture_rect(UiUtil.sprite(&"disc"), Rect2(bc - Vector2.ONE * br, Vector2.ONE * br * 2.0), false, Color(UiUtil.MAGENTA, 0.95))
				texts.append([bc + Vector2(-br, br * 0.47), str(int(it["owned"])), br * 2.0, 16.0, 1.0])
			if i == wheel.sel or (wheel.sel < 0 and bool(it.get("current", false))):
				cap = str(it.get("wname", "")) + (("    TAP: CHOOSE FROM %d" % int(it["owned"])) if int(it.get("owned", 1)) > 1 and bool(it.get("current", false)) else "")
		else:
			var words := str(it["label"]).split(" ")
			var fsz := 18.0
			for w: String in words:
				fsz = minf(fsz, float(UiUtil.fit_size(font, w, r * 2.0 - 10.0 * s, int(18.0 * s))) / s)
			var y0 := ic.y + fsz * s * 0.34 - (float(words.size() - 1) * fsz * s * 0.55)
			for k in words.size():
				texts.append([Vector2(ic.x - r, y0 + float(k) * fsz * s * 1.1), words[k], r * 2.0, fsz, dim])
	if cap != "":                                                           # the name of the weapon under the finger (or in the hand), large, at the top of the screen
		var csz := int(30.0 * s)
		var cw := minf(float(font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, csz).x) + 56.0 * s, _vp_size().x - 40.0 * s)
		var cr := Rect2((_vp_size().x - cw) * 0.5, UiUtil.insets_v(_vp_size()).x + 16.0 * s, cw, 56.0 * s)
		c.draw_rect(cr, Color(0.02, 0.05, 0.09, 0.96))
		c.draw_rect(cr, Color(UiUtil.AMBER, 0.95), false, 2.5 * s)
		c.draw_string(font, Vector2(cr.position.x, cr.position.y + 39.0 * s), Tr.t(cap), HORIZONTAL_ALIGNMENT_CENTER, cw, csz, Color(1, 1, 1, 0.98))
	for t: Array in texts:
		c.draw_string(font, (t[0] as Vector2) + Vector2(1.2, 1.2) * s, Tr.t(str(t[1])), HORIZONTAL_ALIGNMENT_CENTER, t[2], int(float(t[3]) * s), Color(0, 0, 0, 0.8 * float(t[4])))
		c.draw_string(font, t[0], Tr.t(str(t[1])), HORIZONTAL_ALIGNMENT_CENTER, t[2], int(float(t[3]) * s), Color(1, 1, 1, 0.97 * float(t[4])))


## The touch controls on screen right now: the stick, every visible button (by action) and the pause button. Empty unless the controls are on and the game is playing.
func visible_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if not controls_on or Game.state != &"play":
		return out
	out.append(&"stick")
	for b: Dictionary in BUTTONS:
		if button_visible(b):
			out.append(b["action"])
	out.append(&"pause")
	return out


func _minimap_rect() -> Rect2:
	return minimap_at(_vp_size())


static func minimap_at(vp: Vector2) -> Rect2:
	var s := UiUtil.ui_scale(vp)                          # the minimap is the HUD's: it follows HUD SIZE
	return Rect2(Vector2(UiUtil.insets(vp).x + 16.0 * s, 14.0 * s + UiUtil.insets_v(vp).x), Vector2(Hud.MINIMAP, Hud.MINIMAP) * s)


func open_map() -> void:
	var ms := get_node_or_null("MapScreen") as MapScreen
	if ms == null:
		ms = MapScreen.new()
		ms.name = "MapScreen"
		add_child(ms)
	ms.open()


func _open_garage() -> void:
	var gs := get_node_or_null("GarageScreen") as GarageScreen
	if gs == null:
		gs = GarageScreen.new()
		gs.name = "GarageScreen"
		add_child(gs)
	gs.open()


func _driving() -> bool:
	return is_instance_valid(Game.player) and Game.player.get("vehicle") != null


## The hero is in snake flight.
func _flying() -> bool:
	return is_instance_valid(Game.player) and Game.player.get("vehicle") == null and Game.player.get("snake") != null and (Game.player.get("snake") as SnakeTraversal).mode == SnakeTraversal.Mode.FLY


## The mode whose set of buttons is on screen: &"foot", &"flight", &"interior", or the class of the driven vehicle (&"car", &"bike", &"hover", &"boat", &"tank", &"heli", &"plane").
func mode() -> StringName:
	if _driving():
		return _craft_class()
	if _flying():
		return &"flight"
	return &"interior" if InteriorGameplay.active else &"foot"


## The HORN button: the sound, and the traffic ahead hears it (VehicleManager.hear).
func horn() -> void:
	var v := Game.player.get("vehicle") as Node3D if is_instance_valid(Game.player) else null
	if v == null:
		return
	horns += 1
	Sfx.horn()                                                    # the same horn as the key: one blast per 0.9 s, the traffic hears each blast once


## The driven car carries a mounted weapon (rail gun, cannon, bolt gun): only then the FIRE button stays in a car.
func _car_armed() -> bool:
	var v: Object = Game.player.get("vehicle") if is_instance_valid(Game.player) else null
	return v != null and v.get("kind") is StringName and VehicleWeapons.has_weapon(v.get("kind") as StringName)


## w126-air: the AirArms of the aircraft being flown, or null.
func _air_arms() -> AirArms:
	var v: Object = Game.player.get("vehicle") if is_instance_valid(Game.player) else null
	if v == null or not (_craft_class() in [&"heli", &"plane"]):
		return null
	var w: Object = v.get("weapons")
	return w.get("arms") as AirArms if w != null else null


## The handling class of the vehicle being driven (&"car" when on foot).
## w127-arms: the driven military vehicle's arms (TankArms), null otherwise.
func _tank_arms() -> TankArms:
	if not _driving():
		return null
	var v: Object = Game.player.get("vehicle") if is_instance_valid(Game.player) else null
	var w: Object = v.get("weapons") if v != null else null
	return w.get("tarms") as TankArms if w != null else null


func _craft_class() -> StringName:
	var v: Object = Game.player.get("vehicle") if is_instance_valid(Game.player) else null
	return StringName(v.get("cls")) if v != null and v.get("cls") is StringName else &"car"


## w137 (checker): the USE slot follows UseRouter only with the game's own vehicle manager; with another one (a test's stand-in with `nearest` only) the wave 136 rules decide, as before.
func _router_on() -> bool:
	return VehicleManager.W137 and Game.vehicles is VehicleManager


func _vehicle_in_reach() -> bool:
	if not is_instance_valid(Game.vehicles) or not is_instance_valid(Game.player) or not Game.vehicles.has_method(&"nearest"):
		return false
	if Game.vehicles.has_method(&"reach_car"):
		return Game.vehicles.call(&"reach_car", Game.player.global_position) != null
	return Game.vehicles.call(&"nearest", Game.player.global_position, USE_REACH) != null


# ---------------------------------------------------------------------------------------------------------------------
# layout
# ---------------------------------------------------------------------------------------------------------------------

func _vp_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _scale() -> float:
	return touch_scale(_vp_size())


## Wave 137: the scale of the touch buttons. HUD SIZE under 100 % shrinks the text and the plates, NOT the buttons (at 80 % a secondary button answered on 41 px and was drawn
## 35 px across on an 844x390 phone: the 44 px floor of the comments held only at 100 %); BUTTONS is the slider for them. Above 100 % they grow with the HUD as before.
static func touch_scale(vp: Vector2) -> float:
	return maxf(vp.y / BASE_H * maxf(UiSettings.s_hud_scale, 1.0), 0.1)


## The radius button `b` is DRAWN with (canvas px): its table radius, the BUTTONS setting as far as its neighbours leave room (size_factor), the scale.
func draw_radius(b: Dictionary) -> float:
	return base_r(b) * size_factor(b, _vp_size()) * _scale()


## The radius of the circle that ANSWERS for `b`: a little more than what is drawn, never under 64 base px across, and never under 44 px on an 844x390 phone
## (UiUtil.TOUCH_TARGET at the screen's own height, whatever HUD SIZE and BUTTONS say).
func hit_radius(b: Dictionary) -> float:
	return hit_radius_at(b, _vp_size())


static func hit_radius_at(b: Dictionary, vp: Vector2) -> float:
	var s := touch_scale(vp)
	return maxf(maxf(base_r(b) * size_factor(b, vp), UiUtil.TOUCH_MIN * 0.5) * s * 1.15, UiUtil.TOUCH_TARGET * 0.5 * vp.y / BASE_H)


const LH_MORE_FROM := 140.0         ## LEFT HAND: the top rows from this dy down (everything behind MORE) ...
const LH_MORE_SHIFT := 110.0        ## ... stand this far further from the right edge
const SIZE_GAP := 3.0               ## base px kept free between two grown discs
static var _size_cache := {}        ## layout key -> {row index of BUTTONS: factor}


## Wave 137: what BUTTONS (UiSettings.s_button_size) does to button `b`. Under 100 % it is the setting. Above, a disc grows only as far as its nearest neighbour of the same
## mode (and PAUSE, and the screen edge) leaves room: at 140 % FIRE and JUMP were drawn into each other (centres 198 apart, radii 120 + 87) and FIRE answered on the rim of JUMP.
static func size_factor(b: Dictionary, vp: Vector2) -> float:
	var want := UiSettings.s_button_size
	if want <= 1.0:
		return want
	var key := "%s|%s|%s|%s|%d" % [str(vp) + ("S" if simple() else ""), str(UiSettings.s_left_hand), str(UiSettings.s_hud_scale), str(UiUtil.insets(vp)), UiSettings.s_touch_layout.hash()]
	if not _size_cache.has(key):
		if _size_cache.size() > 8:
			_size_cache.clear()
		_size_cache[key] = _room(vp)
	return clampf(float((_size_cache[key] as Dictionary).get(BUTTONS.find(b), want)), 1.0, want)


## w137: the radius of `b` in base px before the BUTTONS setting: the table's, times the size the player gave its slot in the MOVE BUTTONS editor (TouchLayout, 1 by default).
static func base_r(b: Dictionary) -> float:
	var r := float(spot(b)["r"])
	return r if UiSettings.s_touch_layout.is_empty() else r * float(TouchLayout.entry(b)[2])


## The half width a button takes on screen per unit of size factor (a chip is a plate 12 % wider than its disc).
static func _span(b: Dictionary) -> float:
	return base_r(b) * (1.12 if spot(b).get("chip", false) else 1.0)


## The largest size factor at which buttons `a` and `o`, whose centres are `d` base px apart, still leave SIZE_GAP between them: two discs by their radii, a chip (a plate) by its sides.
static func pair_room(a: Dictionary, o: Dictionary, d: Vector2) -> float:
	if not spot(a).get("chip", false) and not spot(o).get("chip", false):
		return (d.length() - SIZE_GAP) / (base_r(a) + base_r(o))
	return maxf((absf(d.x) - SIZE_GAP) / (_span(a) + _span(o)), (absf(d.y) - SIZE_GAP) / (base_r(a) + base_r(o)))


## For every row of BUTTONS: the largest factor at which its disc touches no neighbour it can share the screen with, the PAUSE button or the screen edge.
static func _room(vp: Vector2) -> Dictionary:
	var s := touch_scale(vp)
	var out := {}
	var pc := pause_at(vp)
	var top := UiUtil.insets_v(vp).x
	var bot := vp.y - UiUtil.insets_v(vp).y
	for i in BUTTONS.size():
		var a: Dictionary = BUTTONS[i]
		var ca := centre_at(a, vp)
		var k := minf(minf(ca.x, vp.x - ca.x) / maxf(_span(a) * s, 1.0), minf(ca.y - top, bot - ca.y) / maxf(base_r(a) * s, 1.0))
		k = minf(k, (ca.distance_to(pc) / s - PAUSE_R - SIZE_GAP) / _span(a))
		for j in BUTTONS.size():
			var o: Dictionary = BUTTONS[j]
			if i == j or exclusive(a, o):
				continue
			var d := (ca - centre_at(o, vp)) / s
			if d.length() < 1.0:
				continue                                  # two labels of one slot (USE / LEAVE at the door): never both on screen
			k = minf(k, pair_room(a, o, d))
		out[i] = k
	return out


func _insets() -> Vector2:
	return UiUtil.insets(_vp_size())


func _button_center(b: Dictionary) -> Vector2:
	return centre_at(b, _vp_size())


## Centre of button `b` on a screen of `vp` canvas px (a pure function of the table, the screen and the left-hand setting: the tests lay out other screens with it).
static func centre_at(b: Dictionary, vp: Vector2) -> Vector2:
	b = spot(b)
	var s := touch_scale(vp)
	var ins := UiUtil.insets(vp)
	var top: bool = b.get("top", false)
	var d := Vector2(float(b["dx"]), float(b["dy"]))
	if not W140C and b["action"] == &"snake_blast":
		d = OLD_BLAST_AT
	if UiSettings.s_left_hand and top and not b.get("side", &"") == &"left" and d.y >= LH_MORE_FROM:
		d.x += LH_MORE_SHIFT                              # what MORE opens steps clear of the chip rows, which LEFT HAND brings to this side
	if not UiSettings.s_touch_layout.is_empty():         # w137: the player's own layout (OPTIONS > CONTROLS > TOUCH > MOVE BUTTONS, scripts/ui/touch_layout.gd): an offset per slot
		var e := TouchLayout.entry(b)
		d += Vector2(float(e[0]), float(e[1]))
	var left: bool = b.get("side", &"") == &"left"
	if UiSettings.s_left_hand and not top:               # LEFT HAND swaps the two thumbs: the action cluster and the row above the stick. Wave 137: the TOP rows (WEAPON, MORE and what MORE opens) stay
		left = not left                                  # with PAUSE on the right: mirrored they stood on the minimap and the bars, which do not move (a tap on MORE opened the map)
	var x := ins.x + d.x * s if left else vp.x - ins.y - d.x * s
	if top:
		return Vector2(x, UiUtil.insets_v(vp).x + d.y * s)
	return Vector2(x, vp.y - UiUtil.insets_v(vp).y - d.y * s)


## A finger's travel `delta` (canvas px) as a change of button `b`'s offset (base px): the table counts dx from the edge the button hangs on and dy from the top or the bottom.
static func to_offset(b: Dictionary, delta: Vector2, vp: Vector2) -> Vector2:
	b = spot(b)
	var s := touch_scale(vp)
	var top: bool = b.get("top", false)
	var left: bool = b.get("side", &"") == &"left"
	if UiSettings.s_left_hand and not top:
		left = not left
	return Vector2(delta.x if left else -delta.x, delta.y if top else -delta.y) / s


## Wave 137: what is wrong with the layout on a screen of `vp`, one line per fault, [] when it is sound: two buttons that can be on screen together and touch at 100 %, a button
## on PAUSE, on the minimap, off the screen, or on `keep_out` (the middle of the picture: the MOVE BUTTONS editor passes it). The editor refuses a place that leaves a line here,
## and tests/test_w137_touch_layout.gd holds the table itself to it, in both hands.
static func layout_problems(vp: Vector2, keep_out := Rect2()) -> Array[String]:
	var out: Array[String] = []
	var s := touch_scale(vp)
	var pc := pause_at(vp)
	var mm := minimap_at(vp)
	var top := UiUtil.insets_v(vp).x
	var bot := vp.y - UiUtil.insets_v(vp).y
	var seen := {}
	for i in BUTTONS.size():
		var a: Dictionary = BUTTONS[i]
		var ka := offset_key(a)
		var ca := centre_at(a, vp)
		var half := Vector2(_span(a), base_r(a)) * s
		if not seen.has(ka):
			seen[ka] = true
			if ca.x - half.x < -0.5 or ca.x + half.x > vp.x + 0.5 or ca.y - half.y < top - 0.5 or ca.y + half.y > bot + 0.5:
				out.append("%s leaves the screen" % a["label"])
			if ca.distance_to(pc) < (base_r(a) + PAUSE_R + SIZE_GAP) * s:
				out.append("%s is on PAUSE" % a["label"])
			for box: Rect2 in [mm, keep_out]:
				if box == keep_out and not UiSettings.s_touch_layout.has(ka):
					continue                              # a prompt that stands in the middle by design (GRAB, TAKEDOWN) is not a fault: the middle is closed to buttons the player MOVES
				if box.has_area() and box.grow_individual(half.x, half.y, half.x, half.y).has_point(ca) \
						and Vector2(clampf(ca.x, box.position.x, box.end.x), clampf(ca.y, box.position.y, box.end.y)).distance_to(ca) < base_r(a) * s:
					out.append("%s is on %s" % [a["label"], "the minimap" if box == mm else "the middle of the screen"])
		for j in range(i + 1, BUTTONS.size()):
			var o: Dictionary = BUTTONS[j]
			if exclusive(a, o):
				continue
			if offset_key(o) == ka:
				continue                                  # two labels of one slot: they move together
			var d := (ca - centre_at(o, vp)) / s
			if pair_room(a, o, d) < 1.0:
				var line := "%s touches %s" % [a["label"], o["label"]]
				if not out.has(line):
					out.append(line)
	return out


## The key a button's own offset is stored under (OPTIONS > CONTROLS > TOUCH): the slot it stands in, so the labels that share a slot (JUMP / UP / BRAKE) move together.
static func offset_key(b: Dictionary) -> String:
	return TouchLayout.key_of(b)


func _pause_center() -> Vector2:
	return pause_at(_vp_size())


static func pause_at(vp: Vector2) -> Vector2:
	var s := touch_scale(vp)
	return Vector2(vp.x - UiUtil.insets(vp).y - 52.0 * s, 120.0 * s + UiUtil.insets_v(vp).x)     # the right edge under the heat stars: the faction / wanted plate used to sit on the old spot (director review)


## The rows of BUTTONS that can show in `mode` (ALL_MODES): what a layout check compares with each other.
static func buttons_of(mode: StringName) -> Array:
	var out: Array = []
	for b: Dictionary in BUTTONS:
		if (NEED_MODES.get(b["need"], ALL_MODES) as Array).has(mode):
			out.append(b)
	return out


static var release_like := false     ## tests: behave as an exported build does (no editor feature)


## True when a tap on the FPS box cycles the graphics tier: the editor / tool runs and the forced TEST MODE only. In a shipped build the box only reads.
static func perf_tap_cycles() -> bool:
	return not release_like and (TestMode.forced or OS.has_feature("editor"))


## The perf readout sits under the minimap and is only shown while playing or paused.
func perf_visible() -> bool:
	return perf_on and perf_shown and (Game.state == &"play" or Game.state == &"paused")


## Shows or hides the FPS readout (and with it the renderer's CPU / GPU frame timing, which costs a little).
func show_perf(on: bool) -> void:
	perf_shown = on
	if not on:
		errors_on = false
	var po := get_tree().get_first_node_in_group(&"perf_overlay") if is_inside_tree() else null
	if po != null:
		(po as PerfOverlay).set_measure(on)
	var par := get_parent()
	if par != null and par.has_method(&"perf_toggled"):
		par.call(&"perf_toggled", on)                       # w137: the HUD saves the choice (OPTIONS > GRAPHICS > FPS DISPLAY, or the long press)
	_perf_t = 0.0
	if _canvas != null:
		_canvas.queue_redraw()


## Wave 137: a low, wide strip between the minimap and the chip rows (it was 360 x 90: FLY's upper half was inside it, and a held FLY popped the readout, which then ate FLY).
func _perf_box() -> Rect2:
	var s := UiUtil.ui_scale(_vp_size())
	return Rect2(Vector2(16.0 * s + _insets().x, 166.0 * s + UiUtil.insets_v(_vp_size()).x), Vector2(600.0, 52.0) * s)


func _refresh_perf() -> void:
	var draws := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var tex_mb := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / 1048576
	_perf_text = "FPS %d  (avg %d  worst %d)   Draws %d   Tris %dk   Tex %d MB\nTier %s%s   hold here: the panel\n%s" % [
		roundi(Engine.get_frames_per_second()), roundi(_avg_fps), roundi(_min_fps), draws, prims / 1000, tex_mb, PerfOverlay.tier_label(), " - tap to change" if perf_tap_cycles() else "", PerfTimers.top_line()]


# ---------------------------------------------------------------------------------------------------------------------
# drawing
# ---------------------------------------------------------------------------------------------------------------------

## w149: in an aircraft UP and DOWN are ONE rocker (a single long plate with a notch in the middle), not two more discs. Both keep their own place, touch area and label. W149P_OLD=1: two discs.
static var rocker_on := OS.get_environment("W149P_OLD") != "1"
var rocker := Rect2()                  ## the plate drawn this frame (tests); empty when there is none


func _flying_craft() -> bool:
	return _driving() and _craft_class() in [&"heli", &"plane"]


## w150: the pictures of the move buttons (PowerCatalog icons).
const PIC := {&"teleport_now": &"teleport", &"snake": &"swing", &"snake_zip": &"zip", &"fly": &"fly", &"slam_now": &"slam", &"ability": &"wheel", &"jump": &"jump", &"snake_blast": &"blast"}


func _pic_of(b: Dictionary) -> StringName:
	if b["action"] == &"snake":
		match label_en(b):
			"CLIMB": return &"climb"
			"BOOST": return &"burst"
	if b["action"] == &"jump" and _flying():
		return &"superjump"
	return PIC[b["action"]]


func _rocker_rect() -> Rect2:
	if not rocker_on or not _flying_craft() or wheel.is_open:
		return Rect2()
	var up := {}
	var dn := {}
	for b: Dictionary in BUTTONS:
		if (b["action"] == &"jump" or b["action"] == &"crouch") and button_visible(b):
			if b["action"] == &"jump":
				up = b
			else:
				dn = b
	if up.is_empty() or dn.is_empty():
		return Rect2()
	var a := _button_center(up)
	var z := _button_center(dn)
	var r := maxf(draw_radius(up), draw_radius(dn))
	if absf(a.y - z.y) > r or absf(a.x - z.x) > r * 3.6:                  # the player moved one of the two elsewhere (OPTIONS > TOUCH): two discs again
		return Rect2()
	return Rect2(Vector2(minf(a.x, z.x) - r, (a.y + z.y) * 0.5 - r), Vector2(absf(a.x - z.x) + r * 2.0, r * 2.0))


func _draw_ui() -> void:
	var t0 := PerfTimers.start()
	_draw_ui_body()
	PerfTimers.stop(PerfTimers.TOUCH, t0)


func _draw_ui_body() -> void:
	var c := _canvas
	var size := _vp_size()
	var s := _scale()
	var font := UiUtil.font()
	if perf_visible():
		var box := _perf_box()
		c.draw_rect(box, Color(0, 0.03, 0.05, 0.6))
		c.draw_multiline_string(font, box.position + Vector2(8, 15) * s, _perf_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(13 * s), -1, Color(0.85, 1, 0.9, 0.95))
	if perf_visible() and errors_on:
		_draw_errors(c, font, s)
		_draw_report(c, font, s)
	if not controls_on or Game.state != &"play":
		return
	ScopeView.draw_mask(c, Game.player, size, s)             # wave 114 critic: the scope's surround is drawn UNDER the buttons (this canvas is below the HUD's): FIRE and RELOAD stay bright through the lens
	# move stick: a hint ring while idle, base and thumb while a finger is down
	if _stick_id == -1:
		c.draw_arc(Vector2(size.x - 190 * s - _insets().y if UiSettings.s_left_hand else 190 * s + _insets().x, size.y - 170 * s - UiUtil.insets_v(size).y), STICK_RADIUS * s, 0.0, TAU, 48, Color(1, 1, 1, 0.16), 2.0 * s, false)
	else:
		c.draw_circle(_stick_origin, STICK_RADIUS * s, Color(1, 1, 1, 0.07))
		c.draw_arc(_stick_origin, STICK_RADIUS * s, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 2.0 * s, false)
		c.draw_circle(_stick_pos.limit_length(1e5), 38.0 * s, Color(0.5, 0.95, 1, 0.5))
	var labels: Array = []   # text is drawn after all shapes: glyph and plain draws alternating would break canvas batching
	var chips: Array = []    # wave 119: the edge chips (CROUCH, RELOAD, FLY, ABILITY): one StyleBoxFlat each
	var sprites: Array = []  # every button is ONE sprite (dark disc + bright rim): draw_circle + draw_arc per button cost two draw calls each, sprites of one texture batch
	var arcs: Array = []
	var hinted := hint_action()            # wave 137: the button the hint on screen names (ringed below)
	var glows: Array = []
	var pics: Array = []                   # w150: [icon, centre, half side, colour]
	var door_from := -1                    # w140: the rows of `labels` that are the on-foot door button's (ENTER / HIJACK ...)
	var door_to := -1
	var down: Array = []
	for b: Dictionary in _held.values():
		down.append(b["action"])
	rocker = _rocker_rect()
	if rocker.has_area():
		sprites.append([rocker, Color(UiUtil.CYAN, 0.85)])              # the discs' own sprite stretched to a long oval: the same batch, no draw call more
		var notch := Vector2(9.0 * s, rocker.size.y * 0.7)
		sprites.append([Rect2(rocker.get_center() - notch * 0.5, notch), Color(UiUtil.CYAN, 0.85)])
	for b: Dictionary in BUTTONS:
		if not button_visible(b) or wheel.is_open:                 # an open wheel is the only thing on the thumb side: no button shows under or beside it
			continue
		var centre := _button_center(b)
		var r := draw_radius(b)
		var on: bool = down.has(b["action"]) or (aim_latched and b["need"] in AIM_TOGGLE)
		var tint := UiUtil.CYAN
		var dim := 1.0
		if b["action"] == &"more":
			tint = UiUtil.AMBER if more_open else UiUtil.CYAN
		if b["action"] == &"ability":
			tint = UiUtil.AMBER if (wheel.is_open and wheel.kind == &"ability") else UiUtil.CYAN
		if b["action"] == &"teleport_now":
			tint = UiUtil.MAGENTA
			var tpl := Game.player as Player
			if tpl != null and tpl.energy < HeroPower.cost(QuickBlink.COST):
				dim = 0.45
		if aim_latched and b["need"] in AIM_TOGGLE:
			tint = UiUtil.AMBER                                     # AIM is latched: the chip stays lit until it is tapped again
		if (b["action"] == &"snake" or b["action"] == &"fly") and Game.player.get("snake") != null:
			var sn := Game.player.get("snake") as SnakeTraversal
			if sn.mode != SnakeTraversal.Mode.NONE:
				tint = UiUtil.AMBER                                 # a snake state is running
			if b["action"] == &"snake":
				var ef := sn.energy_fraction()
				if ef < 0.995:
					arcs.append([centre, r + 4.0 * s, -PI * 0.5 + TAU * ef, Color(UiUtil.MAGENTA if ef < 0.2 else tint, 0.9)])         # the snake energy is the ring around the button
		if b["action"] == &"gadget" and Game.player.get("gadgets") is Gadgets and Gear.gadget != &"":
			var gfr := (Game.player.get("gadgets") as Gadgets).ready_frac(Gear.gadget)
			if gfr < 0.999:
				dim = 0.6
				arcs.append([centre, r + 4.0 * s, -PI * 0.5 + TAU * gfr, Color(tint, 0.9)])       # w137-combat: the GADGET cooldown sweep
		if b["action"] == &"snake_blast":
			SnakeBlasts.button_arcs(arcs, centre, r, s, sprites if W140C else null)               # wave 119 (w119-blasts): the species colour and the recharge arc (w140: the full ring is a sprite row, no draw call)
			var sbx := SnakeBlasts.instance
			if SnakeSpecies.live() and is_instance_valid(sbx):              # w149: what a flick does (left: every type, right: a web), small, under the disc: rows of the one label list
				labels.append([centre + Vector2(-r * 1.8, r + 13.0 * s), "< " + Tr.t("TYPE") + "   " + Tr.t("WEB") + " >", r * 3.6, 0.75, 13])
			if is_instance_valid(sbx) and sbx.pop_t > 0.0:           # w139-snakes: the species a swipe picked pops above the thumb (a row of the one label list: no draw call more)
				labels.append([centre + Vector2(-r * 1.8, -r - 10.0 * s), String((SnakeBlasts.row(sbx.species) as Dictionary)["name"]), r * 3.6, clampf(sbx.pop_t / 0.3, 0.0, 1.0), int(b["fs"])])
		if b.get("need", &"") == &"nitro":
			var nv := Game.player.get("vehicle") as Vehicle if is_instance_valid(Game.player) else null
			if nv != null:
				var nf := clampf(nv.nitro, 0.0, 1.0)                  # w137 #3: the nitro tank is the ring round the button (amber while it burns, dim below the minimum to start)
				if nv.boosting:
					tint = UiUtil.AMBER
				elif nf < VehicleSpecs.NITRO_MIN:
					dim = 0.5
				arcs.append([centre, r + 4.0 * s, -PI * 0.5 + TAU * maxf(nf, 0.002), Color(UiUtil.AMBER if nv.boosting else tint, 0.95)])
		if _craft_class() == &"tank" and (b["action"] == &"fire" or b["action"] == &"aim" or b["action"] == &"flare"):
			TankArms.button_arcs(b, arcs, centre, r, s, Game.player.get("vehicle") as Vehicle)       # w127-arms: the reload rings (main gun, the arm, smoke)
		if b.has("verb"):
			var vs := ((Game.player.get("qverbs") as QuantumVerbs).ui_state(b["verb"]) as Dictionary) if Game.player.get("qverbs") != null else {"active": false, "ready": true, "cd": 0.0}
			if vs["active"]:
				tint = UiUtil.AMBER
			elif not vs["ready"]:
				dim = 0.45
			if float(vs["cd"]) > 0.0:
				arcs.append([centre, r + 4.0 * s, -PI * 0.5 + TAU * float(vs["cd"]), Color(tint, 0.9)])
		if b.has("ability"):
			var st := UiUtil.ability_state(Game.player, UiUtil.ABILITIES[int(b["ability"])])
			if st["active"]:
				tint = UiUtil.AMBER
			elif not st["ready"]:
				dim = 0.45
			if float(st["cd"]) > 0.0:
				arcs.append([centre, r + 4.0 * s, -PI * 0.5 + TAU * float(st["cd"]), Color(tint, 0.9)])
		if b["action"] == &"companion_hold" and Companion.current != null and Companion.current.mode == Companion.Mode.HOLD:
			tint = UiUtil.AMBER
			on = true
		elif b["action"] == &"companion_attack" and Companion.current != null and Companion.current.mode == Companion.Mode.ATTACK:
			tint = UiUtil.AMBER
			on = true
		if on:
			glows.append([Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), Color(tint, 0.35)])
		if b["action"] == hinted:                       # wave 137: the button the hint on screen names has a slow amber ring (the hint says its label)
			arcs.append([centre, r + (7.0 + 3.0 * sin(float(Time.get_ticks_msec()) * 0.006)) * s, -PI * 0.5 + TAU, Color(UiUtil.AMBER, 0.95)])
		if rocker.has_area() and (b["action"] == &"jump" or b["action"] == &"crouch"):
			pass                                        # w149: the two halves of the rocker
		elif spot(b).get("chip", false):                        # wave 119: a small edge chip (rounded plate), not a round action button
			chips.append([Rect2(centre - Vector2(r * 1.12, r), Vector2(r * 2.24, r * 2.0)), Color(tint, (1.0 if on else 0.8) * dim), on])
		else:
			sprites.append([Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), Color(tint, (1.0 if on else 0.85) * dim)])
		var fs := _label_size(b, font, r, s)
		var drop := 0.0                                   # w150: the word moves down under its picture
		if simple() and PIC.has(b["action"]) and not (b["action"] == &"snake" and _label_of(b).begins_with("NO")) and not spot(b).get("chip", false):
			var big: bool = b["need"] == &"tp"
			var pr2 := r * (0.5 if big else 0.44)
			pics.append([_pic_of(b), centre - Vector2(0.0, r * (0.24 if big else 0.26)), pr2, Color(tint.lerp(Color.WHITE, 0.7), dim)])
			drop = r * 0.5
			fs = 18 if big else 16
			for word: String in _label_of(b).split(" "):
				fs = mini(fs, int(UiUtil.fit_size(font, word, r * 1.7, int(float(fs) * s)) / s))
			labels.append([centre + Vector2(-r, drop + float(fs) * 0.36 * s), _label_of(b), r * 2.0, dim, fs])
			continue
		var is_door: bool = b["need"] == &"vehicle" and not _driving() and not _flying()
		if is_door:
			door_from = labels.size()
		if b["action"] == &"swap":                      # WEAPON: the weapon's silhouette over the ammo count (no separate ammo plate)
			_weapon_face(c, font, centre, r, s, labels)
			continue
		var lb := _label_of(b)
		if two_lines(lb):
			labels.append([centre + Vector2(-r, float(fs) * -0.2 * s), lb.get_slice(" ", 0), r * 2.0, dim, fs])
			labels.append([centre + Vector2(-r, float(fs) * 0.86 * s), lb.get_slice(" ", 1), r * 2.0, dim, fs])
			if is_door:
				door_to = labels.size()
			continue
		labels.append([centre + Vector2(-r, float(fs) * 0.36 * s), lb, r * 2.0, dim, fs])
		if is_door:
			door_to = labels.size()
	if W140C and door_from >= 0:                    # w140: ENTER / HIJACK stands beside BLAST now, and its label size (24) was a glyph atlas and a draw call of its own on foot:
		var used := {}                              # it takes the nearest size another label of this frame already has (at most DOOR_SNAP smaller: 24 -> 22, the size of BLAST and LEAVE)
		for i in labels.size():
			if i < door_from or i >= door_to:
				used[int((labels[i] as Array)[4])] = true
		for i in range(door_from, door_to):
			var l: Array = labels[i]
			var best := -1
			for u: int in used.keys():
				if u <= int(l[4]) and u >= int(l[4]) - DOOR_SNAP and u > best:
					best = u
			if best > 0 and best != int(l[4]):
				l[4] = best
	for g: Array in glows:
		c.draw_texture_rect(UiUtil.sprite(&"disc"), g[0], false, g[1])
	SnakeFx.hud_cues(self, s, sprites, labels)                 # w117-rope: the ZIP anchor marker, NO ANCHOR, the flight energy warning (rows of the two lists drawn below: no draw call more)
	for sp: Array in sprites:
		c.draw_texture_rect(UiUtil.sprite(&"button"), sp[0], false, sp[1])
	if simple() and PowerCatalog.atlas() != null:       # w150: a picture over the word on the buttons of the moves (one texture: one draw call for all)
		for bi: Array in pics:
			PowerCatalog.draw_icon(c, bi[0], bi[1], bi[2], bi[3])
	var plate := chip_sprite()                       # wave 137: the chips are ONE sprite too (a StyleBoxFlat was a draw call per chip; AIM and TELEPORT would have added two to every frame on foot)
	for ch: Array in chips:
		c.draw_texture_rect(plate, ch[0], false, ch[1])
	for a: Array in arcs:
		c.draw_arc(a[0], a[1], -PI * 0.5, a[2], 32, a[3], 3.0 * s, false)
	var sizes := {}
	for l: Array in labels:
		sizes[l[4]] = true
	draw_stats = {"arcs": arcs.size(), "sizes": sizes.keys(), "sprites": sprites.size(), "labels": labels.size()}
	for fsz: int in sizes.keys():                       # shadows, then text, one size at a time (glyph atlases are per size)
		for l: Array in labels:
			if l[4] == fsz:
				c.draw_string(font, (l[0] as Vector2) + Vector2(1.5, 1.5) * s, l[1], HORIZONTAL_ALIGNMENT_CENTER, l[2], int(float(fsz) * s), Color(0, 0, 0, 0.8 * float(l[3])))
		for l: Array in labels:
			if l[4] == fsz:
				c.draw_string(font, l[0], l[1], HORIZONTAL_ALIGNMENT_CENTER, l[2], int(float(fsz) * s), Color(1, 1, 1, 0.97 * float(l[3])))
	if wheel.is_open:
		_draw_wheel(c, font, s)
	# pause
	var pc := _pause_center()
	var pr := PAUSE_R * s
	c.draw_arc(pc, pr, 0.0, TAU, 28, Color(1, 1, 1, 0.45), 2.0 * s, false)
	c.draw_rect(Rect2(pc + Vector2(-8, -10) * s, Vector2(5, 20) * s), Color(1, 1, 1, 0.8))
	c.draw_rect(Rect2(pc + Vector2(3, -10) * s, Vector2(5, 20) * s), Color(1, 1, 1, 0.8))


func _report_rect() -> Rect2:
	var box := _perf_box()
	var s := _scale()
	var top := box.end.y + 6.0 * s + (ERROR_ROWS * 15.0 + 22.0) * s + 6.0 * s
	return Rect2(Vector2(box.position.x, top), Vector2(minf(_vp_size().x - box.position.x - 12.0 * s, 620.0 * s), 150.0 * s))


func _copy_rect() -> Rect2:
	var r := _report_rect()
	var s := _scale()
	return Rect2(r.position + Vector2(r.size.x - 204.0 * s, 4.0 * s), Vector2(200.0, 64.0) * s)      # a 64 px touch target


## Debug panel part two: the live device report (same text the COPY REPORT button sends) and the button.
func _draw_report(c: Control, font: Font, s: float) -> void:
	var po := get_tree().get_first_node_in_group(&"perf_overlay")
	if po == null:
		return
	var r := _report_rect()
	c.draw_rect(r, Color(0.0, 0.04, 0.06, 0.7))
	c.draw_rect(r, Color(0.4, 0.9, 1.0, 0.6), false, 1.0 * s)
	var cr := _copy_rect()
	c.draw_rect(cr, Color(0.1, 0.35, 0.45, 0.9))
	c.draw_string(font, cr.position + Vector2(12, 42) * s, Tr.t("COPIED" if _copied_t > 0.0 else "SEND REPORT"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(18.0 * s), Color(1, 1, 1, 0.95))
	var lines := (po as PerfOverlay).report().split("\n")
	for i in range(1, mini(lines.size(), 9)):
		c.draw_string(font, r.position + Vector2(6.0, 14.0 + (i - 1) * 16.0 + (30.0 if i > 5 else 0.0)) * s, lines[i], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12.0 * s, int(10.0 * s), Color(0.85, 1, 0.95, 0.95))


## The on-device error log (Dev.errors, also in user://last_errors.txt): the newest lines, small, under the perf readout.
func _draw_errors(c: Control, font: Font, s: float) -> void:
	var lines: PackedStringArray = Dev.error_lines()
	var box := _perf_box()
	var vp := _vp_size()
	var rect := Rect2(Vector2(box.position.x, box.end.y + 6.0 * s), Vector2(minf(vp.x - box.position.x - 12.0 * s, 620.0 * s), (ERROR_ROWS * 15.0 + 22.0) * s))
	c.draw_rect(rect, Color(0.05, 0.0, 0.0, 0.62))
	c.draw_rect(rect, Color(1.0, 0.35, 0.3, 0.6), false, 1.0 * s)
	var head := "ERRORS %d  (hold the FPS line to hide, file: last_errors.txt)" % Dev.errors.total
	c.draw_string(font, rect.position + Vector2(6.0, 14.0) * s, head, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 12.0 * s, int(11.0 * s), Color(1.0, 0.7, 0.6, 0.95))
	if lines.is_empty():
		c.draw_string(font, rect.position + Vector2(6.0, 32.0) * s, "no errors", HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(11.0 * s), Color(0.6, 1.0, 0.7, 0.9))
		return
	var first := maxi(0, lines.size() - ERROR_ROWS)
	for i in range(first, lines.size()):
		c.draw_string(font, rect.position + Vector2(6.0, 30.0 + (i - first) * 15.0) * s, lines[i], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 12.0 * s, int(10.0 * s), Color(1, 0.92, 0.88, 0.92))
