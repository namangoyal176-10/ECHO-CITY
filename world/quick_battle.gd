extends Node3D

const PROGRESS=preload("res://campaign/progress.gd")
const WATCHER=preload("res://enemies/watcher.gd")
const STALKER=preload("res://enemies/stalker.gd")
const TITAN=preload("res://enemies/titan.gd")
const ART=preload("res://world/meridian_renewal.gd")
const TECHNICIAN=preload("res://assets/marine.glb")

const KEY:=&"meridian_quick_battle"
const ELITE_KEY:=&"meridian_quick_elite"
const SPAWN:=Vector3(4.42,.06,36.)
const FACING:=-2.84
const STREET:=Rect2(-2.0,32.5,12.4,21.3)
const ENTRY:=Vector3(16.,.05,39.9)
const TECH:=Vector3(15.0,.045,46.15)
const EXIT:=Vector3(16.,.045,50.15)
const EXTRACT:=Vector3(16.,.045,52.85)
const COURT:=Rect2(13.6,49.65,8.0,7.55)
const DEPOT_PATH:=[Vector3(16.0,.045,46.11),Vector3(16.,.045,48.2),EXIT,EXTRACT]
const LABEL_GOLD:=Color("#ffcd89")
enum Stage { STREET, DEPOT, ELITE, ESCORT, COMPLETE, FAILED }

var city:Node3D
var stage:=Stage.STREET
var elite:=false
var units:Array[Node3D]=[]
var defeated:=0
var elapsed:=0.
var sight_time:=-1.
var squad_delay:=0.
var aid_used:=false
var aid_used_after_street:=false
var operator_body:CharacterBody3D
var operator_animator:AnimationPlayer
var exit_step:=0
var beacon:Label3D
var objective:=Vector3.ZERO

func install(world:Node3D,elite_run:bool) -> void:
	city=world
	elite=elite_run
	spawn(WATCHER,Vector3(5.10,.045,42.50),STREET,68,true,"MARKET SENTINEL",
		PackedVector3Array([Vector3(5.10,.045,42.50),Vector3(4.95,.045,40.35),Vector3(6.06,.045,42.95)]))
	spawn(WATCHER,Vector3(2.55,1.64,43.6),STREET,52,false,"MARKET WATCHER",
		PackedVector3Array([Vector3(2.55,1.64,43.6),Vector3(2.0,1.74,41.2),Vector3(3.15,2.08,42.8)]))
	beacon=Label3D.new()
	beacon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	beacon.font_size=30
	beacon.outline_size=9
	beacon.pixel_size=.0038
	beacon.modulate=LABEL_GOLD
	beacon.visibility_range_end=48.
	add_child(beacon)
	refresh()
	city.hud.start_operation("QUICK BATTLE / MERIDIAN MARKET","Vale • Clear the road, then bring our technician out of the Dispatch Depot.")
	city.hud.flash("AIM and FIRE · USE at the marked aid box" if city.mobile_session else "Right mouse aim · Left mouse fire · Q Pulse · E use")

func spawn(script:GDScript,at:Vector3,region:Rect2,hp:int,grounded:bool,title:String,patrol:=PackedVector3Array()) -> void:
	var unit:Node3D=script.new()
	unit.ground=grounded
	unit.base_health=hp
	unit.callsign=title
	unit.position=at
	unit.rotation.y=atan2(at.x-SPAWN.x,at.z-SPAWN.z)
	unit.pursuit_limits=region
	unit.route=patrol if not patrol.is_empty() else PackedVector3Array([at,at+Vector3(-.60,0.,1.25),at+Vector3(.46,0.,.24)])
	unit.local_chase=true
	add_child(unit)
	units.append(unit)
	city.bind_robot(unit)
	unit.warning.connect(func(): squad_delay=[.85,.55,.32][city.difficulty])
	unit.destroyed.connect(on_destroyed)

func contains(unit:Node3D) -> bool:
	return unit in units

func fail() -> void:
	if stage in [Stage.COMPLETE,Stage.FAILED]: return
	stage=Stage.FAILED
	city.quick_finished.emit({"failed":true,"elite":elite,"defeated":defeated,"elapsed":elapsed,"xp":0,"salvage":0,"first":false})

func on_destroyed() -> void:
	defeated+=1
	if units.any(func(unit:Node3D): return not unit.defeated): return
	match stage:
		Stage.STREET:
			stage=Stage.DEPOT
			spawn(STALKER,Vector3(16.90,.045,44.72),ART.DEPOT.grow(.58),68,true,"DEPOT STALKER")
			create_operator()
			city.hud.announce("STREET CLEAR / ENTER THE DISPATCH DEPOT")
		Stage.DEPOT:
			if elite:
				stage=Stage.ELITE
				spawn(TITAN,Vector3(20.10,.045,53.05),COURT,145,true,"NORTH YARD TITAN",
					PackedVector3Array([Vector3(20.10,.045,53.05),Vector3(19.4,.045,51.85),Vector3(20.7,.045,52.45)]))
				city.hud.flash("TITAN / Disrupt its shield with Pulse or attack from behind.")
			else: city.hud.announce("DEPOT CLEAR / CONTACT THE TECHNICIAN")
		Stage.ELITE: city.hud.announce("YARD CLEAR / CONTACT THE TECHNICIAN")
	refresh()

func create_operator() -> void:
	operator_body=CharacterBody3D.new()
	operator_body.collision_layer=0
	operator_body.collision_mask=1
	operator_body.position=TECH
	operator_body.rotation.y=PI
	operator_body.floor_snap_length=.19
	var capsule:=CollisionShape3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=.26
	shape.height=1.78
	capsule.shape=shape
	capsule.position.y=.89
	operator_body.add_child(capsule)
	var model:=TECHNICIAN.instantiate()
	model.scale=Vector3.ONE*.87
	operator_body.add_child(model)
	operator_animator=model.find_children("*","AnimationPlayer",true,false).front()
	operator_animator.get_animation("walk").loop_mode=Animation.LOOP_LINEAR
	add_child(operator_body)

func heading() -> String:
	match stage:
		Stage.STREET: return "CLEAR THE MARKET PATROL   %d / 2" % defeated
		Stage.DEPOT: return "ENTER THE DEPOT · DISABLE THE STALKER" if defeated<3 else "CONTACT THE TECHNICIAN"
		Stage.ELITE: return "DISABLE THE TITAN IN THE NORTH YARD" if defeated<4 else "CONTACT THE TECHNICIAN"
		Stage.ESCORT: return "RETURN TO THE TECHNICIAN" if operator_body.position.distance_to(city.runner.position)>=9. else "ESCORT THE TECHNICIAN TO THE NORTH EXIT"
		_: return "MERIDIAN SECURED"

func refresh() -> void:
	objective=Vector3.ZERO
	match stage:
		Stage.STREET,Stage.ELITE:
			for unit in units:
				if not unit.defeated:
					objective=unit.global_position
					break
		Stage.DEPOT: objective=ENTRY if defeated<3 else TECH
		Stage.ESCORT: objective=EXTRACT
	if stage==Stage.ELITE and defeated>=4: objective=TECH
	beacon.visible=objective!=Vector3.ZERO
	beacon.position=objective+Vector3.UP*(1.50 if contact_objective() else 2.16)
	if contact_objective(): beacon.text="◆  TECHNICIAN"
	else:
		match stage:
			Stage.STREET: beacon.text="◆  MARKET PATROL"
			Stage.DEPOT: beacon.text="◆  DEPOT ENTRY"
			Stage.ELITE: beacon.text="◆  YARD TITAN"
			Stage.ESCORT: beacon.text="◆  EXTRACTION"

func contact_objective() -> bool:
	return (stage==Stage.DEPOT and defeated>=3) or (stage==Stage.ELITE and defeated>=4)

func supplies_ready() -> bool:
	return not aid_used or (stage!=Stage.STREET and not aid_used_after_street)

func prompt(at:Vector3) -> String:
	if supplies_ready() and at.distance_to(ART.MEDICAL)<1.53: return "Open the Market aid box"
	if contact_objective() and at.distance_to(TECH)<1.55: return "Signal the technician to follow"
	if stage==Stage.ESCORT and exit_step==DEPOT_PATH.size() and at.distance_to(EXTRACT)<1.65: return "Confirm extraction"
	return ""

func interact(at:Vector3) -> bool:
	if prompt(at).is_empty(): return false
	if supplies_ready() and at.distance_to(ART.MEDICAL)<1.53:
		if not city.guard.clear_line(at+Vector3.UP*.28,ART.MEDICAL+Vector3.UP*.34): return true
		if stage==Stage.STREET: aid_used=true
		else:
			aid_used=true
			aid_used_after_street=true
		city.integrity=city.maximum_integrity()
		city.armory.practice_refill()
		city.inventory.pulse_cells=city.pulse_reserve()
		city.signal_trace.cells=1
		city.audio.play_at(&"reward",ART.MEDICAL)
		city.hud.flash("AID BOX / Integrity, ammunition and Pulse replenished")
		return true
	if stage==Stage.ESCORT:
		complete()
		return true
	if city.guard.clear_line(at,TECH+Vector3.UP*.84):
		stage=Stage.ESCORT
		city.hud.flash("Technician following · Use the north shutter")
		refresh()
	return true

func tick(dt:float) -> void:
	if stage in [Stage.COMPLETE,Stage.FAILED]: return
	elapsed+=dt
	squad_delay=maxf(0.,squad_delay-dt)
	for unit in units:
		if unit.defeated: continue
		unit.attack_allowed=squad_delay<=0.
		unit.step(dt,city.combat_point(),city.detection_stealth())
		if sight_time<0. and unit.have_seen: sight_time=elapsed
	if stage in [Stage.STREET,Stage.ELITE] and not contact_objective():
		for unit in units:
			if not unit.defeated:
				objective=unit.global_position
				beacon.position=objective+Vector3.UP*(1.95 if unit.ground else 1.00)
				break
	if stage!=Stage.ESCORT or exit_step>=DEPOT_PATH.size(): return
	var target:Vector3=DEPOT_PATH[exit_step]
	var delta:=Vector3(target.x-operator_body.position.x,0.,target.z-operator_body.position.z)
	if delta.length()<.18: exit_step+=1
	var gap:=operator_body.position.distance_to(city.runner.position)
	var follow:bool=gap<9.0
	if not follow:
		beacon.position=operator_body.position+Vector3.UP*1.9
		beacon.text="◆  TECHNICIAN WAITING"
	elif beacon.text!="◆  EXTRACTION":
		refresh()
	var run:Vector3=delta.normalized()*lerpf(2.28,4.15,clampf((gap-1.8)/4.0,0.,1.)) if follow else Vector3.ZERO
	operator_body.velocity=run+Vector3.DOWN*2.6
	operator_body.move_and_slide()
	if follow and delta.length_squared()>.04:
		operator_body.rotation.y=lerp_angle(operator_body.rotation.y,atan2(delta.x,delta.z),dt*9.)
		if operator_animator.current_animation!=&"walk": operator_animator.play("walk",.16)
	elif operator_animator.is_playing(): operator_animator.pause()

func route(at:Vector3) -> PackedVector2Array:
	var steps:=PackedVector2Array()
	if stage==Stage.DEPOT and at.z<40.6:
		if at.x<10.95: steps.append(Vector2(10.80,36.93))
		if at.z<38.75: steps.append(Vector2(16.05,36.93))
		steps.append(Vector2(16.05,39.75))
		if defeated>=3: steps.append(Vector2(16.05,41.))
	if stage==Stage.ESCORT and at.z<49.8: steps.append(Vector2(16.,49.85))
	return steps

func complete() -> void:
	var path:String=city.save_path
	var saved:ConfigFile=city.save.read(path)
	var state:=PROGRESS.new()
	state.load_from(saved)
	state.nova_active=city.runner.operative==city.OPERATIVES.NOVA
	var key:=ELITE_KEY if elite else KEY
	var xp:=100 if elite else 60
	var salvage:=4 if elite else 3
	var first:=state.collect(key,xp,salvage)
	var time_key:="EliteSeconds" if elite else "BestSeconds"
	var old:float=saved.get_value("QuickBattle",time_key,INF)
	saved.set_value("QuickBattle",time_key,minf(old,elapsed))
	if city.save.write(saved,path)!=OK:
		city.hud.flash("Could not save extraction. Use the exit again to retry.")
		return
	stage=Stage.COMPLETE
	refresh()
	city.audio.play_at(&"reward",EXTRACT)
	city.quick_finished.emit({"failed":false,"elite":elite,"defeated":defeated,"elapsed":elapsed,"xp":xp if first else 0,"salvage":salvage if first else 0,"first":first})
