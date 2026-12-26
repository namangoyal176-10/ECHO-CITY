extends RefCounted

const CONCRETE=preload("res://assets/market_renewal/concrete_floor_diffuse.jpg")
const CONCRETE_NORMAL=preload("res://assets/market_renewal/concrete_floor_nor_gl.jpg")
const CONCRETE_ARM=preload("res://assets/market_renewal/concrete_floor_arm.jpg")
const BRICK=preload("res://assets/market_renewal/red_brick_03_diffuse.jpg")
const BRICK_NORMAL=preload("res://assets/market_renewal/red_brick_03_nor_gl.jpg")
const BRICK_ARM=preload("res://assets/market_renewal/red_brick_03_arm.jpg")
const PLANTERS:=[Rect2(-4.8,34.9,2.0,4.2),Rect2(-4.8,46.8,2.0,3.0),Rect2(7.4,53.7,2.5,2.7)]
const MARKET_ROADS:=[Rect2(-.55,19,7.8,53.),Rect2(-16,29.6,40.,4.80),Rect2(-14,49.1,37.9,4.55)]
const DEPOT:=Rect2(10.25,40.,11.5,10.)
const WAREHOUSE:=Rect2(10.79,57.1,5.4,5.85)
const MEDICAL:=Vector3(5.82,.72,38.7)

static func material(diffuse:Texture2D,normal:Texture2D,packed:Texture2D,repeat:float,tint:Color) -> ORMMaterial3D:
	var surface:=ORMMaterial3D.new()
	surface.albedo_texture=diffuse
	surface.normal_enabled=true
	surface.normal_texture=normal
	surface.normal_scale=.73
	surface.orm_texture=packed
	surface.albedo_color=tint
	surface.uv1_triplanar=true
	surface.uv1_world_triplanar=true
	surface.uv1_scale=Vector3.ONE/repeat
	surface.uv1_triplanar_sharpness=5.
	surface.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return surface

static func install_materials(city:Node3D) -> void:
	if city.materials.has("market_masonry"): return
	city.materials.market_masonry=material(BRICK,BRICK_NORMAL,BRICK_ARM,3.4,Color("#bba490"))
	city.materials.market_concrete=material(CONCRETE,CONCRETE_NORMAL,CONCRETE_ARM,3.1,Color("#c1cad0"))
	city.finish("market_cladding",Color("#42616d"),.58,.34,"metal_plate",Vector2(3,2))
	city.finish("market_safety",Color("#d89654"),.67,.08)
	city.finish("market_soil",Color("#3d4131"),.97)

static func blocks(section:Node3D) -> void:
	for block:Dictionary in [
		{"at":Vector3(-9.3,0,23.4),"width":8.0,"depth":6.9,"height":9.8,"kind":0},
		{"at":Vector3(-10.2,0,42.0),"width":8.1,"depth":7.1,"height":13.5,"kind":1},
		{"at":Vector3(-10.2,0,59.3),"width":8.8,"depth":7.1,"height":7.9,"kind":2},
		{"at":Vector3(18.9,0,65.7),"width":7.2,"depth":7.6,"height":10.6,"kind":1},
	]:
		service_block(section,block.at,block.width,block.depth,block.height,block.kind)
	warehouse(section)

static func service_block(section:Node3D,at:Vector3,width:float,depth:float,height:float,kind:int) -> void:
	var shell:="market_masonry" if kind!=1 else "market_cladding"
	var facing:=1. if at.x<0. else -1.
	var front:=at+Vector3(facing*width*.50,0.,0.)
	section.block(at+Vector3.UP*1.43,Vector3(width,2.86,depth),"market_concrete")
	var slab:=height-2.86
	section.block(at+Vector3(0,2.86+slab*.5,0),Vector3(width,slab,depth),shell)
	section.block(at+Vector3.UP*2.92,Vector3(width+.32,.16,depth+.24),"conduit",false)
	var yaw:=-PI*.5 if facing>0. else PI*.5
	var fore:=Vector3(facing,0.,0.)
	if kind==0:
		section.prop("WallAstra_Straight_Window",front+Vector3(0,5.42,0)+fore*.04,Vector3(5.65,3.05,.33),yaw)
		section.prop("WallWindow_Straight",front+Vector3(0,8.0,.8)+fore*.05,Vector3(2.95,1.5,.32),yaw)
	elif kind==1:
		for level in range(3):
			section.prop("WallAstra_Straight_Flat_Window",front+Vector3(0,4.35+level*2.91,0)+fore*.065,Vector3(5.8,1.75,.31),yaw)
			section.block(front+fore*.22+Vector3(0,3.47+level*2.91,0),Vector3(.48,.14,6.23),"market_safety",false)
	else:
		for side in [-1.,1.]:
			section.prop("TopWindow_Straight",front+Vector3(0,5.96,side*1.66)+fore*.07,Vector3(2.9,1.73,.38),yaw)
			section.prop("Column_Pipes",front+Vector3(0,2.95,side*2.81)+fore*.19,Vector3(.29,5.9,.39),yaw)
	section.block(at+Vector3.UP*(height+.15),Vector3(width+.35,.30,depth+.30),"conduit",false)
	section.prop("Prop_Vent_Big",at+Vector3(.72,height+.61,-.9),Vector3(2.65,.96,2.1),yaw)
	section.prop("Door_DarkMetal",front+Vector3(0,1.49,kind-1.)+fore*.04,Vector3(2.15,2.76,.20),yaw)
	section.block(front+Vector3(0,3.21,kind-1.)+fore*.43,Vector3(1.03,.17,3.13),"conduit",false)

static func warehouse(section:Node3D) -> void:
	var mid:=WAREHOUSE.get_center()
	var floor_y:=.025
	section.deck(WAREHOUSE,"market_concrete",floor_y)
	section.wall_x(WAREHOUSE.position.x,WAREHOUSE.position.y,WAREHOUSE.end.y,3.6,"market_masonry")
	section.wall_x(WAREHOUSE.end.x,WAREHOUSE.position.y,WAREHOUSE.end.y,3.6,"market_masonry")
	section.wall_z(WAREHOUSE.end.y,WAREHOUSE.position.x,WAREHOUSE.end.x,3.6,"market_cladding")
	section.wall_z(WAREHOUSE.position.y,WAREHOUSE.position.x,mid.x-1.43,3.6,"market_masonry")
	section.wall_z(WAREHOUSE.position.y,mid.x+1.43,WAREHOUSE.end.x,3.6,"market_masonry")
	section.block(Vector3(mid.x,3.26,WAREHOUSE.position.y),Vector3(3.1,.63,.34),"conduit")
	section.block(Vector3(mid.x,3.64,mid.y),Vector3(5.67,.28,6.0),"market_cladding")
	section.portal_frame(Vector3(mid.x,0.,WAREHOUSE.position.y-.24),PI,2.86)
	section.sign_at("07 / SERVICE WAREHOUSE",Vector3(mid.x,3.12,WAREHOUSE.position.y-.28),PI,Color("#f6d28c"))
	section.prop("Prop_Fan_Small",Vector3(mid.x,2.56,WAREHOUSE.end.y-.20),Vector3(1.25,1.25,.21),PI)
	section.city.solid_kit("Prop_Crate_Tarp",Vector3(WAREHOUSE.position.x+.7,.39,WAREHOUSE.end.y-1.3),Vector3(.93,.78,.81),.07,section)
	section.city.solid_kit("Prop_PipeHolder",Vector3(WAREHOUSE.end.x-.55,1.0,WAREHOUSE.end.y-1.08),Vector3(.70,2.0,.55),0.,section)
	section.city.lamp(Vector3(mid.x,3.31,mid.y),Vector3(mid.x,.30,mid.y+.6),Color("#ffc18b"),1.05,false)
	section.city.local_footprints.append(WAREHOUSE)

static func depot(section:Node3D) -> void:
	section.city.local_footprints.append(DEPOT)
	for frame_z:float in [40.45,44.1,48.7]:
		for x:float in [10.55,21.44]:
			section.prop("Column_MetalSupport",Vector3(x,2.67,frame_z),Vector3(.34,5.25,.29))
		section.block(Vector3(16.0,5.04,frame_z),Vector3(11.5,.30,.34),"market_cladding",false)
	for side in [-1.,1.]:
		var panel:=Node3D.new()
		section.add_child(panel)
		panel.position=Vector3(16.+side*2.88,6.06,45.)
		panel.rotation.z=-side*.155
		section.block(Vector3.ZERO,Vector3(5.99,.20,10.5),"market_cladding",false,panel)
	section.prop("Prop_Vent_Big",Vector3(12.27,6.21,47.4),Vector3(1.77,.65,2.16))
	section.prop("TopWindow_Straight",Vector3(16,5.92,39.72),Vector3(5.4,.55,.18),PI)
	section.prop("Prop_Fan_Small",Vector3(20.07,3.79,49.74),Vector3(.97,.97,.17),PI)
	section.city.lamp(Vector3(15.95,4.68,41.4),Vector3(15.8,1.04,44.3),Color("#ffd6a5"),1.40,false)
	section.city.lamp(Vector3(17.28,4.84,48.8),Vector3(16.2,1.05,46.0),Color("#9bdded"),1.03,false)

static func plaza(section:Node3D) -> void:
	section.block(Vector3(8.02,.019,41.30),Vector3(3.34,.017,12.2),"market_concrete",false)
	var curb:=Rect2(7.0,39.1,2.88,5.50)
	var mid:=curb.get_center()
	section.block(Vector3(mid.x,.026,mid.y),Vector3(curb.size.x,.044,curb.size.y),"market_concrete",false)
	section.city.solid_kit("Prop_Crate_Tarp",Vector3(8.12,.50,40.92),Vector3(1.22,1.06,1.14),.12,section)
	section.city.solid_kit("WallBand_Straight_Broken",Vector3(8.97,.54,46.52),Vector3(1.19,1.07,.67),.1,section,&"stone")
	section.city.solid_kit("Prop_Crate4",MEDICAL-Vector3.UP*.34,Vector3(.68,.72,.61),.17,section)
	section.sign_at("MARKET AID",MEDICAL+Vector3(0,.76,-.14),PI,Color("#f6ca82"))
	section.prop("Prop_Rail_4",Vector3(7.25,.61,47.90),Vector3(1.22,.97,.24),PI*.5)
	for at:Vector2 in [Vector2(-3.65,34.4),Vector2(-3.65,46.0),Vector2(8.05,53.1)]:
		section.block(Vector3(at.x,.036,at.y),Vector3(1.56,.017,.71),"market_safety",false)
	for plot:Rect2 in PLANTERS:
		var at:=plot.get_center()
		section.block(Vector3(at.x,.18,at.y),Vector3(plot.size.x,.36,plot.size.y),"market_concrete")
		section.block(Vector3(at.x,.364,at.y),Vector3(plot.size.x-.14,.019,plot.size.y-.14),"market_soil",false)
		section.prop("Fern_1",Vector3(at.x,.70,at.y-.53),Vector3(.72,.66,.68),.3)
		grass(section,plot)
	section.prop("Pine_3",Vector3(-3.92,2.67,47.47),Vector3(2.38,4.6,2.24),.33)
	section.city.obstacle(section,Vector3(-3.92,1.29,47.47),Vector3(.27,2.5,.27),&"wood")
	section.prop("Pine_1",Vector3(8.74,2.08,55.02),Vector3(1.89,3.45,1.8),2.36)
	section.city.obstacle(section,Vector3(8.74,1.07,55.02),Vector3(.21,2.1,.21),&"wood")

static func grass(section:Node3D,plot:Rect2) -> void:
	var blade:=SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in [Vector3.RIGHT,Vector3.FORWARD]:
		for point in [-axis*.11,axis*.11,Vector3(.08,.34,.03)]:
			blade.add_vertex(point)
	blade.generate_normals()
	var finish:=StandardMaterial3D.new()
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	finish.albedo_color=Color("#708655")
	finish.roughness=.98
	blade.set_material(finish)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=blade.commit()
	batch.instance_count=22
	var rng:=RandomNumberGenerator.new()
	rng.seed=roundi(plot.position.y*203.)
	for index in batch.instance_count:
		var point:=plot.position+Vector2(rng.randf_range(.12,plot.size.x-.12),rng.randf_range(.14,plot.size.y-.14))
		var basis:=Basis(Vector3.UP,rng.randf_range(0.,TAU)).scaled(Vector3.ONE*rng.randf_range(.50,1.15))
		batch.set_instance_transform(index,Transform3D(basis,Vector3(point.x,.38,point.y)))
	var patch:=MultiMeshInstance3D.new()
	patch.multimesh=batch
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.visibility_range_end=38.
	section.add_child(patch)
