extends Node3D

@export var imported_meshes:Array[PackedScene]
var city:Node3D
var furnishings:Node3D
var local_guard:Node3D
var roof_guard:Node3D
var interior_area:=Rect2()
var barrier:StaticBody3D

func setup(owner_city: Node3D, inside:Rect2) -> void:
	city=owner_city
	interior_area=inside
	furnishings=Node3D.new()
	add_child(furnishings)

func block(at:Vector3, size:Vector3, finish:String, solid:=true, parent:Node3D=self) -> void:
	city.block(at,size,finish,solid,parent)

func prop(mesh:String, at:Vector3, size:Vector3, angle:=0., parent:Node3D=self) -> Node3D:
	return city.kit(mesh,at,size,angle,parent)

func sign_at(caption:String, at:Vector3, angle:=0., tint:=Color("#8af9de"), parent:Node3D=self) -> void:
	city.marker(caption,at,tint,21,angle,parent)

func wall_x(x:float, start:float, end:float, height:=3.5, finish:="steel") -> void:
	block(Vector3(x,height*.5,(start+end)*.5),Vector3(.38,height,end-start),finish)

func wall_z(z:float, start:float, end:float, height:=3.5, finish:="steel") -> void:
	block(Vector3((start+end)*.5,height*.5,z),Vector3(end-start,height,.38),finish)

func deck(rect:Rect2, finish:="pave", level:=0.) -> void:
	var center:=rect.get_center()
	block(Vector3(center.x,level-.15,center.y),Vector3(rect.size.x,.3,rect.size.y),finish)

func road_overlay(rect:Rect2,level:float)->void:
	var center:=rect.get_center()
	block(Vector3(center.x,level-.009,center.y),Vector3(rect.size.x,.018,rect.size.y),"road",false)

func stripe(rect:Rect2, finish:="paint") -> void:
	var center:=rect.get_center()
	block(Vector3(center.x,.012,center.y),Vector3(rect.size.x,.014,rect.size.y),finish,false)

func streetlamp(at:Vector3, facing:=0.) -> void:
	var end:=Vector3(.55,3.72,.18).rotated(Vector3.UP,facing)
	city.solid_kit("Column_Pipes",at+Vector3.UP*1.82,Vector3(.24,3.64,.22),facing,self)
	prop("Prop_Light_Wide",at+end,Vector3(.79,.22,.39),facing)
	block(at+end-Vector3.UP*.08,Vector3(.38,.07,.25),"amber",false)

func planted_seat(at:Vector3) -> void:
	block(at+Vector3.UP*.25,Vector3(2.05,.50,.75),"conduit")
	prop("Platform_DarkPlates",at+Vector3(0,.53,.24),Vector3(2.08,.12,.32))
	for x in [-.65,-.35,.17,.55]:
		var stem:=Node3D.new()
		stem.position=at+Vector3(x,.77,-.16)
		stem.rotation.z=x*.65
		add_child(stem)
		block(Vector3.ZERO,Vector3(.12,.57,.18),"leaf",false,stem)

func tower(at:Vector3, width:float, height:float, depth:float, warm:bool) -> void:
	block(at+Vector3.UP*height*.5,Vector3(width,height,depth),"plaster")
	prop("district_facade",at+Vector3(0,height*.52,depth*.45),Vector3(width*.97,height*.97,1.6))
	prop("Prop_Vent_Big",at+Vector3(0,height+.49,0),Vector3(width*.65,.98,depth*.51))
	for level in range(1,int(height/3.1)+1):
		var y:=level*3.05
		prop("WallAstra_Straight_Window",at+Vector3(0,y,-depth*.52),Vector3(width*.7,1.42,.20),PI)
		if warm:
			block(at+Vector3(0,y-.89,-depth*.5-.38),Vector3(width*.87,.21,.94),"steel",false)
			block(at+Vector3(width*.20,y-.62,-depth*.5-.85),Vector3(width*.3,.08,.12),"amber",false)
	block(at+Vector3(0,2.60,-depth*.50-.62),Vector3(width*.79,.19,1.37),"steel",false)
	if warm:
		prop("Prop_Locker",at+Vector3(-width*.27,1.02,-depth*.49),Vector3(.82,2.04,.49),PI)
		block(at+Vector3(0,2.52,-depth*.50-1.25),Vector3(width*.58,.06,.12),"amber",false)

func crash_vehicle(name:String, at:Vector3, size:Vector3, yaw:float) -> void:
	var collision:=StaticBody3D.new()
	collision.position=at
	collision.rotation.y=yaw
	collision.add_to_group(&"parked_vehicle")
	collision.add_to_group(&"environment_obstacle")
	collision.set_meta(&"impact_surface",&"vehicle")
	add_child(collision)
	prop(name,Vector3.UP*(size.y*.5),size,0.,collision)
	city.collider(collision,size*.91,Vector3.UP*(size.y*.47))

func portal_frame(at:Vector3, angle:=0., width:=3.0) -> void:
	prop("Door_Frame_A",at+Vector3.UP*1.46,Vector3(width,2.92,.24),angle)

func slope(start:Vector3, end:Vector3, width:float, rail:=true) -> void:
	var axis:=end-start
	var ramp:=Node3D.new()
	ramp.position=(start+end)*.5
	ramp.rotation.x=-atan2(axis.y,axis.z)
	add_child(ramp)
	var length:=axis.length()
	block(Vector3(0,-.10,0),Vector3(width,.20,length),"steel",true,ramp)
	# Stair nosings keep the slope readable while a continuous collider supports the capsule.
	for riser in range(1,ceili(length/.38)):
		block(Vector3(0,.013,-length*.5+riser*.38),Vector3(width-.15,.022,.032),"conduit",false,ramp)
	if rail:
		for x in [-width*.5,width*.5]:
			block(Vector3(x,.45,-.18),Vector3(.095,.9,length-.65),"conduit",true,ramp)
			block(Vector3(x,.91,-.18),Vector3(.072,.045,length-.65),"amber",false,ramp)

func update_interior(at:Vector3) -> void:
	if furnishings==null: return
	# Visual decoration stays out of distant render lists. Structural collision stays resident.
	furnishings.visible=interior_area.grow(10.).has_point(Vector2(at.x,at.z))

func place_rooftop_skyline(at:Vector3, color:String) -> void:
	for offset in [-8.,0.,9.]:
		var h:=9.5+absf(offset)*.69
		block(at+Vector3(offset,h*.5,0),Vector3(5.9,h,6.1),"conduit",false)
		block(at+Vector3(offset,h*.79,-3.07),Vector3(4.8,.15,.04),color,false)
