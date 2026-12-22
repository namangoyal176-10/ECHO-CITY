extends RefCounted

const MAP=preload("res://world/expanse_layout.gd")
const DISTANT_PINE=preload("res://assets/expanse/pine.glb")

static func slab(city,parent:Node3D,rectangle:Rect2,level:float,finish:String,solid:=true)->void:
	var center:=rectangle.get_center()
	city.block(Vector3(center.x,level-.23,center.y),Vector3(rectangle.size.x,.46,rectangle.size.y),finish,solid,parent)

static func build(city,parent:Node3D)->void:
	var bounds:Rect2=MAP.BOUNDS
	var south:=MAP.RIVER_SOUTH
	var north:=MAP.RIVER_NORTH
	city.finish("basin_south",Color("#606571"),.88,.03,"worn_concrete_floor",Vector2.ONE*70.)
	var soil:=StandardMaterial3D.new()
	soil.albedo_texture=preload("res://assets/art6/ashwood_soil.jpg")
	soil.normal_texture=preload("res://assets/art6/ashwood_normal.jpg")
	soil.normal_enabled=true
	soil.normal_scale=.46
	soil.roughness=.94
	soil.uv1_triplanar=true
	soil.uv1_world_triplanar=true
	soil.uv1_scale=Vector3.ONE*.43
	city.materials.basin_north=soil
	city.materials.arterial=city.RELAY_ART.road_finish(Color("#8996a6"),2.8)
	var canal:=ShaderMaterial.new()
	canal.shader=preload("res://environments/floodline_water.gdshader")
	city.materials.canal=canal
	city.finish("edge_rock",Color("#56646c"),.94)
	city.finish("horizon_land",Color("#414c4e"),.96)
	city.finish("horizon_ridge",Color("#38474c"),.94)
	var cut:Rect2=MAP.UNDERPASS
	for patch in [
		Rect2(bounds.position.x,bounds.position.y,cut.position.x-bounds.position.x,south-bounds.position.y),
		Rect2(cut.end.x,bounds.position.y,bounds.end.x-cut.end.x,south-bounds.position.y),
		Rect2(cut.position.x,bounds.position.y,cut.size.x,cut.position.y-bounds.position.y),
		Rect2(cut.position.x,cut.end.y,cut.size.x,south-cut.end.y),
	]:
		slab(city,parent,patch,0.,"basin_south")
	build_underpass(city,parent)
	slab(city,parent,Rect2(bounds.position.x,north,bounds.size.x,bounds.end.y-north),0.,"basin_north")
	slab(city,parent,Rect2(bounds.position.x,south,bounds.size.x,north-south),-2.4,"canal",false)
	slab(city,parent,MAP.WALK,0.,"pave")
	slab(city,parent,Rect2(-2.31,72.42,11.12,1.4),0.,"arterial")
	for x:float in MAP.BRIDGES:
		for ends in [Vector2(bounds.position.y,south),Vector2(north,bounds.end.y)]:
			slab(city,parent,Rect2(x-5.,ends.x,10.,ends.y-ends.x),.021,"arterial",false)
		slab(city,parent,Rect2(x-5.65,south-.18,11.3,north-south+.36),0.,"steel")
		for side in [-1,1]:
			var at:=Vector3(x+side*5.54,.78,(south+north)*.5)
			city.block(at,Vector3(.21,1.56,north-south+.50),"conduit",true,parent)
			city.block(at+Vector3.UP*.81,Vector3(.22,.065,north-south),"cyan",false,parent)
		for z in [south-2.,north+2.]:
			signed_portal(city,parent,Vector3(x,0.,z),11.3,"FLOODLINE SPAN",z<south)
	for z:float in [137.,329.,521.]:
		slab(city,parent,Rect2(bounds.position.x,z-3.5,bounds.size.x,7.),.022,"arterial",false)
	for x in [bounds.position.x+.20,bounds.end.x-.20]:
		for limits in [Vector2(bounds.position.y,south),Vector2(north,bounds.end.y)]:
			city.block(Vector3(x,1.7,(limits.x+limits.y)*.5),Vector3(.4,3.4,limits.y-limits.x),"edge_rock",true,parent)
	for z in [bounds.position.y+.13,bounds.end.y-.14]:
		for span in (split_at([MAP.ENTRY.x,-34.0],[11.,16.]) if z<90. else [Vector2(bounds.position.x,bounds.end.x)]):
			city.block(Vector3((span.x+span.y)*.5,1.72,z),Vector3(span.y-span.x,3.44,.34),"edge_rock" if z>90. else "plaster",true,parent)
	for z:float in [south-.17,north+.17]:
		for span:Vector2 in split_at(MAP.BRIDGES,[11.5,11.5]):
			city.block(Vector3((span.x+span.y)*.5,1.28,z),Vector3(span.y-span.x,2.56,.34),"steel",true,parent)
	for x in [MAP.WALK.position.x+.17,MAP.WALK.end.x-.17]:
		city.block(Vector3(x,1.2,56.36),Vector3(.33,2.4,33.55),"conduit",true,parent)
	for z in [132.,325.,517.,776.]:
		city.marker("ASHWOOD  NORTH  /  TRANSIT SPINE",Vector3(3.25,3.95,z),Color("#bdeedd"),24,PI,parent)
	city.marker("LANTERN PEDESTRIAN LINK",Vector3(-33.9,2.95,75.1),Color("#fac991"),23,0.,parent)
	for x in MAP.BRIDGES:
		city.marker("ASHWOOD TRAIL END",Vector3(x,3.1,bounds.end.y-1.2),Color("#fbd8ac"),25,PI,parent,true,45.)
	for z in [137.,329.,521.]:
		for x in [bounds.position.x+1.28,bounds.end.x-1.28]:
			city.marker("BASIN EDGE",Vector3(x,2.71,z),Color("#fbd8ac"),23,-PI*.5 if x>0. else PI*.5,parent,true,34.)
	build_road_edges(city,parent)
	build_skyline(city,parent)
	build_horizon(city,parent)

static func build_underpass(city,parent:Node3D)->void:
	var corridor:=preload("res://world/district_geometry.gd").new()
	parent.add_child(corridor)
	corridor.city=city
	corridor.slope(Vector3(-40.,.014,346.11),Vector3(-40.,-2.57,355.3),9.8,false)
	corridor.slope(Vector3(-40.,-2.57,372.5),Vector3(-40.,.014,381.89),9.8,false)
	slab(city,parent,Rect2(-45.0,355.18,10.,17.52),-2.565,"steel")
	for x in [-44.88,-35.12]:
		city.block(Vector3(x,-.83,364.),Vector3(.24,3.65,35.8),"plaster",true,parent)
	slab(city,parent,Rect2(-44.88,358.0,9.76,12.35),.055,"conduit")
	for z in [358.1,362.2,366.4,370.2]:
		city.block(Vector3(-40.,-.41,z),Vector3(8.6,.095,.14),"cyan",false,parent)
	for z in [344.9,382.9]:
		signed_portal(city,parent,Vector3(-40.,0.,z),10.3,"FLOODLINE SERVICE CULVERT",z<350.)

static func signed_portal(city,parent:Node3D,at:Vector3,width:float,caption:String,south_face:bool)->void:
	var face:=-1. if south_face else 1.
	for side in [-1.,1.]:
		var post:=at+Vector3(side*(width*.5-.12),1.67,0.)
		city.block(post,Vector3(.20,3.34,.25),"conduit",false,parent)
		city.obstacle(parent,post,Vector3(.20,3.34,.25),&"metal")
	city.block(at+Vector3(0.,3.31,0.),Vector3(width,.18,.25),"conduit",false,parent)
	city.block(at+Vector3(0.,3.12,0.),Vector3(minf(width-.4,caption.length()*.16+.37),.38,.15),"steel",false,parent)
	city.marker(caption,at+Vector3(0.,3.12,.093*face),Color("#a8eeea"),24,PI if south_face else 0.,parent,true)

static func split_at(openings:Array,widths:Array)->Array[Vector2]:
	var spans:Array[Vector2]=[]
	var slots:Array[Vector2]=[]
	for i in range(openings.size()):
		slots.append(Vector2(openings[i]-widths[i]*.5,openings[i]+widths[i]*.5))
	slots.sort_custom(func(a:Vector2,b:Vector2): return a.x<b.x)
	var start:float=MAP.BOUNDS.position.x
	for slot in slots:
		spans.append(Vector2(start,slot.x))
		start=slot.y
	spans.append(Vector2(start,MAP.BOUNDS.end.x))
	return spans

static func build_road_edges(city: Node3D, parent: Node3D) -> void:
	var paint:=BoxMesh.new()
	paint.size=Vector3.ONE
	paint.material=city.materials.paint
	var marks: Array[Transform3D]=[]
	for x:float in MAP.BRIDGES:
		for side:float in [-1.,1.]:
			for z:float in [75.,136.,325.,475.,516.,770.,978.]:
				for offset:float in [0.,2.6,5.2]:
					marks.append(Transform3D(Basis.IDENTITY.scaled(Vector3(.12,.007,1.32)),Vector3(x+side*4.51,.035,z+offset)))
	batch(parent,paint,marks)

static func build_skyline(city,parent:Node3D)->void:
	var boxes:Array[Transform3D]=[]
	var random:=RandomNumberGenerator.new()
	random.seed=MAP.SEED
	for index in range(58):
		var along:=MAP.BOUNDS.position+Vector2(index*17.1,1054.-MAP.BOUNDS.position.y)
		var at:=Vector2(along.x,along.y+random.randf_range(0.,36.))
		if index%2==0: at=Vector2(MAP.BOUNDS.position.x-33.-random.randf_range(0.,26.),100.+index*16.4)
		else:
			if index%3==0: at=Vector2(MAP.BOUNDS.end.x+30.,100.+index*16.4)
		var height:=random.randf_range(11.,33.)
		boxes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(random.randf_range(8.,15.),height,random.randf_range(8.,14.))),Vector3(at.x,height*.5,at.y)))
	var unit:=BoxMesh.new()
	unit.size=Vector3.ONE
	unit.material=city.materials.conduit
	batch(parent,unit,boxes,false)

static func build_horizon(city: Node3D, parent: Node3D) -> void:
	var landscape:=Node3D.new()
	landscape.name="DecorativeHorizon"
	parent.add_child(landscape)
	var bounds:=MAP.BOUNDS
	var skirt:=135.
	# The terrain ring stays outside the playable land, river and culvert.
	for side in [bounds.position.x-skirt,bounds.end.x]:
		for span in [Vector2(bounds.position.y,MAP.RIVER_SOUTH),Vector2(MAP.RIVER_NORTH,bounds.end.y)]:
			slab(city,landscape,Rect2(side,span.x,skirt,span.y-span.x),-.23,"horizon_land",false)
		slab(city,landscape,Rect2(side,MAP.RIVER_SOUTH,skirt,MAP.RIVER_NORTH-MAP.RIVER_SOUTH),-2.4,"canal",false)
	slab(city,landscape,Rect2(bounds.position.x-skirt,bounds.end.y,bounds.size.x+2.*skirt,skirt),-.23,"horizon_land",false)
	for limits in [Vector2(bounds.position.x-skirt,-65.),Vector2(33.,bounds.end.x+skirt)]:
		slab(city,landscape,Rect2(limits.x,bounds.position.y-90.,limits.y-limits.x,90.),-.23,"horizon_land",false)

	var random:=RandomNumberGenerator.new()
	random.seed=MAP.SEED+23
	var hill:=SphereMesh.new()
	hill.radial_segments=9
	hill.rings=4
	hill.material=city.materials.horizon_ridge
	var hills: Array[Transform3D]=[]
	var trees: Array[Transform3D]=[]
	for index in range(28):
		var z:=bounds.position.y+16.+index*34.
		if z<MAP.RIVER_SOUTH-15. or z>MAP.RIVER_NORTH+15.:
			for side in [-1.,1.]:
				var edge:=bounds.position.x if side<0. else bounds.end.x
				var width:=random.randf_range(38.,65.)
				var height:=random.randf_range(9.,27.)
				hills.append(Transform3D(Basis.IDENTITY.scaled(Vector3(width,height,width*.86)),Vector3(edge+side*(width*.54+4.),-2.,z)))
				if z>650.:
					for tree in range(3):
						trees.append(pine_at(random,Vector3(edge+side*(10.+tree*4.),-.20,z+tree*7.)))
	for index in range(20):
		var x:=bounds.position.x+25.+index*48.
		var width:=random.randf_range(52.,96.)
		hills.append(Transform3D(Basis.IDENTITY.scaled(Vector3(width,random.randf_range(12.,34.),width*.81)),Vector3(x,-3.,bounds.end.y+49.)))
		for tree in range(6):
			trees.append(pine_at(random,Vector3(x+random.randf_range(-17.,17.),-.22,bounds.end.y+random.randf_range(6.,25.))))
	batch(landscape,hill,hills)
	var pine_root:=DISTANT_PINE.instantiate()
	var pine: Mesh=pine_root.find_children("*","MeshInstance3D",true,false).front().mesh
	pine_root.free()
	batch(landscape,pine,trees)

static func pine_at(random: RandomNumberGenerator, at: Vector3) -> Transform3D:
	var height:=random.randf_range(2.6,6.1)
	return Transform3D(Basis(Vector3.UP,random.randf_range(0.,TAU)).scaled(Vector3.ONE*height),at)

static func batch(parent:Node3D,mesh:Mesh,transforms:Array[Transform3D],shadows:=false)->MultiMeshInstance3D:
	var data:=MultiMesh.new()
	data.transform_format=MultiMesh.TRANSFORM_3D
	data.mesh=mesh
	data.instance_count=transforms.size()
	for i in range(transforms.size()): data.set_instance_transform(i,transforms[i])
	var instance:=MultiMeshInstance3D.new()
	instance.multimesh=data
	if not shadows: instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
