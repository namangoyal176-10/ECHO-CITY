extends RefCounted

enum Phase { ARMORY, SENTINEL, NEXUS, ESCAPE, COMPLETE }
const LOCKER:=Vector3(.94,.78,-8.28)
const MODULE:=Vector3(2.65,.64,-12.55)
const EXTRACTION:=Vector3(0,.60,-17.5)
var phase:=Phase.ARMORY
var disabled:=false

func objective() -> String:
	match phase:
		Phase.ARMORY: return "Operation Blackout · Pick up the ECHO-X1 from the lit rack beside the dispatch terminal."
		Phase.SENTINEL:
			return "Disrupt Sentinel with your suit pulse." if not disabled else "Use the armory loadout to defeat Sentinel. Aim, fire, then reload."
		Phase.NEXUS: return "Recover the NEXUS module from the east store."
		Phase.ESCAPE: return "Leave through the rear shutter and activate the extraction beacon."
	return "Operation Blackout complete · NEXUS secured. The uplink can refill your armory."

func prompt(at:Vector3) -> String:
	match phase:
		Phase.ARMORY:
			if at.distance_to(LOCKER)<1.65: return "Collect ECHO-X1 and armory access"
		Phase.NEXUS:
			if at.distance_to(MODULE)<1.75: return "Recover NEXUS data module"
		Phase.ESCAPE:
			if at.distance_to(EXTRACTION)<1.40: return "Transmit NEXUS and extract"
	return ""

func use(at:Vector3) -> bool:
	if prompt(at).is_empty(): return false
	match phase:
		Phase.ARMORY: phase=Phase.SENTINEL
		Phase.NEXUS: phase=Phase.ESCAPE
		Phase.ESCAPE: phase=Phase.COMPLETE
	return true
