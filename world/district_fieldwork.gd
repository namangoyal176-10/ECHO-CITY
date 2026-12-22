extends Node3D

const DRESSING=preload("res://world/showcase_dressing.gd")

const STALKER=preload("res://enemies/stalker.gd")
const HUMAN=preload("res://assets/marine.glb")
const LANTERN:=Vector3(-44.9,-2.00,8.95)
const SUPPLIES:=Vector3(-47.75,.68,24.65)
const CULVERT:=Vector3(-43.16,-1.94,363.5)
const ARCHIVE:=Vector3(-46.52,.69,550.50)
const SWITCH_A:=Vector3(-43.64,.69,554.18)
const SWITCH_B:=Vector3(-45.25,.69,547.0)
const CAMP:=Vector3(11.46,.66,817.5)
const FOREST_CACHE:=Vector3(13.68,.66,823.5)
const SITES={
	&"lantern":{"point":LANTERN,"name":"Lantern survivors","done":"LanternDone"},
	&"culvert":{"point":CULVERT,"name":"Floodline service cache","done":"CulvertDone"},
	&"glassline":{"point":ARCHIVE,"name":"Glassline forensic lab","done":"GlassDone"},
	&"ashwood":{"point":CAMP,"name":"Ashwood ranger camp","done":"AshDone"},
}
var city:Node3D
var props:Dictionary={}
var stalker:Node3D
var circuit:=0
var ghost:Node3D
var ghost_left:=0.
var refresh_left:=0.

func install(owner:Node3D) -> void:
	city=owner

func state(key:String) -> bool:
	return bool(city.config.get_value("DistrictFieldwork",key,false))

func save(key:String) -> void:
	city.config.set_value("DistrictFieldwork",key,true)
	city.campaign.persist()

func visible_line(at:Vector3,point:Vector3,reach:=1.27) -> bool:
	return at.distance_to(point)<reach and city.guard.clear_line(at,point)

func objectives() -> Dictionary:
	var markers:Dictionary={}
	for id in SITES:
		var site:Dictionary=SITES[id]
		var target:Vector3=site.point
		if id==&"lantern" and state("LanternJob") and not state("LanternKit"): target=SUPPLIES
		elif id==&"glassline" and state("GlassScan") and not state("GlassDone"): target=SWITCH_B if circuit==0 else SWITCH_A
		elif id==&"ashwood" and state("AshJob") and not state("AshDone"): target=FOREST_CACHE
		markers[id]={"position":target,"name":site.name,"done":state(site.done)}
	return markers

func tick(dt:float) -> void:
	if ghost_left>0.:
		ghost_left=maxf(0.,ghost_left-dt)
		if ghost_left==0. and is_instance_valid(ghost): ghost.hide()
	if is_instance_valid(stalker) and not stalker.defeated:
		stalker.step(dt,city.combat_point(),.78 if city.runner.crouching else 0.)
	refresh_left-=dt
	if refresh_left>0.: return
	refresh_left=.20
	for id in SITES:
		var at:Vector3=SITES[id].point
		var distance:float=city.runner.position.distance_squared_to(at)
		if distance<32.*32. and not props.has(id): dress(id,at)
		elif distance>49.*49. and props.has(id):
			var old:Node3D=props[id]
			if id==&"ashwood" and is_instance_valid(stalker):
				stalker.process_mode=Node.PROCESS_MODE_DISABLED
				stalker=null
			old.queue_free()
			props.erase(id)
	if props.has(&"ashwood") and not is_instance_valid(stalker) and state("AshJob") and not state("AshDone") and not state("AshClear") and city.runner.position.distance_to(CAMP)<19.:
		spawn_stalker()

func dress(id:StringName,at:Vector3) -> void:
	var place:=Node3D.new()
	place.name=String(id).capitalize()+"Fieldwork"
	add_child(place)
	props[id]=place
	match id:
		&"lantern":
			city.kit("court_sofa",Vector3(-43.88,-2.19,8.06),Vector3(1.45,.88,.69),0.,place)
			city.kit("Prop_Locker",Vector3(-45.85,-1.76,7.92),Vector3(.53,1.67,.46),0.,place)
			city.kit("Prop_Crate_Tarp",SUPPLIES-Vector3.UP*.34,Vector3(.71,.64,.61),.21,place)
			person(place,at-Vector3.UP*.65,.85)
		&"culvert":
			city.kit("Prop_Crate_Tarp",at+Vector3(-.47,-.29,0),Vector3(.87,.58,.60),.30,place)
			for z in [361.9,363.0,364.1]:
				city.block(Vector3(-43.1,-2.553,z),Vector3(1.48,.016,.10),"amber",false,place)
			if DisplayServer.get_name()!="headless":
				DRESSING.pool(place,Vector3(-43.65,-.43,363.),Color("#ffbf77"),1.04,4.2)
		&"glassline":
			for control in [SWITCH_A,SWITCH_B]:
				city.kit("Prop_Computer",control+Vector3(-.39,.22,0),Vector3(.48,1.12,.51),-PI*.5,place)
			city.marker("ISOLATION",SWITCH_A+Vector3.UP*.77,Color("#86f1ea"),19,PI,place,false,10.)
			city.marker("REFERENCE",SWITCH_B+Vector3.UP*.77,Color("#86f1ea"),19,PI,place,false,10.)
			city.kit("signal_terminal",ARCHIVE+Vector3(-.36,.28,0),Vector3(.52,1.19,.48),PI,place)
		&"ashwood":
			city.kit("basemodule_garage",Vector3(13.27,1.17,824.96),Vector3(4.56,2.35,1.17),PI,place)
			city.obstacle(place,Vector3(13.36,1.10,825.22),Vector3(4.47,2.19,.80),&"metal")
			city.kit("Prop_Locker",FOREST_CACHE-Vector3.UP*.04,Vector3(.56,1.15,.57),PI,place)
			city.kit("Prop_PipeHolder",CAMP+Vector3(.51,.19,0),Vector3(.62,1.61,.51),PI,place)
			for z in [816.,818.5,821.,823.5]:
				city.block(Vector3(9.02,.023,z),Vector3(.29,.028,1.4),"paint",false,place)
			if DisplayServer.get_name()!="headless":
				DRESSING.pool(place,Vector3(13.08,2.16,824.32),Color("#ffc78e"),1.04,4.2)

func person(parent:Node3D,at:Vector3,scale_factor:float) -> Node3D:
	if DisplayServer.get_name()=="headless": return null
	var body:=HUMAN.instantiate()
	body.scale=Vector3.ONE*scale_factor
	body.position=at
	body.rotation.y=PI
	parent.add_child(body)
	var motion:=body.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
	if motion.has_animation("idle"): motion.play("idle")
	return body

func spawn_stalker() -> void:
	stalker=STALKER.new()
	stalker.position=Vector3(13.92,.035,822.58)
	stalker.rotation.y=0.
	stalker.pursuit_limits=Rect2(9.0,813.3,7.0,11.)
	stalker.route=PackedVector3Array([stalker.position,Vector3(11.56,.035,819.48)])
	props.ashwood.add_child(stalker)
	city.bind_robot(stalker)
	stalker.destroyed.connect(func(): save("AshClear"))
	city.hud.flash("Movement by the ranger cache · Stalker in the trees")

func prompt(at:Vector3) -> String:
	if not state("LanternDone"):
		if visible_line(at,LANTERN): return "Deliver the filter kit" if state("LanternKit") else "Talk to the Lantern caretaker"
		if state("LanternJob") and not state("LanternKit") and visible_line(at,SUPPLIES): return "Recover apartment filter kit"
	if not state("CulvertDone") and visible_line(at,CULVERT): return "Recover civil-defense supplies"
	if not state("GlassDone"):
		if visible_line(at,ARCHIVE) and not state("GlassScan"): return "Forensic Echo trace"
		if state("GlassScan") and visible_line(at,SWITCH_A): return "Isolate the NEXUS bus"
		if state("GlassScan") and visible_line(at,SWITCH_B): return "Set the reference circuit"
	if not state("AshDone"):
		if not state("AshJob") and visible_line(at,CAMP): return "Read the ranger log"
		if state("AshJob") and visible_line(at,FOREST_CACHE): return "Recover ranger field supplies"
	return ""

func scan(at:Vector3) -> bool:
	if not visible_line(at,ARCHIVE,2.4): return false
	save("GlassScan")
	if is_instance_valid(props.get(&"glassline")):
		if not is_instance_valid(ghost):
			ghost=person(props.glassline,ARCHIVE-Vector3.UP*.65,1.)
			if ghost!=null:
				var finish:=StandardMaterial3D.new()
				finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
				finish.albedo_color=Color(.24,.91,.90,.48)
				for mesh:MeshInstance3D in ghost.find_children("*","MeshInstance3D",true,false):
					mesh.material_override=finish
					mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_instance_valid(ghost): ghost.show()
	ghost_left=7.
	city.audio.play_at(&"memory",ARCHIVE)
	city.hud.announce("FORENSIC ECHO  /  MIRROR AUTHORIZATION")
	city.hud.flash("The evacuation order was forged. Set REFERENCE first, then ISOLATION to open the transcript.")
	return true

func use(at:Vector3) -> bool:
	var action:=prompt(at)
	match action:
		"Talk to the Lantern caretaker":
			save("LanternJob")
			city.hud.flash("CARETAKER / The filter kit is in Apartment 04. Bring it down so we can restart the shelter scrubber.")
		"Recover apartment filter kit":
			save("LanternKit")
			city.hud.flash("Filter kit packed · return to the caretaker in the shelter")
		"Deliver the filter kit":
			reward("LanternDone",&"lantern_filters","Shelter scrubber restored")
			city.integrity=city.maximum_integrity()
		"Recover civil-defense supplies":
			reward("CulvertDone",&"floodline_supply","Floodline civil-defense supplies recovered")
			city.inventory.pulse_cells=mini(city.pulse_reserve(),city.inventory.pulse_cells+1)
		"Set the reference circuit":
			circuit=1
			city.hud.flash("Reference stable · isolate the NEXUS bus")
		"Isolate the NEXUS bus":
			if circuit==0: city.hud.flash("Interlock tripped · set REFERENCE before ISOLATION")
			else: reward("GlassDone",&"glassline_transcript","Transcript recovered · NEXUS spoofed a human clearance key")
		"Read the ranger log":
			save("AshJob")
			city.hud.flash("RANGER LOG / Medical stock is in the lookout locker. Something follows the tree line at night.")
		"Recover ranger field supplies":
			if not state("AshClear") and (not is_instance_valid(stalker) or stalker.disrupted<=0.):
				city.hud.flash("Disable or defeat the Stalker to search the locker")
			else: reward("AshDone",&"ashwood_ranger","Ranger supplies recovered")
		_: return false
	return true

func reward(key:String,id:StringName,message:String) -> void:
	var paid:bool=city.campaign.state.collect(id)
	save(key)
	city.audio.play_at(&"reward",city.runner.position)
	city.hud.flash(message+(" · +20 XP · +1 salvage" if paid else ""))
