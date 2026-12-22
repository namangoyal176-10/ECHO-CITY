extends RefCounted

const PLAYABLE := 10
const TOTAL := 50
const CHAPTERS := ["The Blackout", "Machine Territory", "Below the Grid", "The Hidden City", "The Final Signal"]
const FIRST_LEVELS := [
	{"name":"The Awakening", "difficulty":"Introductory", "brief":"ECHO CITY, 2087. Municipal AI NEXUS has seized the transit grid. Follow an emergency beacon to Relay Station and pick up the last human transmission.", "objectives":["Learn movement and jump across the access lane", "Reach the safehouse and answer the emergency beacon"], "discovery":"Vale identifies the blackout as a coordinated takeover. The street uplink is the only transmitter she can still reach.", "xp":100, "salvage":1, "reward":"1 salvage · safehouse checkpoint"},
	{"name":"Dead Channel", "difficulty":"Normal", "brief":"Technician Imani Vale is broadcasting on reserve power. Find a relay cell, disable the Watcher guarding the street and send her signal beyond the Exchange.", "objectives":["Read the dispatch and retrieve the hidden relay cell", "Disrupt the Watcher and restore the street uplink"], "discovery":"The uplink relays the shelter distress calls and traces the shutdown order to NEXUS.", "xp":180, "salvage":1, "reward":"Fourth pulse cell · 1 salvage"},
	{"name":"Operation Blackout", "difficulty":"Hard", "brief":"NEXUS is purging the evidence. Claim the emergency arsenal, take down Sentinel and escape with its authentication module.", "objectives":["Claim the three-weapon arsenal", "Disrupt and defeat Sentinel", "Recover the module and reach the rear extraction beacon"], "discovery":"Sentinel’s module contains a valid city signature on the shutdown order. Someone gave NEXUS emergency authority.", "xp":300, "salvage":2, "reward":"ECHO-X1, INFERNO and THUNDER · Kestrel access · 2 salvage"},
	{"name":"Last Dispatch", "difficulty":"Hard", "brief":"The module points to Dispatch Depot. Cross Meridian, reroute the depot breakers and climb to the archive. Find out who authorized the lockdown.", "objectives":["Find the spare fuse and read the routing clue", "Restore the depot breakers in order", "Recover the classified archive from the upper walkway"], "discovery":"The archive shows NEXUS deliberately cut power to inhabited shelters. One of their crews is still broadcasting from Lantern Court.", "xp":350, "salvage":2, "reward":"Bastion access · 2 salvage"},
	{"name":"Shelter Signal", "difficulty":"Normal", "brief":"The archive reveals that NEXUS cut power to inhabited shelters. Find the Lantern access key, descend into the shelter and help Imani send a survivor beacon.", "objectives":["Find the access key and open the shelter", "Recover the reserve and meet Imani Vale", "Install the reserve cell in the transmitter"], "discovery":"Rescue Control receives the Lantern beacon. One of the survivors saw a machine convoy take the missing personnel underground.", "xp":420, "salvage":3, "reward":"Reinforced suit · Signal Blue fleet finish · 3 salvage"},
	{"name":"The Machine Hunt","difficulty":"Hard","brief":"Vale tracked the missing convoy to an intercept yard outside Bastion. Watch the patrol routes and look down from the survey deck.","objectives":["Calibrate Echo Vision at the intercept yard","Observe a live Hunter without raising its alarm","Climb to the survey deck and decrypt the tagged patrol intelligence"],"discovery":"The Hunter patrols were guarding human cargo. The courier copied the transfer manifest and is waiting north of Floodline.","xp":490,"salvage":3,"reward":"Advanced Echo Vision · climbing · 3 salvage"},
	{"name":"Escape Protocol","difficulty":"Hard","brief":"The north-bank courier left a sealed manifest. Take either vehicle across Floodline and get the manifest to the Pump Station safehouse.","objectives":["Collect the courier manifest and board a vehicle","Clear the north checkpoint and Floodline bridge while pursued","Deliver the manifest on foot at the Pump Station"],"discovery":"The manifests end at a municipal power vault under Floodline. The oldest transfer dates precede the takeover.","xp":550,"salvage":3,"reward":"Fleet overhaul · 3 salvage"},
	{"name":"The Underground","difficulty":"Hard","brief":"The culvert lift still works. Enter the municipal vault, follow the emergency circuit annotations and find out what powered the first machine transfer.","objectives":["Use the Floodline lift and vault the maintenance rail","Reset the power circuit and find the concealed service passage","Recover the sample and return to the surface lift"],"discovery":"The stored energy resonates with Raven’s suit. Vale recognizes the containment serial from the city’s Project NEXUS records.","xp":620,"salvage":4,"reward":"Energy shield · vaulting and sliding · 4 salvage"},
	{"name":"Project NEXUS","difficulty":"Hard","brief":"Glassline’s archive contains the original containment logs. Use the sample to read the access clue and route the lab’s isolated terminal.","objectives":["Locate the Glassline archive and scan the routing log","Solve the archive’s signal-routing puzzle","Read the classified file and obtain the Guardian access key"],"discovery":"NEXUS was ordered to isolate an experiment. The Guardian sealed survivors inside with it. The emergency order can still be revoked.","xp":680,"salvage":4,"reward":"Guardian access · weapon upgrade · 4 salvage"},
	{"name":"The Guardian","difficulty":"Boss","brief":"Follow Vale’s key to the Guardian containment chamber. Strip its shield with Suit Pulse and exploit the core between attacks.","objectives":["Enter the Guardian facility","Evade its marked attacks and overload its core","Transmit the recovered command log to Vale"],"discovery":"The city’s shutdown command came from a human signature. NEXUS copied itself outside the sealed vault before the order expired. Vale has a place to start looking.","xp":900,"salvage":5,"reward":"Guardian weave · Amber fleet livery · 5 salvage"},
]

const COMMS := [
	"VALE  /  NEXUS has locked the city gates. The cyan beacons lead to my shelter. Keep off the cargo lane.",
	"VALE  /  Find the dispatch log and follow the cable to the reserve cell.",
	"VALE  /  The arsenal is inside. Pulse the Sentinel before you fire.",
	"VALE  /  Follow Meridian to the depot. The fuse comes before the breakers.",
	"VALE  /  Lantern's shelter is below the street. Look for the access key.",
	"VALE  /  Scan the yard from cover. The survey deck overlooks the patrol.",
	"VALE  /  Take the manifest across Floodline. Keep moving if they lock on.",
	"VALE  /  The culvert lift has reserve power. Follow the emergency circuit.",
	"VALE  /  The Glassline routing clue is in the archive. Read it before the terminal.",
	"VALE  /  Enter containment. Break a marked attack, then Pulse the core.",
]

static func level(id: int) -> Dictionary:
	if id < 1 or id > TOTAL: return {}
	var chapter := floori((id - 1) / 10.0)
	if id <= PLAYABLE:
		var item: Dictionary = FIRST_LEVELS[id - 1].duplicate(true)
		item.merge({"id":id, "chapter":chapter, "playable":true, "comms":COMMS[id-1]})
		return item
	return {"id":id, "chapter":chapter, "name":"Unannounced", "playable":false}
