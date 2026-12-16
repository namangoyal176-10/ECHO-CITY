extends RefCounted

const DESK := Vector3(1.2, 1.0, -8.0)
const CACHE := Vector3(-2.69, 0.55, -12.0)
const OUTSIDE := Vector3(0.0, 0.5, 4.6)
enum Phase { TERMINAL, CACHE_SEARCH, DISRUPT, DELIVER, COMPLETE }
var phase := Phase.TERMINAL

func objective() -> String:
	match phase:
		Phase.TERMINAL: return "Find the dispatch terminal inside Relay Exchange."
		Phase.CACHE_SEARCH: return "Search the West Store. A relay cell is tucked behind the cargo."
		Phase.DISRUPT: return "Carry the cell outside and disrupt the Watcher with a pulse."
		Phase.DELIVER: return "Bring the relay cell to the cyan uplink outside."
	return "Dead Channel complete. Pulse capacity upgraded to four cells."

func prompt(at: Vector3) -> String:
	match phase:
		Phase.TERMINAL:
			if at.distance_to(DESK)<1.6: return "Read dispatch log"
		Phase.CACHE_SEARCH:
			if at.distance_to(CACHE)<1.45: return "Recover hidden relay cell"
		Phase.DELIVER:
			if at.distance_to(OUTSIDE)<1.7: return "Restore street uplink"
	return ""

func use(at: Vector3) -> StringName:
	if prompt(at).is_empty(): return &""
	match phase:
		Phase.TERMINAL:
			phase=Phase.CACHE_SEARCH
			return &"dispatch"
		Phase.CACHE_SEARCH:
			phase=Phase.DISRUPT
			return &"cache"
		Phase.DELIVER:
			phase=Phase.COMPLETE
			return &"complete"
	return &""

func pulse_confirmed() -> void:
	if phase==Phase.DISRUPT: phase=Phase.DELIVER
