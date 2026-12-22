extends Node3D

const STALKER=preload("res://enemies/stalker.gd")
const MARINE=preload("res://assets/marine.glb")
const AIR:=Vector3(10.25,.65,-4.02)
const RELAY:=Vector3(11.94,.65,-4.02)
const DOORS:=Vector3(10.25,.65,-1.07)
const PATIENT:=Vector3(13.28,.65,-3.47)
const SUPPLIES:=Vector3(14.02,.65,-3.48)
const ROOF_CACHE:=Vector3(12.83,3.52,-2.82)
const FRONT:=Vector3(8.50,.04,-2.61)
const REAR:=Vector3(14.49,.04,-1.42)
const ROOF_HEIGHT:=2.94
const CONTROL_SEQUENCE=[0,1,2]
const CONTROLS=["AIR","RELAY","DOORS"]
const POINTS=[AIR,RELAY,DOORS]
const MINT:=Color("#a2ffda")

var city:Node3D
var enabled:=false
var recorded:=false
var routed:=false
var evacuated:=false
var secured:=false
var roof_found:=false
var phase:=0
var stalker:Node3D
var shutter:AnimatableBody3D
var patient_model:Node3D
var case_model:Node3D
var roof_model:Node3D
var panels:Array[MeshInstance3D]=[]
var marker:Label3D

func install(world:Node3D) -> void:
	city=world
	enabled=city.campaign!=null and not city.campaign.replay and (city.free_roam or city.campaign.id>=2)
	recorded=enabled and bool(city.config.get_value("RelayClinic","Recorded",false))
	routed=enabled and bool(city.config.get_value("RelayClinic","Routed",false))
	evacuated=enabled and bool(city.config.get_value("RelayClinic","Evacuated",false))
	secured=enabled and bool(city.config.get_value("RelayClinic","Secured",false))
	roof_found=enabled and bool(city.config.get_value("RelayClinic","RoofCache",false))
	phase=CONTROLS.size() if routed else 0
	build()

func wall(x:float,z:float,length:float,across:=false) -> void:
	var at:=Vector3(x,1.39,z)
	var dimensions:=Vector3(length,2.78,.20)
	city.block(at,Vector3(.20,2.78,length) if across else dimensions,"plaster",true,self)
	if DisplayServer.get_name()!="headless":
		var face:=at+Vector3(-.12,0,0) if across else at+Vector3(0,0,.12)
		city.kit("WallAstra_Straight_Flat_Window",face,Vector3(length,2.52,.13),-PI*.5 if across else 0.,self)

func build() -> void:
	name="RelayAidClinic"
	city.block(Vector3(11.50,-.13,-2.64),Vector3(6.22,.28,4.23),"pave",true,self)
	city.block(Vector3(15.27,-.13,-2.21),Vector3(1.48,.28,6.20),"pave",true,self)
	city.block(Vector3(11.5,-.13,.02),Vector3(8.30,.28,1.19),"pave",true,self)
	city.block(Vector3(11.8,-.13,-5.58),Vector3(7.35,.28,1.90),"pave",true,self)
	wall(8.5,-4.06,1.25,true)
	wall(8.5,-1.22,1.16,true)
	wall(14.50,-3.37,2.55,true)
	wall(11.5,-4.69,6.)
	wall(11.5,-.64,6.)
	city.block(Vector3(FRONT.x,2.58,FRONT.z),Vector3(.20,.45,1.95),"steel",true,self)
	city.block(Vector3(REAR.x,2.58,REAR.z),Vector3(.20,.45,1.50),"steel",true,self)
	city.kit("Door_Frame_A",FRONT+Vector3(-.15,1.29,0),Vector3(1.94,2.57,.23),-PI*.5,self)
	city.kit("Door_Frame_A",REAR+Vector3(.14,1.26,0),Vector3(1.52,2.50,.21),PI*.5,self)
	city.block(Vector3(11.51,2.84,-2.66),Vector3(6.44,.20,4.24),"conduit",true,self)
	city.kit("Platform_DarkPlates",Vector3(11.5,2.948,-2.66),Vector3(6.37,.014,4.14),0.,self)
	for stripe in range(5):
		city.block(Vector3(7.19+stripe*.25,.025,FRONT.z),Vector3(.11,.015,1.38),"paint",false,self)
	city.marker("RELAY  /  NIGHT CLINIC",Vector3(8.24,2.98,-2.60),MINT,34,-PI*.5,self,true,27.)
	city.marker("STAFF EXIT",Vector3(14.33,2.49,REAR.z),MINT,22,-PI*.5,self)
	city.block(Vector3(8.03,2.72,-2.60),Vector3(1.10,.18,2.55),"steel",false,self)
	city.block(Vector3(7.51,2.60,-2.60),Vector3(.065,.061,2.32),"cyan",false,self)
	for x in [9.06,11.15,13.23]:
		city.block(Vector3(x,2.72,-2.56),Vector3(.17,.04,1.21),"cyan",false,self)
	for placement in [[Vector3(10.1,.22,-3.92),Vector3(1.96,.44,.49)],
			[Vector3(13.96,.18,-3.90),Vector3(.63,.36,.69)]]:
		city.solid_kit("Prop_Crate_Tarp",placement[0],placement[1],0.,self)
	city.solid_kit("Prop_Locker",Vector3(13.87,1.0,-4.30),Vector3(.68,2.,.55),-PI*.5,self)
	city.kit("Prop_Computer",Vector3(10.13,1.09,-1.12),Vector3(.73,.86,.65),0.,self)
	city.solid_kit("Prop_Chest",Vector3(13.39,.35,-4.08),Vector3(.63,.70,.64),0.,self)
	city.kit("Prop_Light_Wide",Vector3(15.02,2.42,-1.42),Vector3(.64,.17,.45),PI*.5,self)
	if DisplayServer.get_name()!="headless":
		city.lamp(Vector3(9.22,2.42,-2.62),Vector3(11.0,.35,-2.65),Color("#a4ffdc"),2.3,false)
		city.lamp(Vector3(13.82,2.34,-3.62),Vector3(13.6,.32,-3.32),Color("#ffcc8f"),1.75,false)
	build_access()
	build_controls()

func build_access() -> void:
	var slope:=Node3D.new()
	slope.position=Vector3(11.24,ROOF_HEIGHT*.5,-5.52)
	slope.rotation.z=atan2(ROOF_HEIGHT,6.04)
	add_child(slope)
	var length:=Vector2(6.04,ROOF_HEIGHT).length()
	city.block(Vector3(0,-.09,0),Vector3(length,.18,1.56),"steel",true,slope)
	for edge in [-.81,.81]:
		city.kit("Prop_Rail_4",Vector3(0,.42,edge),Vector3(length,1.,.11),0.,slope)
		city.block(Vector3(0,.41,edge),Vector3(length,.82,.12),"conduit",true,slope)
	city.block(Vector3(14.62,ROOF_HEIGHT-.09,-5.08),Vector3(.76,.18,1.50),"steel",true,self)
	city.marker("ROOF  /  SERVICE RAMP",Vector3(8.68,1.15,-5.40),MINT,22,-PI*.5,self,true,13.)
	for at in [Vector3(8.39,3.39,-2.63),Vector3(14.89,3.39,-2.67)]:
		city.kit("Prop_Rail_4",at,Vector3(4.08,.9,.14),PI*.5,self)
		city.block(at,Vector3(.12,.9,4.),"conduit",true,self)
	city.block(Vector3(11.5,3.40,-.56),Vector3(6.3,.9,.12),"conduit",true,self)
	city.block(Vector3(10.91,3.40,-4.78),Vector3(4.97,.9,.12),"conduit",true,self)
	city.kit("Prop_Vent_Big",Vector3(9.20,3.29,-1.64),Vector3(1.27,.68,1.20),PI*.5,self)
	city.kit("Prop_Light_Wide",Vector3(12.48,3.12,-2.65),Vector3(.22,.12,.39),PI,self)
	roof_model=city.kit("Prop_Crate_Tarp",ROOF_CACHE-Vector3.UP*.29,Vector3(.92,.57,.70),.27,self)
	roof_model.visible=not roof_found

func build_controls() -> void:
	city.block(Vector3(12.18,1.39,-4.39),Vector3(.16,2.78,.58),"conduit",true,self)
	city.block(Vector3(13.43,1.39,-2.53),Vector3(2.31,2.78,.16),"conduit",true,self)
	city.block(Vector3(12.18,1.39,-2.80),Vector3(.16,2.78,.71),"steel",true,self)
	shutter=AnimatableBody3D.new()
	shutter.sync_to_physics=false
	shutter.position=Vector3(12.18,2.55 if routed else 0.,-3.62)
	add_child(shutter)
	city.block(Vector3(0,1.12,0),Vector3(.18,2.24,1.13),"steel",false,shutter)
	city.collider(shutter,Vector3(.18,2.24,1.13),Vector3(0,1.12,0))
	for index in POINTS.size():
		var at:Vector3=POINTS[index]
		panels.append(city.block(at+Vector3(0,.25,0),Vector3(.32,.19,.15),"cyan" if routed else "amber",false,self))
		city.marker(CONTROLS[index],at+Vector3.UP*.52,MINT,20,PI if index==2 else 0.,self,false,9.)
	case_model=city.kit("cargo_A_packed",SUPPLIES+Vector3.UP*.15,Vector3(.35,.28,.39),.45,self)
	case_model.visible=not evacuated
	if enabled and not evacuated and DisplayServer.get_name()!="headless":
		patient_model=MARINE.instantiate()
		patient_model.position=PATIENT-Vector3.UP*.65
		patient_model.rotation.y=-PI*.5
		add_child(patient_model)
		var animator:=patient_model.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
		for clip in animator.get_animation_list():
			if "idle" in clip.to_lower():
				animator.play(clip)
				break
	marker=Label3D.new()
	marker.position=FRONT+Vector3(-.55,1.97,0)
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.pixel_size=.004
	marker.font_size=32
	marker.visibility_range_end=19.
	marker.modulate=MINT
	marker.text="AID SIGNAL"
	marker.visible=enabled and not evacuated
	add_child(marker)

func room(at:Vector3) -> bool:
	return at.x>8.55 and at.x<14.48 and at.z> -4.62 and at.z<-.73 and at.y<ROOF_HEIGHT

func unit_active() -> bool:
	return is_instance_valid(stalker) and not stalker.defeated

func pulse_target(at:Vector3) -> Node3D:
	if unit_active() and stalker.disrupted<=0. and at.distance_to(stalker.eye())<8.0 and stalker.clear_line(at,stalker.eye()):
		return stalker
	return null

func tick(dt:float) -> void:
	if city.runner.position.distance_squared_to(FRONT)>900.: return
	shutter.position.y=move_toward(shutter.position.y,2.55 if routed else 0.,dt*5.)
	if unit_active():
		stalker.step(dt,city.combat_point(),.88 if city.runner.crouching else 0.)
	elif city.free_roam and recorded and not secured and not evacuated and room(city.runner.position):
		spawn_stalker()

func spawn_stalker() -> void:
	stalker=STALKER.new()
	stalker.position=Vector3(13.05,.035,-1.38)
	stalker.rotation.y=PI*.5
	stalker.pursuit_limits=Rect2(8.87,-4.56,5.32,3.79)
	stalker.route=PackedVector3Array([Vector3(13.12,.035,-1.37),Vector3(10.30,.035,-1.96)])
	add_child(stalker)
	city.bind_robot(stalker)
	stalker.destroyed.connect(func():
		secured=true
		persist()
		city.hud.flash("Clinic clear · the patient can reach the staff exit"))
	city.hud.flash("Clinic warning · Stalker in the east corridor")

func nearby(at:Vector3, point:Vector3, radius:=1.05) -> bool:
	return at.distance_to(point)<radius and city.guard.clear_line(at,point)

func control_at(at:Vector3) -> int:
	var index:=-1
	var distance:=1.06
	for i in POINTS.size():
		var gap:=at.distance_to(POINTS[i])
		if gap<distance and nearby(at,POINTS[i]):
			index=i
			distance=gap
	return index

func prompt(at:Vector3) -> String:
	if not enabled: return ""
	if not recorded and nearby(at,FRONT+Vector3.UP*.6,1.4): return "Read the emergency dispatch"
	if not roof_found and nearby(at,ROOF_CACHE,1.25): return "Open roof survey cache"
	if not recorded: return ""
	var index:=control_at(at)
	if not routed and index>=0: return "Route "+CONTROLS[index]
	if routed and not evacuated and nearby(at,PATIENT,1.18):
		return "Check on the clinic survivor"
	return ""

func use(at:Vector3) -> bool:
	var action:=prompt(at)
	if action.is_empty(): return false
	if action=="Open roof survey cache":
		roof_found=true
		roof_model.hide()
		city.campaign.state.collect(&"clinic_roof_cache")
		city.inventory.pulse_cells=mini(city.pulse_reserve(),city.inventory.pulse_cells+1)
		city.hud.flash("SURVEY CACHE  /  NEXUS cut the street relays before dawn · +20 XP · +1 salvage")
	elif not recorded:
		recorded=true
		city.hud.announce("RELAY CLINIC  /  SOMEONE IS STILL INSIDE")
		city.hud.flash("Restart the ward in order: AIR → RELAY → DOORS.")
	elif not routed:
		var index:=control_at(at)
		if index==CONTROL_SEQUENCE[phase]:
			phase+=1
			routed=phase==CONTROL_SEQUENCE.size()
			city.hud.flash("Ward open · check on the survivor." if routed else "%s online · route %s next" % [CONTROLS[index],CONTROLS[phase]])
		else:
			phase=0
			city.hud.flash("Breaker tripped · AIR → RELAY → DOORS")
		for i in panels.size():
			panels[i].material_override=city.materials.cyan if i<phase else city.materials.amber
	else:
		if city.free_roam and not secured and (not unit_active() or stalker.disrupted<=0.):
			city.hud.flash("Clear the Stalker or disable it with Suit Pulse before moving the patient.")
			return true
		evacuated=true
		marker.hide()
		case_model.hide()
		city.campaign.state.collect(&"clinic_ward_evacuation")
		city.hud.health.max_value=city.maximum_integrity()
		city.integrity=city.maximum_integrity()
		if is_instance_valid(patient_model):
			var animator:=patient_model.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
			if animator.has_animation("walk"):
				animator.get_animation("walk").loop_mode=Animation.LOOP_LINEAR
				animator.play("walk",.16)
			var exit_route:=create_tween()
			exit_route.tween_property(patient_model,"position",Vector3(11.47,.04,-3.55),1.0)
			exit_route.tween_property(patient_model,"position",Vector3(11.47,.04,-1.42),1.12)
			exit_route.tween_property(patient_model,"position",REAR+Vector3.RIGHT*.55,1.84)
			exit_route.tween_callback(patient_model.hide)
		city.hud.flash("SURVIVOR CLEAR  /  +10 maximum integrity · +20 XP · +1 salvage")
	city.audio.play_at(&"reward",at)
	persist()
	return true

func heading(at:Vector3) -> String:
	if not enabled or not recorded or evacuated or at.distance_to(FRONT)>13.: return ""
	if not routed: return "CLINIC  /  Restore AIR → RELAY → DOORS  [%d / 3]" % phase
	if city.free_roam and not secured: return "CLINIC  /  Disable or defeat the Stalker, then reach the ward"
	return "CLINIC  /  Check on the survivor in the ward"

func persist() -> void:
	if not enabled: return
	for entry in [["Recorded",recorded],["Routed",routed],["Evacuated",evacuated],["Secured",secured],["RoofCache",roof_found]]:
		city.config.set_value("RelayClinic",entry[0],entry[1])
	city.campaign.persist()
