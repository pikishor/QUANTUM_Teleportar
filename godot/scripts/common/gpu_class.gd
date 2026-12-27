class_name GpuClass
extends RefCounted
## Which graphics tier a touchscreen STARTS on while GRAPHICS is AUTO (w149, the owner's order: "strong phones should start on High automatically"; before, every phone started on
## LOW). Read from the graphics chip's name and the phone's memory. Tier index as in Game.tier_index(): 0 LOW+, 1 LOW, 2 MED, 3 HIGH.
##   * A tier the player picked always wins, and the governor (AutoQuality) still steps down when the frame rate does not hold: this is only the first guess.
##   * A chip that is not in the lists starts on LOW, as before: the guess is never above what the name proves.
##   * The lists are from the chips' public classes, not from runs on those phones.
## W149G_OLD=1: the old rule.

const HIGH_RAM_MB := 5200.0            ## a "6 GB" phone reports about 5400 to 5800 MB: the system keeps the rest
const MED_RAM_MB := 3300.0             ## a "4 GB" phone reports about 3500 to 3800 MB

static var old := OS.get_environment("W149G_OLD") == "1"
static var adapter_override := ""      ## tests: the chip's name
static var ram_override := -1.0        ## tests: MB


static func adapter() -> String:
	return adapter_override if adapter_override != "" else RenderingServer.get_video_adapter_name()


## Physical memory in MB, 0 = the system does not say (then memory limits nothing).
static func ram_mb() -> float:
	if ram_override >= 0.0:
		return ram_override
	return maxf(float(OS.get_memory_info().get("physical", -1)), 0.0) / 1048576.0


## The tier index this phone starts on.
static func start_index() -> int:
	if old:
		return LowPlus.device_default(adapter())
	return index_for(adapter(), ram_mb(), RenderingServer.get_current_rendering_method() == "gl_compatibility")


static func index_for(chip: String, ram := 0.0, compat := false) -> int:
	var i := chip_index(chip)
	if compat:                                          # the fallback renderer draws every light again: LOW at most
		i = mini(i, 1)
	if chip.to_lower().contains("apple"):             # iPhones hold more in less memory (an iPhone 13 has 4 GB): the limits below are for Android
		return i
	if ram > 0.0 and ram < MED_RAM_MB:
		i = mini(i, 1)
	elif ram > 0.0 and ram < HIGH_RAM_MB:
		i = mini(i, 2)
	return i


## By the name alone.
static func chip_index(chip: String) -> int:
	var a := chip.to_lower()
	var base := LowPlus.device_default(a)
	if base == 0:
		return 0
	if a.contains("adreno"):
		var n := _number_after(a, "adreno")             # "Adreno (TM) 740"
		if n >= 1000:
			return 1
		if n >= 820 or (n >= 730 and n < 800):
			return 3
		if n >= 800 or (n >= 720 and n < 730) or (n >= 640 and n < 700):
			return 2
		return 1
	if a.contains("immortalis") or a.contains("mali-g1-ultra") or a.contains("mali-g1-premium"):
		return 3
	if a.contains("mali-g"):
		var g := _number_after(a, "mali-g")
		if g in [710, 715, 720, 725, 925]:
			return 3
		if g in [76, 77, 78, 610, 615, 620, 625]:
			return 2
		return 1
	if a.contains("xclipse"):
		var x := _number_after(a, "xclipse")
		return 3 if x >= 920 else (2 if x >= 530 else 1)
	if a.contains("apple m"):
		return 3
	if a.contains("apple a"):                           # "Apple A17 GPU", "Apple A15"
		var p := _number_after(a, "apple a")
		return 3 if p >= 15 else (2 if p >= 12 else 1)
	return base


## The first whole number after `key`, 0 when there is none.
static func _number_after(s: String, key: String) -> int:
	var i := s.find(key)
	if i < 0:
		return 0
	i += key.length()
	while i < s.length() and not s[i].is_valid_int():
		i += 1
	var d := ""
	while i < s.length() and s[i].is_valid_int():
		d += s[i]
		i += 1
	return d.to_int()
