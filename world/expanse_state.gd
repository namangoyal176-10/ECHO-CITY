extends RefCounted

const MAP=preload("res://world/expanse_layout.gd")
const INVALID_POINT:=Vector2.INF
var visited:Dictionary={}
var encounters:Dictionary={}
var fields:Dictionary={}
var chunk_meters:=64.
var hubs:Dictionary={}
var checkpoint:=&""
var waypoint:=INVALID_POINT

func restore(config:ConfigFile) -> void:
	var stored:Variant=config.get_value("Expanse","Visits",{})
	visited=stored if stored is Dictionary else {}
	stored=config.get_value("Expanse","Encounters",{})
	encounters=stored if stored is Dictionary else {}
	stored=config.get_value("Expanse","Fields",{})
	fields=stored if stored is Dictionary else {}
	chunk_meters=clampf(float(config.get_value("Expanse","ChunkMeters",64.)),32.,128.)
	stored=config.get_value("Expanse","Hubs",{})
	hubs=stored if stored is Dictionary else {}
	checkpoint=StringName(config.get_value("Expanse","Checkpoint",""))
	if not MAP.HUBS.has(checkpoint): checkpoint=&""
	stored=config.get_value("Expanse","Waypoint",INVALID_POINT)
	waypoint=stored if stored is Vector2 else INVALID_POINT

func record(config:ConfigFile)->void:
	config.set_value("Expanse","Visits",visited)
	config.set_value("Expanse","Encounters",encounters)
	config.set_value("Expanse","Fields",fields)
	config.set_value("Expanse","ChunkMeters",chunk_meters)
	config.set_value("Expanse","Hubs",hubs)
	config.set_value("Expanse","Checkpoint",str(checkpoint))
	config.set_value("Expanse","Waypoint",waypoint)

func hub_at(at:Vector3)->StringName:
	for key in MAP.HUBS:
		if at.distance_to(MAP.HUBS[key].door)<28.: return key
	return &""

func prompt(at:Vector3)->String:
	var key:=hub_at(at)
	if key==&"": return ""
	var hub:Dictionary=MAP.HUBS[key]
	var phase:=int(hubs.get(key,0))
	if at.distance_to(hub.checkpoint+Vector3.UP*.60)<1.55: return "Activate checkpoint and restore integrity"
	if phase==0 and at.distance_to(hub.terminal)<1.44: return "Read local dispatch and release the reserve room"
	if phase==1 and at.distance_to(hub.reward)<1.42: return "Recover reserve equipment"
	return ""

func use(at:Vector3)->StringName:
	if prompt(at).is_empty(): return &""
	var key:=hub_at(at)
	if at.distance_to(MAP.HUBS[key].checkpoint+Vector3.UP*.60)<1.55:
		checkpoint=key
		return &"checkpoint"
	var phase:=int(hubs.get(key,0))+1
	hubs[key]=phase
	return &"entry" if phase==1 else &"reward"
