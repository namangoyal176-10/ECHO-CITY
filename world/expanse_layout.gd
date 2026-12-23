extends RefCounted

# World-space meters. Extents are independent of chunk size.
const ORIGIN:=Vector2(-444.75,73.)
const SIZE:=Vector2(960,960)
const BOUNDS:=Rect2(ORIGIN,SIZE)
const UNDERPASS:=Rect2(-45.,346.,10.,36.)
const WALK:=Rect2(-41.2,39.6,14.4,34.5)
const ENTRY:=Vector3(3.25,.03,73.01)
const WALK_EXIT:=Vector3(-34.,.03,40.02)
const RIVER_SOUTH:=393.
const RIVER_NORTH:=457.
const BRIDGES:=[3.25,195.25]
const SEED:=831741
const HUBS:={
	&"freight":{
		"name":"Bastion Freightworks", "door":Vector3(27,0,147),
		"checkpoint":Vector3(18,.05,141), "terminal":Vector3(24,.72,153.3),
		"reward":Vector3(36,.72,156.1), "finish":"amber"},
	&"floodline":{
		"name":"Floodline Pump Station", "door":Vector3(-22,0,356),
		"checkpoint":Vector3(-13,.05,349), "terminal":Vector3(-26,.75,363),
		"reward":Vector3(-20,.74,366.3), "finish":"cyan"},
	&"glassline":{
		"name":"Glassline Research Annex", "door":Vector3(-38,0,543),
		"checkpoint":Vector3(-25,.05,535), "terminal":Vector3(-41,.76,549),
		"reward":Vector3(-33,.72,553), "finish":"cyan"},
}
const DISTRICTS:={
	&"southgrid":"South Grid",
	&"freightbelt":"Freight Belt",
	&"riverfront":"Floodline Riverfront",
	&"researchbelt":"Glassline Corridor",
	&"outskirts":"Ashwood Outskirts",
}

static func area_for(point:Vector2)->StringName:
	if WALK.has_point(point): return &"southgrid"
	if not BOUNDS.has_point(point): return &""
	if point.y<202.: return &"southgrid"
	if point.y<337.: return &"freightbelt"
	if point.y<488.: return &"riverfront"
	if point.y<713.: return &"researchbelt"
	return &"outskirts"

static func on_bridge(point:Vector2)->bool:
	for x:float in BRIDGES:
		if absf(point.x-x)<5.7: return true
	return false

static func valid(at:Vector3)->bool:
	var point:=Vector2(at.x,at.z)
	var lowest:float=-3.4 if UNDERPASS.grow(.5).has_point(point) else -1.20
	if area_for(point)==&"" or at.y<lowest or at.y>40.: return false
	return point.y<RIVER_SOUTH or point.y>=RIVER_NORTH or on_bridge(point)

static func cell_for(point:Vector2,size:float)->Vector2i:
	return Vector2i(((point-ORIGIN)/size).floor())

static func cell_rect(cell:Vector2i,size:float)->Rect2:
	return Rect2(ORIGIN+Vector2(cell)*size,Vector2(size,size)).intersection(BOUNDS)

static func cell_name(cell:Vector2i)->String:
	return "%d,%d" % [cell.x,cell.y]

static func seed_for(cell:Vector2i)->int:
	return SEED+cell.x*73856093+cell.y*19349663

static func land_at(point:Vector2)->bool:
	return BOUNDS.has_point(point) and (point.y<RIVER_SOUTH-2. or point.y>RIVER_NORTH+2.)

static func reserve(point:Vector2)->bool:
	if UNDERPASS.grow(11.).has_point(point) or Rect2(39.,135.,18.,21.).has_point(point): return true
	for hub in HUBS.values():
		var at:Vector3=hub.door
		if point.distance_to(Vector2(at.x,at.z+3))<22.: return true
	return absf(point.x-3.25)<13. or absf(point.x-195.25)<12. or absf(point.y-137.)<9. or absf(point.y-329.)<9. or absf(point.y-521.)<9.

static func parcels(cell:Vector2i,size:float)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var box:=cell_rect(cell,size)
	if box.size.x<24. or box.size.y<24.: return result
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_for(cell)
	var neighborhood:=area_for(box.get_center())
	var candidates:=[Vector2(.28,.29),Vector2(.72,.31),Vector2(.28,.72),Vector2(.73,.71)]
	if neighborhood in [&"southgrid",&"researchbelt"]:
		candidates.append_array([Vector2(.50,.27),Vector2(.49,.73)])
	for fraction in candidates:
		var point:Vector2=box.position+box.size*fraction+Vector2(rng.randf_range(-2.6,2.6),rng.randf_range(-2.6,2.6))
		var height:=rng.randf_range(6.,16.)
		var style:=rng.randi_range(0,3)
		if not land_at(point) or reserve(point): continue
		if neighborhood==&"outskirts" or (neighborhood==&"riverfront" and style!=0):
			result.append({"at":point,"type":&"grove","height":rng.randf_range(4.,8.),"variant":style})
		else:
			result.append({"at":point,"type":&"structure","height":height if neighborhood!=&"freightbelt" else height*.59,"variant":style})
	return result

static func field_site(cell:Vector2i,side:float)->Vector3:
	var box:=cell_rect(cell,side)
	if box.size.x<27. or box.size.y<27. or cell.y<4 or posmod(seed_for(cell),11)!=3: return Vector3.INF
	var point:=box.position+box.size*Vector2(.12,.49)
	if not land_at(point) or reserve(point): return Vector3.INF
	return Vector3(point.x,0,point.y)

static func field_key(cell:Vector2i)->StringName:
	return StringName("field:"+cell_name(cell))

static func parcel_extent(parcel:Dictionary)->Vector2:
	if parcel.type==&"grove": return Vector2(12.,12.)
	var district:=area_for(parcel.at)
	var variant:int=parcel.variant
	if district in [&"freightbelt",&"riverfront"] and variant<3:
		return Vector2(9.+variant*1.9,7.4)
	if variant==3 or district==&"researchbelt":
		return Vector2(6.9+variant*.68,7.75)
	return Vector2(8.6+variant,6.3)
