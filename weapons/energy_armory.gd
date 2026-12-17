extends Node3D

const NAMES := ["ECHO-X1","INFERNO","THUNDER"]
const CAPACITY := [8,5,3]
const DAMAGE := [24,53,17]
const RANGE := [34.,12.,24.]
const INTERVAL := [.24,.56,.70]
const COLORS := [Color("#57efff"),Color("#ff872d"),Color("#ad99ff")]
const SCENES := ["inferno","inferno","thunder"]

var equipped := false
var slot:=0
var cells:=CAPACITY.duplicate()
var reserve:Array[int]=[24,15,9]
var cooldown:=0.
var reload_left:=0.
var recoil:=0.
var model:Node3D
var displays:Dictionary={}
var socket:Node3D
var pending:Array[Dictionary]=[]
var flashes:Array[Dictionary]=[]
var next_flash:=0
var tracer_finishes:Array[StandardMaterial3D]=[]

signal shot
signal loaded
signal confirmed
signal emptied

func refill() -> void:
	reserve.assign([36,24,15])

func _ready() -> void:
	if DisplayServer.get_name()=="headless": return
	var segment:=BoxMesh.new()
	segment.size=Vector3(.021,1.,.021)
	for color in COLORS:
		var finish:=StandardMaterial3D.new()
		finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		finish.albedo_color=color
		finish.emission_enabled=true
		finish.emission=color
		tracer_finishes.append(finish)
	for i in 28:
		var tracer:=MeshInstance3D.new()
		tracer.mesh=segment
		tracer.material_override=tracer_finishes[0]
		tracer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tracer.visible=false
		add_child(tracer)
		flashes.append({"node":tracer,"left":0.})

func attach(hand:Node3D) -> void:
	socket=hand

func switch_to(index:int) -> void:
	if not equipped or index<0 or index>=NAMES.size(): return
	slot=index
	reload_left=0.
	present()

func present() -> void:
	if model!=null: model.visible=false
	model=null
	if not equipped or socket==null: return
	if displays.has(slot):
		model=displays[slot]
		model.visible=true
		return
	var path:String="res://assets/armory/"+SCENES[slot]+".glb"
	if not ResourceLoader.exists(path): return
	var packed:PackedScene=load(path)
	model=packed.instantiate()
	var radius:=0.
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		var aabb:AABB=mesh.get_aabb()
		radius=maxf(radius,aabb.size.length())
	if radius>.01:
		var size:=Vector3.ONE*((.49 if slot==1 else .73)/radius)
		if slot==0: size=Vector3(size.x*.72,size.y*.75,size.z*1.45)
		model.scale=size
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		for index in mesh.mesh.get_surface_count():
			var original:Material=mesh.get_active_material(index)
			if original is StandardMaterial3D:
				var finish:StandardMaterial3D=original.duplicate()
				finish.albedo_color=COLORS[slot].lerp(Color.WHITE,.52)
				mesh.set_surface_override_material(index,finish)
	model.rotation_degrees=Vector3(0,90,0)
	socket.add_child(model)
	displays[slot]=model

func start_reload() -> void:
	if equipped and reload_left<=0 and cells[slot]<CAPACITY[slot] and reserve[slot]>0:
		reload_left=1.05

func launch(start:Vector3, direction:Vector3) -> bool:
	if not equipped or cooldown>0 or reload_left>0 or pending.size()>=16: return false
	if cells[slot]<=0:
		emptied.emit()
		start_reload()
		return false
	cells[slot]-=1
	cooldown=INTERVAL[slot]
	recoil=1.
	pending.append({"at":start,"forward":direction.normalized(),"range":RANGE[slot],"weapon":slot})
	shot.emit(slot)
	return true

func tick(dt:float) -> void:
	cooldown=maxf(0.,cooldown-dt)
	recoil=move_toward(recoil,0.,dt*7.)
	if reload_left>0:
		reload_left=maxf(0.,reload_left-dt)
		if reload_left==0:
			var count:int=mini(CAPACITY[slot]-cells[slot],reserve[slot])
			reserve[slot]-=count
			cells[slot]+=count
			loaded.emit()
	for flash in flashes:
		if flash.left>0.:
			flash.left=maxf(0.,flash.left-dt)
			if flash.left==0.: flash.node.visible=false
	for i in range(pending.size()-1,-1,-1):
		var bolt:=pending[i]
		var start:Vector3=bolt.at
		var travel:=minf(48.*dt,bolt.range)
		var finish:Vector3=start+bolt.forward*travel
		var query:=PhysicsRayQueryParameters3D.create(start,finish,5)
		query.collide_with_areas=true
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			finish=hit.position
			var body:Node=hit.collider
			if body.has_meta("energy_target"):
				body.get_meta("energy_target").receive_energy(DAMAGE[bolt.weapon],1.9 if bolt.weapon==2 else 0.)
				confirmed.emit()
		trace(start,finish,bolt.weapon)
		if not hit.is_empty() or bolt.range<=travel:
			pending.remove_at(i)
		else:
			bolt.at=finish
			bolt.range-=travel

func trace(start:Vector3,finish:Vector3,index:int) -> void:
	var line:=finish-start
	if line.length_squared()<.00001 or flashes.is_empty(): return
	var entry:=flashes[next_flash]
	next_flash=(next_flash+1)%flashes.size()
	var tracer:MeshInstance3D=entry.node
	tracer.material_override=tracer_finishes[index]
	tracer.global_position=(start+finish)*.5
	tracer.quaternion=Quaternion(Vector3.UP,line.normalized())
	tracer.scale.y=line.length()
	tracer.visible=true
	entry.left=.07
