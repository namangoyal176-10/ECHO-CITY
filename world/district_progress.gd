extends RefCounted

const MAP=preload("res://world/city_layout.gd")
const CHECKPOINTS := {&"relay":Vector3(0,.05,5.6),&"market":MAP.MARKET_CHECKPOINT,&"residential":MAP.HOME_CHECKPOINT}
var market:=0
var home:=0
var checkpoint:=&"relay"
var discovered:=1
var cleared:=0
var tech:=0

func load_progress(config:ConfigFile) -> void:
	market=clampi(int(config.get_value("City","Market",0)),0,3)
	home=clampi(int(config.get_value("City","Shelter",0)),0,3)
	discovered=int(config.get_value("City","Discovered",1)) & 7
	cleared=int(config.get_value("City","Cleared",0)) & 3
	tech=clampi(int(config.get_value("City","Tech",0)),0,2)
	var stored:=StringName(config.get_value("City","Checkpoint","relay"))
	checkpoint=stored if CHECKPOINTS.has(stored) else &"relay"

func store(config:ConfigFile) -> void:
	config.set_value("City","Market",market)
	config.set_value("City","Shelter",home)
	config.set_value("City","Discovered",discovered)
	config.set_value("City","Cleared",cleared)
	config.set_value("City","Tech",tech)
	config.set_value("City","Checkpoint",str(checkpoint))

func bit(zone:StringName) -> int:
	match zone:
		&"relay": return 1
		&"market": return 2
		&"residential": return 4
	return 0

func discover(zone:StringName) -> bool:
	var previous:=discovered
	discovered|=bit(zone)
	return previous!=discovered

func destinations(zone:StringName) -> Vector3:
	if zone==&"market":
		return [MAP.MARKET_FUSE,MAP.MARKET_PANEL,MAP.MARKET_DATA,MAP.MARKET_CHECKPOINT][market]
	if zone==&"residential":
		return [MAP.HOME_ACCESS,MAP.HOME_HATCH,MAP.HOME_STASH,MAP.HOME_CHECKPOINT][home]
	return Vector3.ZERO

func objective(zone:StringName) -> String:
	if zone==&"market":
		return ["Last Dispatch · Find the backup fuse in Dispatch Depot.",
			"Last Dispatch · Restore power at the maintenance panel.",
			"Last Dispatch · Recover the NEXUS archive from the upper walkway.",
			"Last Dispatch complete · The Market Station remains a safe checkpoint."][market]
	if zone==&"residential":
		return ["Shelter Signal · Search the Lantern Apartment for an access key.",
			"Shelter Signal · Use the key at the community shelter stair.",
			"Shelter Signal · Descend and recover the community reserve.",
			"Shelter Signal complete · Lantern Station remains a safe checkpoint."][home]
	return ""

func prompt(zone:StringName, at:Vector3) -> String:
	if zone==&"relay": return ""
	if at.distance_to(CHECKPOINTS[zone]+Vector3.UP*.60)<1.28: return "Activate checkpoint / recover integrity"
	if (zone==&"market" and market>=3) or (zone==&"residential" and home>=3): return ""
	if at.distance_to(destinations(zone))>1.28: return ""
	if zone==&"market": return ["Take backup fuse","Restore depot power","Recover NEXUS archive"][market]
	return ["Read resident log and take key","Unlock community shelter","Recover supplies and upgrade part"][home]

func use(zone:StringName, at:Vector3) -> StringName:
	if prompt(zone,at).is_empty(): return &""
	if at.distance_to(CHECKPOINTS[zone]+Vector3.UP*.60)<1.28:
		checkpoint=zone
		return &"checkpoint"
	if zone==&"market":
		market+=1
		if market<3: return &"advance"
	else:
		home+=1
		if home<3: return &"advance"
	tech=mini(2,tech+1)
	return &"reward"
