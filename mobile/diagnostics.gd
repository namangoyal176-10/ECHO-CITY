extends RefCounted

const MAX_EVENTS:=24
const REPORT:="user://echo-city-diagnostics.json"
var enabled:=false
var events:Array[Dictionary]=[]
var sample:Dictionary={}
var tick:=0

func record(kind:String) -> void:
	if not enabled: return
	tick+=1
	events.append({"sequence":tick,"event":kind})
	if events.size()>MAX_EVENTS: events.pop_front()

func report() -> String:
	return JSON.stringify({"format":1,"sample":sample,"events":events},"  ")

func export() -> Error:
	var file:=FileAccess.open(REPORT,FileAccess.WRITE)
	if file==null: return FileAccess.get_open_error()
	file.store_string(report())
	file.flush()
	var result:=file.get_error()
	file.close()
	return result
