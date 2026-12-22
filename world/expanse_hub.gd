extends "res://world/district_geometry.gd"

var spec:Dictionary
var code:StringName
var storage:StaticBody3D
var loaded_contents:Node3D
var footprint:=Rect2()

func assemble(owner_city:Node3D,key:StringName,hub:Dictionary)->void:
	code=key
	spec=hub
	var door:Vector3=spec.door
	var depth:=13.5
	var half:=13. if code==&"freight" else 10.8
	var height:=5.3 if code==&"freight" else 3.4 if code==&"floodline" else 4.6
	footprint=Rect2(door.x-half,door.z,half*2.,depth)
	setup(owner_city,footprint)
	var material:String=spec.finish
	var tint:=Color("#f6bd93") if code==&"freight" else Color("#86e8f3")
	var x:=door.x
	var z:=door.z
	for edge in [z,z+depth]:
		wall_z(edge,x-half,x-1.44,height,"plaster")
		wall_z(edge,x+1.44,x+half,height,"plaster")
		block(Vector3(x,(height+2.8)*.5,edge),Vector3(2.89,height-2.80,.40),"conduit")
		portal_frame(Vector3(x,0,edge),0.,2.85)
	wall_x(x-half,z,z+depth,height,"steel")
	wall_x(x+half,z,z+depth,height,"steel")
	block(Vector3(x,height+.10,z+depth*.5),Vector3(half*2.+.28,.22,depth+.24),"conduit")
	block(Vector3(x,3.17,z-.25),Vector3(4.4,.085,.25),material,false)
	sign_at(spec.name.to_upper()+" / FRONT",Vector3(x,3.38,z-.38),PI,tint)
	sign_at("SERVICE EXIT",Vector3(x,2.78,z+depth+.20),0.,tint)
	for side in [-1,1]:
		var surface: String="WallAstra_Straight_Broken" if code==&"floodline" and side<0 else "WallAstra_Straight_Flat_Window"
		prop(surface,Vector3(x+side*half*.59,1.68,z-.24),Vector3(half*.68,2.62,.21),PI)
		prop("Column_Astra",Vector3(x+side*(half+.28),height*.47,z-.22),Vector3(.61,height*.94,.61))
	if code==&"glassline":
		for setback in [-5.4,4.2]:
			prop("district_facade",Vector3(x+setback,height+4.2,z+7.71),Vector3(7.3,8.2,4.9))
		prop("Prop_Vent_Big",Vector3(x+1.1,height+.58,z+4.3),Vector3(3.1,.66,1.9))
	if code==&"floodline":
		prop("safehouse_relay",Vector3(x-7.4,1.1,z+4.9),Vector3(2.95,2.2,3.15),PI*.5)
		block(Vector3(x-7.40,.87,z+4.9),Vector3(2.8,1.74,3.01),"steel")
	if code==&"freight":
		prop("containers_C",Vector3(x+7.9,.86,z-7.2),Vector3(4.,1.72,2.01),.37)
		block(Vector3(x+7.9,.81,z-7.2),Vector3(3.88,1.62,1.9),"conduit")
		var park:=Vector3(x+2.1,0,z-8.2)
		crash_vehicle("electric-delivery-van",park,Vector3(2.12,2.24,4.75),.12)
		add_parking_marker(park+Vector3(4.1,0,1.1))
	var notices:={&"freight":"RELIEF FREIGHT  /  HOLD FOR INSPECTION",
		&"floodline":"HIGH WATER  /  SERVICE CREW ONLY",
		&"glassline":"LAB ACCESS  /  CHECK IN WITH DISPATCH"}
	city.marker(notices[code],Vector3(x-half*.50,2.68,z-.28),tint,17,PI,self,true,24.)
	for side:float in [-1.,1.]:
		block(Vector3(x+side*1.24,.022,z-.73),Vector3(.115,.012,1.55),material,false)
	var station:Vector3=spec.checkpoint
	prop("signal_terminal",station+Vector3(-1.06,1.05,0),Vector3(.67,1.30,.49),PI)
	block(station+Vector3(-1.06,.44,0),Vector3(.59,.84,.43),"steel")
	sign_at("RECOVERY STATION",station+Vector3(0,2.25,.12),PI,tint)
	var console:Vector3=spec.terminal
	prop("Prop_Computer",console+Vector3(-.32,.23,.17),Vector3(.61,1.20,.56))
	block(console+Vector3(-.32,-.31,.17),Vector3(.58,.73,.51),"conduit")
	sign_at("LOCAL DISPATCH",console+Vector3(0,1.0,.23),PI,tint)
	build_reserve()
	var light:=OmniLight3D.new()
	light.position=door+Vector3(0,3.01,6.3)
	light.omni_range=13.5
	light.light_color=tint
	light.light_energy=1.17
	add_child(light)

func build_reserve()->void:
	var center:Vector3=spec.reward
	var west:=center.x-2.25
	var east:=minf(footprint.end.x-.52,center.x+2.05)
	var rear:=minf(footprint.end.y-.36,center.z+1.85)
	var front:=center.z-1.58
	for end in [front,rear]: wall_z(end,west,east,2.75)
	wall_x(east,front,rear,2.75)
	for band in [Vector2(front,center.z-1.12),Vector2(center.z+1.12,rear)]:
		wall_x(west,band.x,band.y,2.75)
	storage=StaticBody3D.new()
	storage.position=Vector3(west,0,center.z)
	add_child(storage)
	city.collider(storage,Vector3(.20,2.42,2.22),Vector3.UP*1.21)
	prop("Door_DarkMetal",Vector3.UP*1.21,Vector3(2.19,2.42,.20),PI*.5,storage)
	sign_at("RESERVE",Vector3(west-.21,2.58,center.z),-PI*.5,Color("#e8b791"))
	prop("Prop_Chest",center-Vector3.UP*.38,Vector3(1.1,.68,.66),PI)
	block(center+Vector3(0,-.40,.13),Vector3(.88,.64,.54),"steel")

func add_parking_marker(at:Vector3)->void:
	var anchor:=Marker3D.new()
	anchor.position=at
	anchor.set_meta(&"vehicle_class",&"utility")
	anchor.add_to_group(&"vehicle_spawn_marker")
	add_child(anchor)
	for offset in [-1.18,1.18]:
		block(at+Vector3(offset,.019,0),Vector3(.105,.012,5.2),"paint",false)

func update_near(player:Vector3,progress:int)->void:
	storage.visible=progress==0
	storage.collision_layer=1 if progress==0 else 0
	var at:=Vector2(player.x,player.z)
	if loaded_contents==null and footprint.grow(16.).has_point(at):
		loaded_contents=Node3D.new()
		add_child(loaded_contents)
		var door:Vector3=spec.door
		for i in range(3):
			var offset:=Vector3(-2.8 if i==1 else -6.1+i*5.4,.42,9.65)
			city.solid_kit("Prop_Crate4" if i!=1 else "Prop_PipeHolder",door+offset,Vector3(1.1,.82,.75),.30*i,loaded_contents)
		if code==&"freight":
			prop("cargo_A_packed",door+Vector3(-8.61,1.08,6.7),Vector3(3.15,2.11,2.49),.15,loaded_contents)
			prop("Column_MetalSupport",door+Vector3(8.72,2.32,3.92),Vector3(1.1,4.65,1.14),PI*.5,loaded_contents)
			sign_at("RIG 02  /  LOAD SUSPENDED",door+Vector3(7.9,3.26,4.79),PI,Color("#ffc48a"),loaded_contents)
		elif code==&"glassline":
			prop("WallAstra_Straight_Window",door+Vector3(-8.8,1.65,6.01),Vector3(2.45,2.90,.23),PI*.5,loaded_contents)
			prop("safehouse_relay",door+Vector3(7.66,.97,4.82),Vector3(2.31,1.93,1.38),-.32,loaded_contents)
			sign_at("OPTICAL BUS  /  AUTHORIZATION LAB",door+Vector3(-5.14,2.89,2.42),PI,Color("#b9dcff"),loaded_contents)
	elif loaded_contents!=null and not footprint.grow(24.).has_point(at):
		loaded_contents.queue_free()
		loaded_contents=null
