extends Node3D

const LAYOUT=preload("res://world/city_layout.gd")
const LOAD_RADIUS:=20.
const RELEASE_RADIUS:=29.

var city:Node3D
var active: Dictionary={}
var pending: Dictionary={}
var assembling:Dictionary={}
var loads:=0
var releases:=0
var load_peak_ms:=0.
var resource_peak_ms:=0.
var timer:=0.
var use_threads:=true

func install(world: Node3D) -> void:
	city=world
	# The headless renderer can race when worker-loaded scenes share materials.
	# Keep stage-by-stage construction active with main-thread resource loads.
	use_threads=DisplayServer.get_name()!="headless"
	city.block(Vector3(2.85,-.13,19.25),Vector3(6.40,.26,2.5),"road",true,self)
	city.block(Vector3(-12.0,-.13,6.11),Vector3(8.4,.26,4.05),"pave",true,self)
	for z in [4.1,8.1]:
		city.block(Vector3(-12.,1.55,z),Vector3(8.25,3.1,.19),"plaster",true,self)

	# Traversal decks belong to the world and survive a district scene load or unload.
	for patch: Rect2 in [LAYOUT.MARKET,Rect2(-60,0,10,40),Rect2(-43,0,27,40),
			Rect2(-50,0,7,7.4),Rect2(-50,14.4,7,25.6)]:
		var center:=patch.get_center()
		city.block(Vector3(center.x,-.15,center.y),Vector3(patch.size.x,.30,patch.size.y),"pave",true,self)

func ready_at(id: StringName, position_on_ground: Vector3) -> void:
	if not LAYOUT.SCENES.has(id) or active.has(id): return
	if not assembling.has(id):
		var path:String=LAYOUT.SCENES[id]
		var packed:PackedScene=ResourceLoader.load_threaded_get(path) if pending.has(id) else request_sync(path)
		if packed==null: packed=request_sync(path)
		pending.erase(id)
		begin_build(id,packed)
	while assembling.has(id):
		build_part(id,position_on_ground)

func request_sync(path:String) -> PackedScene:
	var started:=Time.get_ticks_usec()
	var packed:PackedScene=load(path)
	resource_peak_ms=maxf(resource_peak_ms,(Time.get_ticks_usec()-started)/1000.)
	return packed

func begin_build(id:StringName, packed:PackedScene) -> void:
	if packed==null: return
	var region:Node3D=packed.instantiate()
	region.hide()
	add_child(region)
	assembling[id]={"region":region,"part":0}

func build_part(id:StringName, player:Vector3) -> void:
	var work:Dictionary=assembling[id]
	var region:Node3D=work.region
	var start:=Time.get_ticks_usec()
	match int(work.part):
		0: region.prepare(city)
		1: region.dress_streets()
		2:
			region.build_interiors()
			city.populate_campaign_district(region,id)
			region.show()
			region.update_interior(player)
			active[id]=region
			assembling.erase(id)
			loads+=1
	work.part+=1
	load_peak_ms=maxf(load_peak_ms,(Time.get_ticks_usec()-start)/1000.)

func update(player: Vector3, dt: float, travel_speed:=0.) -> void:
	if not assembling.is_empty():
		build_part(assembling.keys().front(),player)
	timer-=dt
	if timer>0.: return
	timer=.13
	var point:=Vector2(player.x,player.z)
	for id in LAYOUT.SCENES:
		var resource_path: String=LAYOUT.SCENES[id]
		var distance:=LAYOUT.separation(point,LAYOUT.AREAS[id])
		if assembling.has(id): continue
		if pending.has(id):
			var state:=ResourceLoader.load_threaded_get_status(resource_path)
			if state!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				pending.erase(id)
				if state==ResourceLoader.THREAD_LOAD_LOADED:
					var packed:PackedScene=ResourceLoader.load_threaded_get(resource_path)
					if distance<=RELEASE_RADIUS: begin_build(id,packed)
		elif active.has(id):
			if distance>RELEASE_RADIUS:
				var region:Node3D=active[id]
				remove_child(region)
				region.queue_free()
				active.erase(id)
				releases+=1
			else: active[id].update_interior(player)
		elif distance<=LOAD_RADIUS+minf(25.,travel_speed*.85):
			if use_threads and ResourceLoader.load_threaded_request(resource_path,"PackedScene")==OK:
				pending[id]=true
			else: begin_build(id,request_sync(resource_path))
	# Commit a near seam before Raven can leave its permanent approach deck.
	# This is a startup/recovery fallback for unusually slow resource reads.
	for id in LAYOUT.SCENES:
		if not active.has(id) and LAYOUT.separation(point,LAYOUT.AREAS[id])<3.1+travel_speed*.14:
			ready_at(id,player)
