extends "res://world/district_geometry.gd"

const MAP=preload("res://world/expanse_layout.gd")
const FOUNDATION=preload("res://world/expanse_foundation.gd")
var cell:Vector2i
var rect:Rect2
var entries:Array[Dictionary]=[]
var key:String
var job:=0
var vegetation: RefCounted
var props:Array[Vector3]=[]
var reserve_at:=Vector3.INF

func prepare(owner_city:Node3D,coordinate:Vector2i,side:float,grove_art: RefCounted)->void:
	city=owner_city
	cell=coordinate
	key=MAP.cell_name(cell)
	rect=MAP.cell_rect(cell,side)
	reserve_at=MAP.field_site(cell,side)
	entries=MAP.parcels(cell,side)
	vegetation=grove_art
	name="Chunk_%s_%s" % [cell.x,cell.y]

func step_build()->bool:
	if job==0: build_street()
	elif job<=entries.size(): build_parcel(entries[job-1])
	else:
		plant_groves()
		if reserve_at.is_finite(): build_field_site()
		return true
	job+=1
	return false

func build_street()->void:
	var anchor:=rect.get_center()
	var water:=not MAP.land_at(anchor)
	if water: return
	var start:=rect.position
	var width:=rect.size.x
	var depth:=rect.size.y
	var rng:=RandomNumberGenerator.new()
	rng.seed=MAP.seed_for(cell)
	var stripes:Array[Transform3D]=[]
	if absf(start.x-3.25)<.1 or absf(start.x-195.25)<.1:
		for index in range(3,int(depth),8):
			var position_mark:=Vector3(start.x,.035,start.y+float(index))
			stripes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(.14,.018,3.9)),position_mark))
	if cell.x%2==0 and cell.y%2==0:
		var paved:=Vector3(start.x+width*.5,.014,start.y+2.2)
		block(paved,Vector3(width,.023,4.5),"road",false)
		var at:=paved+Vector3(width*.22,0,3.3)
		streetlamp(at)
		if not MAP.reserve(Vector2(at.x,at.z)): planted_seat(at+Vector3(-3.,-.008,2.7))
	if not stripes.is_empty():
		var mark:=BoxMesh.new()
		mark.size=Vector3.ONE
		mark.material=city.materials.paint
		FOUNDATION.batch(self,mark,stripes)

func build_parcel(parcel:Dictionary)->void:
	var at:Vector2=parcel.at
	var variant:int=parcel.variant
	if parcel.type==&"grove":
		props.append(Vector3(at.x,0,at.y))
		return
	var ht:float=parcel.height
	var center:=Vector3(at.x,0,at.y)
	var extent:=MAP.parcel_extent(parcel)
	var district:=MAP.area_for(at)
	if district in [&"freightbelt",&"riverfront"] and variant<3:
		var size:=Vector3(extent.x,ht,extent.y)
		block(center+Vector3.UP*ht*.5,size,"conduit")
		prop("basemodule_garage",center+Vector3(0,ht*.43,-size.z*.49),Vector3(size.x*.83,ht*.79,1.22),PI)
		city.solid_kit("containers_C",center+Vector3(0,.70,-size.z*.68),Vector3(3.6,1.4,1.41),.06,self)
	elif variant==3 or district==&"researchbelt":
		tower(center,extent.x,ht+3.0,extent.y,false)
	else:
		var angle:=PI*.5 if variant==2 else PI
		var size:=Vector3(extent.x,ht,extent.y)
		block(center+Vector3.UP*ht*.5,size,"plaster")
		prop("district_facade",center+Vector3(0,ht*.51,-size.z*.49),Vector3(size.x,ht,1.28),angle)
		prop("Prop_Vent_Big",center+Vector3(1,ht+.26,0),Vector3(2.3,.54,1.08))

func plant_groves()->void:
	if props.is_empty(): return
	var transforms:Array[Transform3D]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=MAP.seed_for(cell)+515
	var grove := StaticBody3D.new()
	grove.name="GroveTrunks"
	grove.set_meta(&"impact_surface",&"wood")
	grove.add_to_group(&"environment_obstacle")
	add_child(grove)
	var rocks: Array[Transform3D]=[]
	var understory: Array[Transform3D]=[]
	for trunk in props:
		var rock_at:=trunk+Vector3(1.8,.29,-2.3)
		if eligible_prop(rock_at):
			var rock_size:=Vector3(1.4,.88,1.06)
			rocks.append(Transform3D(Basis(Vector3.UP,.32).scaled(rock_size),rock_at))
			city.obstacle(self,rock_at,rock_size*Vector3(.75,.86,.72),&"stone",.32)
		for index in range(5):
			var size:=rng.randf_range(3.0,7.6)
			var at:=trunk+Vector3(rng.randf_range(-5.,5.),0,rng.randf_range(-5.,5.))
			var yaw:=rng.randf_range(0.,TAU)
			if not eligible_prop(at): continue
			transforms.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size),at))
			var trunk_shape:=CylinderShape3D.new()
			trunk_shape.radius=size*.043
			trunk_shape.height=size*.57
			var hit:=CollisionShape3D.new()
			hit.position=at+Vector3.UP*trunk_shape.height*.5
			hit.shape=trunk_shape
			grove.add_child(hit)
			var fern_at:=at+Vector3(1.12,.02,-.81).rotated(Vector3.UP,yaw)
			if index%2==0 and eligible_prop(fern_at):
				understory.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*.15),fern_at))
	if not transforms.is_empty(): vegetation.plant(self,transforms,understory,posmod(cell.x+cell.y,2),int(city.choices[&"Vegetation"]) if city.mobile_session else city.lighting_quality,city.mobile_session)
	else: grove.queue_free()
	if not rocks.is_empty():
		var rock:=SphereMesh.new()
		rock.radius=.5
		rock.height=1.
		rock.radial_segments=6
		rock.rings=3
		rock.material=city.materials.basin_north
		FOUNDATION.batch(self,rock,rocks)

func eligible_prop(at: Vector3) -> bool:
	var point:=Vector2(at.x,at.z)
	return rect.grow(-.6).has_point(point) and MAP.land_at(point) and not MAP.reserve(point)


func build_field_site()->void:
	prop("Prop_Chest",reserve_at+Vector3.UP*.43,Vector3(.95,.86,.72),.15)
	block(reserve_at+Vector3.UP*.40,Vector3(.91,.79,.67),"steel")
	prop("Prop_AccessPoint",reserve_at+Vector3(0,.83,1.14),Vector3(.59,1.66,.53),PI)
	sign_at("FIELD RESERVE",reserve_at+Vector3(0,1.64,.26),PI,Color("#eda778"))
	if cell.y%2==0:
		crash_vehicle("cyberpunk-motorcycle",reserve_at+Vector3(2.86,0,3.09),Vector3(.87,1.22,2.15),.58)
