extends RefCounted

const LANDMARKS=preload("res://world/showcase_dressing.gd")
const LOCATIONS:=[LANDMARKS.RELAY_LOG,LANDMARKS.MARKET_LOG,LANDMARKS.COURT_LOG]
const TEXT:=[
	"Signal Trace · Read the field armory's emergency patch bay.",
	"Signal Trace · Check the Noctiluca public repeater in Meridian Market.",
	"Signal Trace · Take the service stairs to the Lantern Court rooftop uplink.",
	"Signal Trace complete · Two emergency field cells secured."
]
const NOTES:=[
	"Patch log: Meridian redirected civilian traffic after NEXUS cut the main line.",
	"Noctiluca recorded a second broadcast from the Lantern Court roof.",
	"Lantern residents kept the shelters powered after the corporate relay went dark."
]
var stage:=0
var cells:=0
var tracked:=false

func restore(config:ConfigFile) -> void:
	stage=clampi(int(config.get_value("SignalTrace","Stage",0)),0,3)
	cells=clampi(int(config.get_value("SignalTrace","FieldCells",0)),0,2)
	tracked=bool(config.get_value("SignalTrace","Tracked",false))

func record(config:ConfigFile) -> void:
	config.set_value("SignalTrace","Stage",stage)
	config.set_value("SignalTrace","FieldCells",cells)
	config.set_value("SignalTrace","Tracked",tracked)

func goal() -> Vector3:
	return LOCATIONS[stage] if stage<LOCATIONS.size() else Vector3.ZERO

func prompt(at:Vector3) -> String:
	if stage>=LOCATIONS.size() or at.distance_to(goal())>1.30: return ""
	return ["Read the emergency patch log","Read the abandoned repeater","Recover the rooftop field cells"][stage]

func use(at:Vector3) -> String:
	if prompt(at).is_empty(): return ""
	var story:String=NOTES[stage]
	stage+=1
	tracked=true
	if stage==LOCATIONS.size(): cells=2
	return story
