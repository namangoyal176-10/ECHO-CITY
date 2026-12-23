extends Node3D

const NAMES := ["ECHO-X1","INFERNO","THUNDER"]
const CAPACITY := [8,5,3]
const DAMAGE := [24,53,17]
const RANGE := [34.,12.,24.]
const INTERVAL := [.24,.56,.70]
const COLORS := [Color("#57efff"),Color("#ff872d"),Color("#ad99ff")]
const MODELS = preload("res://weapons/weapon_models.gd")
const RELOAD := [1.05,.87,1.28]

var owned := 0
var amplified:=false
var calibrated:=0
var coating:=0

static func damage(slot:int,boosted:bool,tuned:int) -> int:
	return roundi(DAMAGE[slot]*(1.15 if boosted else 1.)*(1.08 if tuned & (1 << slot) else 1.))
var reserve_pouch:=false
var equipped: bool:
	get: return owns(slot)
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
var muzzle_flash:MeshInstance3D
var muzzle_left:=0.

signal shot
signal loaded
signal confirmed(target:Node3D)
signal damage_reported(target:Node3D,amount:int)
signal armored(target:Node3D)
signal emptied

func refill() -> void:
	reserve.assign([44,29,18] if reserve_pouch else [36,24,15])

func _ready() -> void:
	if DisplayServer.get_name()=="headless": return
	var segment:=BoxMesh.new()
	segment.size=Vector3(.012,1.,.012)
	for color in COLORS:
		var finish:=StandardMaterial3D.new()
		finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		finish.cull_mode=BaseMaterial3D.CULL_DISABLED
		finish.albedo_color=color
		finish.emission_enabled=true
		finish.emission=color
		tracer_finishes.append(finish)
	var burst:=QuadMesh.new()
	burst.size=Vector2(.125,.125)
	muzzle_flash=MeshInstance3D.new()
	muzzle_flash.mesh=burst
	muzzle_flash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash.hide()
	add_child(muzzle_flash)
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

func owns(index: int) -> bool:
	return index>=0 and index<NAMES.size() and (owned & (1<<index))!=0

func issue(mask: int, preferred: int = 0) -> void:
	owned=mask & 7
	slot=preferred if owns(preferred) else 0
	reload_left=0.
	present()

func switch_to(index: int) -> bool:
	if not owns(index): return false
	if slot!=index or model==null:
		slot=index
		reload_left=0.
		present()
	return true

func present() -> void:
	if model!=null: model.hide()
	model=null
	if not equipped or socket==null: return
	if not displays.has(slot):
		var mounted:=MODELS.create(slot,coating)
		socket.add_child(mounted)
		displays[slot]=mounted
	model=displays[slot]
	model.show()

func start_reload() -> bool:
	if not equipped or reload_left>0. or cells[slot]>=CAPACITY[slot] or reserve[slot]<=0: return false
	reload_left=RELOAD[slot]
	return true

func practice_refill() -> void:
	cells.assign(CAPACITY)
	refill()
	reload_left=0.

func launch(start:Vector3,direction:Vector3,visual_tip:=Vector3.INF) -> bool:
	if not equipped or cooldown>0 or reload_left>0 or pending.size()>=16: return false
	if cells[slot]<=0:
		emptied.emit()
		start_reload()
		return false
	cells[slot]-=1
	cooldown=INTERVAL[slot]
	recoil=1.
	pending.append({"at":start,"forward":direction.normalized(),"range":RANGE[slot],"weapon":slot,"tip":visual_tip})
	if is_instance_valid(muzzle_flash) and visual_tip.is_finite():
		muzzle_flash.global_transform=Transform3D(Basis.looking_at(direction),visual_tip)
		muzzle_flash.material_override=tracer_finishes[slot]
		muzzle_flash.show()
		muzzle_left=.055
	shot.emit(slot)
	return true

func tick(dt:float) -> void:
	if muzzle_left>0.:
		muzzle_left=maxf(0.,muzzle_left-dt)
		if muzzle_left==0.: muzzle_flash.hide()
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
		query.hit_from_inside=true
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			finish=hit.position
			var body:Node=hit.collider
			if body.has_meta("energy_target"):
				var target:Node3D=body.get_meta("energy_target")
				var previous:int=target.health
				target.receive_energy(damage(bolt.weapon,amplified,calibrated),1.9 if bolt.weapon==2 else 0.,bolt.at)
				report_hit(target,previous)
		var effect_start:Vector3=bolt.tip if bolt.tip.is_finite() else start
		if (finish-effect_start).dot(bolt.forward)<0.: effect_start=start
		trace(effect_start,finish,bolt.weapon)
		bolt.tip=Vector3.INF
		if not hit.is_empty() or bolt.range<=travel:
			pending.remove_at(i)
		else:
			bolt.at=finish
			bolt.range-=travel

func report_hit(target:Node3D,previous:int) -> void:
	var amount:int=previous-target.health
	if amount>0:
		confirmed.emit(target)
		damage_reported.emit(target,amount)
	else: armored.emit(target)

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
	entry.left=.045
