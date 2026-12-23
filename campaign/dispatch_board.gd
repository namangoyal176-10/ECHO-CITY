extends RefCounted

const JOBS=[
	{"id":&"relay_patrol","title":"Relay Road Patrol","district":"Relay Exchange · north crossing","difficulty":"Introductory combat","detail":"Follow the north road. Disrupt the Sentinel with Suit Pulse, then finish its chassis.","reward":"20 XP · 1 salvage · field recovery","section":"Campaign","key":"relay_patrol"},
	{"id":&"clinic","title":"Night Clinic Evacuation","district":"Relay Exchange · Night Clinic","difficulty":"Combat and rescue","detail":"Read the dispatch, restore the ward controls, and clear the Stalker so the survivor can leave.","reward":"20 XP · 1 salvage · +10 maximum integrity","section":"RelayClinic","key":"Evacuated"},
	{"id":&"stockyard","title":"Guarded Equipment","district":"Meridian Market · stockyard","difficulty":"Combat and recovery","detail":"Read the stockyard security log. Clear the Sentinel and collect the case for the equipment trader.","reward":"20 XP · 1 salvage","section":"Copperline","key":"Stock"},
	{"id":&"lantern","title":"Shelter Air Supply","district":"Lantern Court · community shelter","difficulty":"Rescue support","detail":"Speak to the caretaker and bring the missing filter kit back from Apartment 04.","reward":"20 XP · 1 salvage · integrity restored","section":"DistrictFieldwork","key":"LanternDone"},
	{"id":&"culvert","title":"Floodline Supply Cache","district":"Floodline · service culvert","difficulty":"Exploration","detail":"Walk down into the service culvert and recover the civil-defense supplies beside the lane.","reward":"20 XP · 1 salvage · Pulse reserve","section":"DistrictFieldwork","key":"CulvertDone"},
	{"id":&"transit_trial","title":"Transit Trial","district":"South Grid · Transit Spine","difficulty":"Timed driving","detail":"Mount either ride, start at the beacon, and clear the three gates before the timer expires.","reward":"20 XP · 1 salvage · saved best time","section":"Campaign","key":"transit_trial"},
	{"id":&"glassline","title":"Mirror Authorization","district":"Glassline · west research lab","difficulty":"Echo investigation","detail":"Scan the forensic recording, then use its routing clue to retrieve a NEXUS transcript.","reward":"20 XP · 1 salvage · Echo Archive entry","section":"DistrictFieldwork","key":"GlassDone"},
	{"id":&"ashwood","title":"Ranger Field Supplies","district":"Ashwood · east verge","difficulty":"Stealth or combat","detail":"Read the ranger log, then disrupt or defeat the Stalker guarding the locker.","reward":"20 XP · 1 salvage","section":"DistrictFieldwork","key":"AshDone"},
]

static func complete(config:ConfigFile,job:Dictionary) -> bool:
	if job.section=="Campaign":
		var found:Variant=config.get_value("Campaign","Collected",{})
		return found is Dictionary and found.has(StringName(job.key))
	return bool(config.get_value(job.section,job.key,false))
