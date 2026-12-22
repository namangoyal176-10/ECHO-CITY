extends Node3D

const SUIT=preload("res://assets/marine.glb")
const CACHE=preload("res://assets/art6/essentials/Prop_Crate_Tarp.glb")
const STATION=preload("res://assets/art6/essentials/Prop_Locker.glb")
const SITES={
	&"relay":{
		"name":"Last Relief Shift","district":"Relay Exchange",
		"at":Vector3(3.75,.05,3.25),"destination":Vector3(4.05,.05,-4.35),
		"clue":"VALE / The relief manifest was deleted. Supplies are behind the east service canopy.",
		"action":"Recover relief supplies","model":CACHE},
	&"freight":{
		"name":"The Inspection Order","district":"Bastion Freightworks",
		"at":Vector3(18.7,.05,141.9),"destination":Vector3(28.8,.05,145.6),
		"clue":"DISPATCH / NEXUS rerouted the convoy. The override is beside the freight entrance.",
		"action":"Disable security station","model":STATION},
	&"glassline":{
		"name":"The Missing Witness","district":"Glassline Research Annex",
		"at":Vector3(-25.8,.05,535.9),"destination":Vector3(-41.3,.05,541.0),
		"clue":"DR. IMANI / NEXUS had authorization. I’ll wait in the west recess by the research entrance.",
		"action":"Guide Imani to the safe route","model":SUIT},
}

var city:Node3D
var found:Dictionary={}
var resolved:Dictionary={}
var sources:Dictionary={}
var discoveries:Dictionary={}
var ghost:Node3D
var ghost_record:=&""
var ghost_left:=0.
var clue_target:=&""
var driving:=false
var gate:=0
var seconds:=0.
var best:=0.
var drive_sign:Label3D
const COURSE=[Vector3(5.6,.05,109.),Vector3(5.6,.05,157.),Vector3(5.6,.05,223.),Vector3(5.6,.05,301.)]
const DEADLINE:=32.

func install(world:Node3D) -> void:
	city=world
	found=city.config.get_value("EchoMemory","Found",{}).duplicate()
	resolved=city.config.get_value("EchoMemory","Resolved",{}).duplicate()
	best=maxf(0.,float(city.config.get_value("EchoMemory","TransitBest",0.)))
	if DisplayServer.get_name()=="headless": return
	for id in SITES:
		var item:Dictionary=SITES[id]
		sources[id]=sign_at("ECHO TRACE",item.at+Vector3.UP*.72)
		var contact:Node3D=item.model.instantiate()
		contact.position=item.destination
		contact.scale=Vector3.ONE*(.85 if id==&"glassline" else .65)
		add_child(contact)
		discoveries[id]=contact
	ghost=SUIT.instantiate()
	var hologram:=StandardMaterial3D.new()
	hologram.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	hologram.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	hologram.albedo_color=Color(.15,.97,.89,.46)
	for mesh:MeshInstance3D in ghost.find_children("*","MeshInstance3D",true,false):
		mesh.material_override=hologram
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)
	ghost.hide()
	if city.free_roam: drive_sign=sign_at("TRANSIT TRIAL",COURSE[0]+Vector3.UP*.86)

func sign_at(caption:String, at:Vector3) -> Label3D:
	var sign:=Label3D.new()
	sign.text=caption
	sign.position=at
	sign.modulate=Color("#8bfff0")
	sign.pixel_size=.005
	sign.font_size=37
	sign.visibility_range_end=26.
	sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	add_child(sign)
	return sign

func near(at:Vector3,point:Vector3,dist:float) -> bool:
	return point.distance_to(at)<=dist and city.guard.clear_line(at,point+Vector3.UP*.6)

func scan(at:Vector3) -> bool:
	for id in SITES:
		var item:Dictionary=SITES[id]
		if not near(at,item.at,2.85): continue
		found[id]=true
		if not resolved.has(id): clue_target=id
		ghost_record=id
		ghost_left=8.
		if ghost!=null:
			ghost.position=item.at
			ghost.show()
			var motion:=ghost.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
			if motion!=null:
				for clip in motion.get_animation_list():
					if "idle" in clip.to_lower() and clip!="RESET":
						motion.play(clip)
						break
		city.hud.announce("ECHO MEMORY  /  "+item.name.to_upper())
		city.audio.play_at(&"memory",item.at)
		persist()
		return true
	return false

func use(at:Vector3) -> bool:
	if city.mounted():
		if not city.free_roam or not near(at,COURSE[0],4.) or driving: return false
		driving=true
		gate=1
		seconds=0.
		city.hud.flash("Transit Trial · follow the three green gates north.")
		return true
	for id in SITES:
		var item:Dictionary=SITES[id]
		if not found.has(id) or resolved.has(id) or not near(at,item.destination,1.85): continue
		if id==&"freight":
			var guard:Node3D=city.wide.closest_robot(item.destination)
			if guard!=null and guard.position.distance_to(item.destination)<15. and guard.disrupted<=0. and guard.have_seen:
				city.hud.flash("Security sees you. Break line of sight or disrupt the guard.")
				return true
			if guard!=null and guard.position.distance_to(item.destination)<15.: guard.apply_pulse(12.)
		resolved[id]=true
		if clue_target==id: clue_target=&""
		var paid:bool=city.campaign.state.collect(StringName("echo_"+str(id)))
		if id==&"relay": city.armory.refill()
		if id==&"glassline": city.integrity=city.maximum_integrity()
		city.audio.play_at(&"reward",at)
		city.hud.flash(item.action+(" complete · +20 XP · +1 salvage" if paid else " complete"))
		persist()
		return true
	return false

func persist() -> void:
	if not city.save_enabled: return
	city.config.set_value("EchoMemory","Found",found)
	city.config.set_value("EchoMemory","Resolved",resolved)
	city.config.set_value("EchoMemory","TransitBest",best)
	city.campaign.persist()

func tick(dt:float) -> void:
	var player:Vector3=city.runner.global_position
	if ghost_left>0.:
		ghost_left=maxf(0.,ghost_left-dt)
		if ghost!=null:
			if ghost_left==0.: ghost.hide()
			else: ghost.rotation.y=lerp_angle(ghost.rotation.y,atan2(player.x-ghost.position.x,player.z-ghost.position.z),dt*3.5)
	for id in sources:
		var item:Dictionary=SITES[id]
		sources[id].visible=player.distance_squared_to(item.at)<784.
		discoveries[id].visible=found.has(id) and not resolved.has(id) and player.distance_squared_to(item.destination)<1024.
	if driving:
		seconds+=dt
		if not city.mounted() or seconds>DEADLINE:
			driving=false
			city.hud.flash("Transit Trial ended · try again at the start beacon")
		elif player.distance_to(COURSE[gate])<4.6:
			gate+=1
			city.audio.play_at(&"reward",player)
			if gate==COURSE.size():
				driving=false
				best=seconds if best==0. else minf(best,seconds)
				var paid:bool=city.campaign.state.collect(&"transit_trial")
				city.hud.flash("Transit Trial · %.1fs (best %.1fs)%s" % [seconds,best," · +20 XP · +1 salvage" if paid else ""])
				persist()
	if drive_sign!=null:
		drive_sign.position=(COURSE[gate] if driving else COURSE[0])+Vector3.UP*1.5
		drive_sign.text=("GATE %d/3" % gate) if driving else "TRANSIT TRIAL"

func clue() -> String:
	if ghost_left>0.: return SITES[ghost_record].clue
	if driving: return "TRANSIT TRIAL  /  GATE %d/3  ·  %.1fs LEFT" % [gate,DEADLINE-seconds]
	return ""

func goal() -> Vector3:
	if driving: return COURSE[gate]
	return SITES[clue_target].destination if clue_target!=&"" else Vector3.ZERO

func context(at:Vector3) -> String:
	if city.mounted():
		return "Start Transit Trial" if city.free_roam and not driving and near(at,COURSE[0],4.) else ""
	for id in SITES:
		var item:Dictionary=SITES[id]
		if found.has(id) and not resolved.has(id) and near(at,item.destination,1.85): return item.action
		if near(at,item.at,2.85): return "Echo trace nearby"
	return ""
