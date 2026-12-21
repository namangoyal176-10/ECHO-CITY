extends RefCounted

const PLAYABLE := 5
const TOTAL := 50
const CHAPTERS := ["The Blackout", "Machine Territory", "Below the Grid", "The Hidden City", "The Final Signal"]
const FIRST_LEVELS := [
	{"name":"The Awakening", "difficulty":"Introductory", "brief":"ECHO CITY, 2087. Municipal AI NEXUS has seized the transit grid. Follow an emergency beacon to Relay Station and pick up the last human transmission.", "objectives":["Learn movement and jump across the access lane", "Reach the safehouse and answer the emergency beacon"], "discovery":"Vale identifies the blackout as a coordinated takeover. The street uplink is the only transmitter she can still reach.", "xp":100, "salvage":1, "reward":"1 salvage · safehouse checkpoint"},
	{"name":"Dead Channel", "difficulty":"Normal", "brief":"Technician Imani Vale is broadcasting on reserve power. Find a relay cell, disable the Watcher guarding the street and send her signal beyond the Exchange.", "objectives":["Read the dispatch and retrieve the hidden relay cell", "Disrupt the Watcher and restore the street uplink"], "discovery":"The uplink relays the shelter distress calls and traces the shutdown order to NEXUS.", "xp":180, "salvage":1, "reward":"Fourth pulse cell · 1 salvage"},
	{"name":"Operation Blackout", "difficulty":"Hard", "brief":"NEXUS is purging the evidence. Claim the emergency arsenal, take down Sentinel and escape with its authentication module.", "objectives":["Claim the three-weapon arsenal", "Disrupt and defeat Sentinel", "Recover the module and reach the rear extraction beacon"], "discovery":"Sentinel’s module contains a valid city signature on the shutdown order. Someone gave NEXUS emergency authority.", "xp":300, "salvage":2, "reward":"ECHO-X1, INFERNO and THUNDER · Kestrel access · 2 salvage"},
	{"name":"Last Dispatch", "difficulty":"Hard", "brief":"The module points to Dispatch Depot. Cross Meridian, reroute the depot breakers and climb to the archive. Find out who authorized the lockdown.", "objectives":["Find the spare fuse and read the routing clue", "Restore the depot breakers in order", "Recover the classified archive from the upper walkway"], "discovery":"The archive shows NEXUS deliberately cut power to inhabited shelters. One of their crews is still broadcasting from Lantern Court.", "xp":350, "salvage":2, "reward":"Bastion access · 2 salvage"},
	{"name":"Shelter Signal", "difficulty":"Normal", "brief":"The archive reveals that NEXUS cut power to inhabited shelters. Find the Lantern access key, descend into the shelter and help Imani send a survivor beacon.", "objectives":["Find the access key and open the shelter", "Recover the reserve and meet Imani Vale", "Install the reserve cell in the transmitter"], "discovery":"Rescue Control receives the Lantern beacon. One of the survivors saw a machine convoy take the missing personnel underground.", "xp":420, "salvage":3, "reward":"Reinforced suit · Signal Blue fleet finish · 3 salvage"},
]
const PLANNED := ["The Machine Hunt", "Escape Protocol", "The Underground", "Project NEXUS", "The Guardian"]

static func level(id: int) -> Dictionary:
	if id < 1 or id > TOTAL: return {}
	var chapter := floori((id - 1) / 10.0)
	if id <= PLAYABLE:
		var item: Dictionary = FIRST_LEVELS[id - 1].duplicate(true)
		item.merge({"id":id, "chapter":chapter, "playable":true})
		return item
	var title: String = PLANNED[id - 6] if id <= 10 else "Unannounced"
	return {"id":id, "chapter":chapter, "name":title, "playable":false}
