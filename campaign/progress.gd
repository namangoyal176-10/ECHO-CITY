extends RefCounted

const CATALOG = preload("res://campaign/catalog.gd")
const SAVE = preload("res://save/phase_one_save.gd")
const INDEX := "user://campaign-profiles.cfg"
const SECTION := "Campaign"
const RANKS := ["Recruit", "Runner", "Field Agent", "Vanguard", "Pathfinder", "City Warden"]
const THRESHOLDS := [0, 200, 550, 1000, 2200, 3800]

var data: ConfigFile
var completed := 0
var xp := 0
var salvage := 0
var suit_tier := 0
var pulse_tier := 0
var calibrated_weapons := 0
var nova_active:=false
var nova_xp:=0
var finish := false
var equipped_finish := false
var equipped_amber := false
var tutorial := 0
var tutorial_checks := 0
var routing := 0
var rescue := 0
var legacy_access := false
var collected := {}

func load_from(config: ConfigFile, legacy_profile := false) -> void:
	data = config
	if not data.has_section(SECTION):
		legacy_access = legacy_profile and (data.has_section("Progress") or data.has_section("City") or data.has_section("Vehicles") or data.has_section("Exploration"))
		if legacy_access:
			var relay := int(data.get_value("Progress","DeadChannel",4 if data.get_value("Progress","DeadChannelComplete",false) else 0))
			var blackout := int(data.get_value("Progress","Blackout",0))
			var preexisting := 0
			if relay > 0 or blackout > 0 or data.get_value("Exploration","UplinkCheckpoint",false): preexisting = 1
			if relay >= 4 or blackout > 0: preexisting = 2
			if blackout >= 4: preexisting = 3
			if preexisting >= 3 and int(data.get_value("City","Market",0)) >= 3: preexisting = 4
			if preexisting >= 4 and int(data.get_value("City","Shelter",0)) >= 3: preexisting = 5
			for id in range(1,preexisting + 1): award(id)
		return
	completed = clampi(int(data.get_value(SECTION,"Completed",0)),0,CATALOG.PLAYABLE)
	xp = maxi(0,int(data.get_value(SECTION,"XP",0)))
	salvage = maxi(0,int(data.get_value(SECTION,"Salvage",0)))
	suit_tier = clampi(int(data.get_value(SECTION,"Suit",0)),0,3)
	pulse_tier = clampi(int(data.get_value(SECTION,"PulseTier",0)),0,2)
	calibrated_weapons = int(data.get_value(SECTION,"CalibratedWeapons",0)) & 7
	nova_xp=maxi(0,int(data.get_value(SECTION,"NovaXP",0)))
	finish = bool(data.get_value(SECTION,"Finish",false))
	equipped_finish = finish and bool(data.get_value(SECTION,"EquippedFinish",false))
	equipped_amber = completed>=10 and bool(data.get_value(SECTION,"EquippedAmber",false))
	tutorial = clampi(int(data.get_value(SECTION,"Tutorial",0)),0,2)
	tutorial_checks = int(data.get_value(SECTION,"TutorialChecks",5 if tutorial==2 else 1 if tutorial==1 else 0)) & 63
	routing = clampi(int(data.get_value(SECTION,"Routing",0)),0,3)
	rescue = clampi(int(data.get_value(SECTION,"Rescue",0)),0,2)
	legacy_access = bool(data.get_value(SECTION,"OriginalVehicleAccess",false))
	var found: Variant = data.get_value(SECTION,"Collected",{})
	collected = found if found is Dictionary else {}

func store() -> void:
	var values := {"Completed":completed,"XP":xp,"Salvage":salvage,"Suit":suit_tier,
		"PulseTier":pulse_tier,"CalibratedWeapons":calibrated_weapons,"NovaXP":nova_xp,
		"Finish":finish,"EquippedFinish":equipped_finish,"EquippedAmber":equipped_amber,"Tutorial":tutorial,"TutorialChecks":tutorial_checks,"Routing":routing,
		"Rescue":rescue,"OriginalVehicleAccess":legacy_access,"Collected":collected}
	for key: String in values: data.set_value(SECTION,key,values[key])

func available(id: int) -> bool:
	return id >= 1 and id <= CATALOG.PLAYABLE and id <= completed + 1

func award(id: int) -> bool:
	if not available(id) or id <= completed: return false
	var item := CATALOG.level(id)
	completed = id
	xp += int(item.xp)
	salvage += int(item.salvage)
	if id == 5:
		suit_tier = maxi(suit_tier,1)
		finish = true
	if id == 10: suit_tier = 3
	store()
	return true

func collect(key:StringName,experience:=20,recovered_salvage:=1) -> bool:
	if key.is_empty() or collected.has(key): return false
	collected[key] = true
	salvage += recovered_salvage
	xp += experience
	if nova_active: nova_xp+=experience
	store()
	return true

func rank() -> String:
	for i in range(THRESHOLDS.size()-1,-1,-1):
		if xp >= THRESHOLDS[i]: return RANKS[i]
	return RANKS[0]

func player_level() -> int:
	return floori(xp / 200.0) + 1

func pulse_upgrade_cost() -> int:
	return 2 + pulse_tier

func upgrade_pulse() -> bool:
	var cost := pulse_upgrade_cost()
	if completed < 2 or pulse_tier >= 2 or salvage < cost: return false
	pulse_tier += 1
	salvage -= cost
	store()
	return true

func calibrate_weapon(slot:int,requires_campaign:=true) -> bool:
	if slot < 0 or slot >= 3: return false
	if requires_campaign and completed < 3 and int(data.get_value("Progress","Blackout",0)) < 1: return false
	var flag := 1 << slot
	if salvage < 3 or calibrated_weapons & flag: return false
	calibrated_weapons |= flag
	salvage -= 3
	store()
	return true

func maximum_integrity() -> int:
	return [100,120,140,160][suit_tier]

func upgrade() -> bool:
	if suit_tier >= 2 or salvage < 4: return false
	suit_tier += 1
	salvage -= 4
	store()
	return true

func vehicle_available(id: StringName) -> bool:
	return legacy_access or completed >= (3 if id == &"bike" else 4)

static func profile_paths() -> PackedStringArray:
	var paths := PackedStringArray([SAVE.PATH])
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with("campaign-run-") and file.ends_with(".cfg"):
			paths.append("user://"+file)
	return paths

static func active_profile() -> String:
	var path := str(SAVE.new().read(INDEX).get_value("Profiles","Active",SAVE.PATH))
	return path if path in profile_paths() else SAVE.PATH

static func select_profile(path: String) -> bool:
	if path not in profile_paths(): return false
	var index := ConfigFile.new()
	index.set_value("Profiles","Active",path)
	return SAVE.new().write(index,INDEX)==OK

static func new_profile(settings: ConfigFile) -> String:
	var base := "user://campaign-run-"+Time.get_datetime_string_from_system().replace(":","-")
	var path := base+".cfg"
	var suffix := 1
	while FileAccess.file_exists(path):
		path = "%s-%d.cfg" % [base,suffix]
		suffix += 1
	var clean := ConfigFile.new()
	for section in ["Audio","Player"]:
		if settings.has_section(section):
			for key in settings.get_section_keys(section): clean.set_value(section,key,settings.get_value(section,key))
	clean.set_value("Profile","Name","Run · "+Time.get_datetime_string_from_system().replace("T"," "))
	if SAVE.new().write(clean,path)!=OK or not select_profile(path): return ""
	return path
