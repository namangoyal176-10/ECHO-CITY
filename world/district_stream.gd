extends Node3D

const LAYOUT=preload("res://world/city_layout.gd")
const LOAD_RADIUS:=12.
const RELEASE_RADIUS:=23.

var city:Node3D
var active: Dictionary={}
var pending: Dictionary={}
var assembling:Dictionary={}
var blockers: Dictionary={}
var loads:=0
var releases:=0
var load_peak_ms:=0.
var resource_peak_ms:=0.
var timer:=0.
var use_threads:=true

func install(world: Node3D) -> void:
	city=world
	use_threads=DisplayServer.get_name()!="headless"
	city.block(Vector3(3.25,-.13,19.25),Vector3(4.05,.26,2.5),"road",true,self)
	city.block(Vector3(-12.0,-.13,6.11),Vector3(8.4,.26,4.05),"pave",true,self)
	for z in [4.1,8.1]:
		city.block(Vector3(-12.,1.55,z),Vector3(8.25,3.1,.19),"plaster",true,self)
	create_blocker(&"market",LAYOUT.MARKET_ENTRY,Vector3(4.06,3.05,.22),0.)
	create_blocker(&"residential",LAYOUT.RESIDENTIAL_ENTRY,Vector3(.22,3.05,4.1),PI*.5)
	create_blocker(&"shared",LAYOUT.SHARED_ENTRY,Vector3(.26,3.05,4.8),PI*.5)

func create_blocker(key: StringName, at: Vector3, dimensions: Vector3, yaw: float) -> void:
	var shutter:=StaticBody3D.new()
	shutter.position=at
	add_child(shutter)
	city.collider(shutter,dimensions,Vector3.UP*1.56)
	city.kit("Door_DarkMetal",Vector3.UP*1.56,Vector3(maxf(dimensions.x,dimensions.z),3.05,.20),yaw,shutter)
	blockers[key]=shutter

func toggle_blocker(key: StringName, open: bool) -> void:
	var gate: StaticBody3D=blockers[key]
	gate.visible=not open
	gate.collision_layer=0 if open else 1

func ready_at(id: StringName, position_on_ground: Vector3) -> void:
	if not LAYOUT.SCENES.has(id) or active.has(id): return
	if not assembling.has(id):
		var path:String=LAYOUT.SCENES[id]
		var packed:PackedScene=ResourceLoader.load_threaded_get(path) if pending.has(id) else request_sync(path)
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
			region.show()
			region.update_interior(player)
			active[id]=region
			assembling.erase(id)
			loads+=1
	work.part+=1
	load_peak_ms=maxf(load_peak_ms,(Time.get_ticks_usec()-start)/1000.)

func update(player: Vector3, dt: float) -> void:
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
		elif distance<=LOAD_RADIUS:
			if use_threads and ResourceLoader.load_threaded_request(resource_path,"PackedScene")==OK:
				pending[id]=true
			else: begin_build(id,request_sync(resource_path))
	toggle_blocker(&"market",active.has(&"market"))
	toggle_blocker(&"residential",active.has(&"residential"))
	toggle_blocker(&"shared",active.has(&"market") and active.has(&"residential"))
