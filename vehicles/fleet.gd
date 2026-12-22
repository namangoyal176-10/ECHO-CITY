extends Node3D

const PURSUIT=preload("res://vehicles/relief_pursuit.gd")
const IMPACT=preload("res://vehicles/impact_fx.gd")
const POSE=preload("res://vehicles/rider_pose.gd")
const DRIVE=preload("res://vehicles/drive_vehicle.gd")
const WIDE=preload("res://world/expanse_layout.gd")
const CITY=preload("res://world/city_layout.gd")
const PRACTICE_START:=Vector3(3.25,.05,93.1)
const DISPATCH:=Vector3(13.,.05,145.8)
const DELIVERY:=Vector3(-16.0,.05,526.)
const SERVICE:=[Vector3(10.10,.05,110.4),Vector3(-16.,.05,526.)]
const PARKING:={&"bike":Vector3(-5.4,.04,102.),&"suv":Vector3(9.35,.04,103.3)}
const RANGE_PARKING:={&"bike":Vector3(1.0,.04,91.2),&"suv":Vector3(6.15,.04,90.8)}

var city:Node3D
var runner:CharacterBody3D
var traffic:Dictionary={}
var current:CharacterBody3D
var impact_fx:Node3D
var rider:=POSE.new()
var driver_view:=DRIVE.COCKPIT_ARMS.new()
var blend_view:Camera3D
var blend_target:Camera3D
var blend_pivot:Node3D
var blend_from:Transform3D
var blend_fov:=66.
var blend_elapsed:=0.
var blend_query:=PhysicsShapeQueryParameters3D.new()
const VIEW_BLEND_SECONDS:=.30
var records:Dictionary={}
var discovered:Dictionary={}
var dispatch_phase:=0
var pursuit:Node3D
var cargo_vehicle:=&""
var parts:=0
var practice:=false
var automated:=false
var test_axes:=Vector2.ZERO
var test_brake:=false
var save_elapsed:=0.
var sound_elapsed:=0.
var chassis_sound_delay:=0.
var was_braking:=false
var look_finger:=-1
var original_layer:=2
var original_mask:=1

func install(world:Node3D,player:CharacterBody3D,isolated:bool,scripted:bool)->void:
	city=world
	runner=player
	rider.bind(runner)
	impact_fx=IMPACT.new()
	add_child(impact_fx)
	blend_view=Camera3D.new()
	blend_view.near=.10
	blend_view.cull_mask&=~DRIVE.COCKPIT_ARMS.INTERIOR_ARMS
	add_child(blend_view)
	var clearance:=SphereShape3D.new()
	clearance.radius=.19
	blend_query.shape=clearance
	blend_query.collision_mask=1
	practice=isolated
	automated=scripted
	restore(city.config)
	if city.free_roam:
		pursuit=PURSUIT.new()
		add_child(pursuit)
		pursuit.install(city)
	install_station()
	for id:StringName in DRIVE.TYPES:
		var ride:=DRIVE.new()
		var defaults:Dictionary=RANGE_PARKING if practice else PARKING
		var park:Vector3=defaults[id]
		var stored:Dictionary=records.get(id,{})
		var value:Variant=stored.get("position",park)
		if value is Vector3 and valid(value): park=value
		ride.position=park
		ride.rotation.y=float(stored.get("yaw",PI))
		ride.energy=clampf(float(stored.get("energy",100.)),0.,100.)
		ride.condition=clampf(float(stored.get("condition",100.)),0.,100.)
		ride.livery=bool(stored.get("livery",false))
		ride.campaign_livery=city.campaign!=null and city.campaign.state.equipped_finish
		ride.guardian_livery=city.campaign!=null and city.campaign.state.equipped_amber
		add_child(ride)
		ride.assemble(city,id)
		ride.arm.add_excluded_object(runner.get_rid())
		ride.impact.connect(func(amount,at,normal,surface,strength):
			city.audio.play_at(&"vehicle_soft_hit" if surface==&"wood" or amount==0. else &"vehicle_impact",at)
			impact_fx.burst(at,normal,strength,surface)
			if amount>0.:
				city.broadcast_noise(at+Vector3.UP,1.28)
				city.hud.flash("Collision · chassis %d%%" % roundi(ride.condition)))
		traffic[id]=ride

func install_station()->void:
	var stops:=SERVICE if not practice else [Vector3(9.5,.05,91.4)]
	for at:Vector3 in stops:
		city.kit("signal_terminal",at+Vector3(.78,.61,.36),Vector3(.65,1.22,.56),PI,self)
		city.block(at+Vector3(.78,.55,.36),Vector3(.54,1.10,.41),"steel",true,self)
		for offset in [-1.16,1.16]:
			city.block(at+Vector3(offset,.022,.0),Vector3(.09,.020,4.7),"cyan",false,self)
		city.marker("MOTOR POOL / SERVICE",at+Vector3(0,2.35,.15),Color("#81eee5"),24,PI,self)
	if not practice:
		var bay:=Vector3(8.95,.06,101.8)
		city.kit("Column_Astra",bay+Vector3(2.9,1.42,1.3),Vector3(.42,2.84,.45),0.,self)
		city.block(bay+Vector3(2.9,1.39,1.3),Vector3(.37,2.78,.37),"steel",true,self)
		city.kit("Platform_DarkPlates",bay+Vector3(.39,2.95,1.32),Vector3(5.4,.19,6.0),0.,self)
		city.marker("MERIDIAN MOTOR POOL",Vector3(6.9,3.24,99.),Color("#a3efe4"),28,PI,self)
		city.marker("Bastion / RELIEF DISPATCH",DISPATCH+Vector3.UP*2.,Color("#ffc18d"),23,PI,self)

func restore(config:ConfigFile)->void:
	if practice: return
	var raw:Variant=config.get_value("Vehicles","Fleet",{})
	if raw is Dictionary:
		for id in DRIVE.TYPES:
			if raw.get(id) is Dictionary: records[id]=raw[id]
	raw=config.get_value("Vehicles","Discovered",{})
	discovered=raw if raw is Dictionary else {}
	dispatch_phase=clampi(int(config.get_value("Vehicles","Delivery",0)),0,2)
	cargo_vehicle=StringName(config.get_value("Vehicles","CargoVehicle",""))
	parts=clampi(int(config.get_value("Vehicles","RepairParts",0)),0,3)

func save_state()->void:
	if practice: return
	for id in traffic:
		var ride:CharacterBody3D=traffic[id]
		if valid(ride.position): records[id]=ride.record()
	city.config.set_value("Vehicles","Fleet",records)
	city.config.set_value("Vehicles","Discovered",discovered)
	city.config.set_value("Vehicles","Delivery",dispatch_phase)
	city.config.set_value("Vehicles","CargoVehicle",str(cargo_vehicle))
	city.config.set_value("Vehicles","RepairParts",parts)
	if city.save_enabled and city.write_progress()!=OK: push_warning("Vehicle save failed.")

func mission_service()->void:
	for ride:CharacterBody3D in traffic.values():
		ride.energy=100.
		ride.condition=100.
	parts=mini(3,parts+2)
	save_state()

func valid(at:Vector3)->bool:
	return WIDE.valid(at) or CITY.valid(at)

func nearby(at:Vector3,limit:=2.85)->CharacterBody3D:
	var closest:CharacterBody3D
	for ride:CharacterBody3D in traffic.values():
		var range_now:=at.distance_to(ride.position)
		if range_now<limit:
			limit=range_now
			closest=ride
	return closest

func prompt(at:Vector3)->String:
	if current!=null: return "Exit "+current.tuning.name if absf(current.speed)<2.2 else "Slow down to exit"
	if is_service(at): return "Service a nearby vehicle"
	if not practice and at.distance_to(DISPATCH)<1.85 and dispatch_phase==0: return "Load relief supplies into a nearby vehicle"
	if not practice and at.distance_to(DELIVERY+Vector3(-2.0,0,1.80))<1.92 and dispatch_phase==1: return "Unload relief supplies"
	var ride:=nearby(at)
	if ride!=null:
		if not licensed(ride.variant): return "%s · complete %s" % [ride.tuning.name, unlock_requirement(ride.variant)]
		return "Ride "+ride.tuning.name if ride.variant==&"bike" else "Drive "+ride.tuning.name
	return ""

func is_service(at:Vector3)->bool:
	for point:Vector3 in (SERVICE if not practice else [Vector3(9.5,.05,91.4)]):
		if at.distance_to(point)<1.65: return true
	return false

func interact()->bool:
	if current!=null:
		if not exit():
			city.hud.flash("Slow down first" if absf(current.speed)>=2.2 else "No clear exit here · move the vehicle or use recovery")
		return true
	var at:=runner.position
	if is_service(at):
		var service:=nearby(at,9.5)
		if service==null: city.hud.flash("Park a vehicle beside the service pad")
		else:
			if parts>0 and service.condition<74.:
				parts-=1
				service.condition=100.
			else:
				service.condition=minf(100.,service.condition+26.)
			service.energy=100.
			city.audio.play_at(&"vehicle_recover",at)
			save_state()
			city.hud.flash("Energy recharged · chassis %d%%" % roundi(service.condition))
		return true
	if not practice and dispatch_phase==0 and at.distance_to(DISPATCH)<1.85:
		var carrier:=nearby(at,9.5)
		if carrier==null or not licensed(carrier.variant):
			city.hud.flash("Park beside the depot to load the relief shipment")
			return true
		dispatch_phase=1
		cargo_vehicle=carrier.variant
		save_state()
		city.hud.flash("Relief loaded on "+carrier.tuning.name+" · deliver to Glassline")
		return true
	if not practice and dispatch_phase==1 and at.distance_to(DELIVERY+Vector3(-2.0,0,1.80))<1.92:
		var carrier:CharacterBody3D=traffic.get(cargo_vehicle)
		if carrier==null or carrier.position.distance_to(at)>11.2: city.hud.flash("Bring the vehicle carrying the relief shipment")
		else:
			dispatch_phase=2
			parts=2
			if city.campaign!=null and city.campaign.state.collect(&"relief_shipment"):
				city.campaign.persist()
			for ride:CharacterBody3D in traffic.values(): ride.apply_livery(true)
			save_state()
			city.audio.play_at(&"reward",at)
			city.hud.flash("Delivery complete · cyan fleet livery and two repair parts")
		return true
	var ride:=nearby(at)
	if ride==null: return false
	if not licensed(ride.variant):
		city.hud.flash("Complete %s to unlock %s. Both rides are ready in Free Roam and Vehicle Practice." % [unlock_requirement(ride.variant),ride.tuning.name])
		return true
	enter(ride)
	return true

func unlock_requirement(id:StringName) -> String:
	return "Level 3 · Operation Blackout" if id==&"bike" else "Level 4 · Last Dispatch"

func licensed(id:StringName)->bool:
	return practice or city.free_roam or city.campaign==null or city.campaign.state.vehicle_available(id)

func enter(ride:CharacterBody3D)->void:
	current=ride
	was_braking=false
	chassis_sound_delay=0.
	ride.orbit=clampf(wrapf(runner.yaw-ride.rotation.y,-PI,PI),-1.1,1.1)
	ride.pivot.rotation=Vector3(ride.pitch,ride.orbit,0.)
	ride.arm.spring_length=minf(runner.boom.spring_length,float(ride.tuning.camera))
	ride.view.fov=runner.view.fov
	ride.set_driver(true)
	city.cancel_mobile_input()
	handoff_camera(ride.view,ride.pivot,ride.get_rid())
	runner.automated=true
	runner.set_physics_process(false)
	runner.set_process_input(false)
	runner.collision_layer=0
	runner.collision_mask=0
	runner.weapon_socket.hide()
	rider.mount(runner,ride)
	discovered[ride.variant]=true
	city.audio.play_at(&"vehicle_latch",ride.position)
	save_state()

func cycle_vehicle_camera() -> void:
	if current==null: return
	var from_cockpit:bool=current.view_mode==DRIVE.View.COCKPIT
	var selected: Camera3D=current.cycle_view(not city.mobile_session)
	var into_cockpit:bool=current.view_mode==DRIVE.View.COCKPIT
	if into_cockpit: driver_view.equip(runner.suit)
	elif from_cockpit: driver_view.release()
	# A brief dissolve conceals the cut across the windshield.
	if into_cockpit or from_cockpit: city.hud.camera_transition()
	blend_target=null
	selected.make_current()
	city.hud.flash("Vehicle camera · "+DRIVE.VIEWS[current.view_mode])

func sync_player()->void:
	if current==null: return
	runner.position=current.position
	runner.yaw=wrapf(current.rotation.y+current.orbit,-PI,PI)

func exit()->bool:
	if current==null or absf(current.speed)>=2.2: return false
	var point:=exit_position(current)
	if not point.is_finite(): return false
	var old:=current
	var from_cockpit:bool=old.view_mode==DRIVE.View.COCKPIT
	if from_cockpit: driver_view.release()
	old.speed=0.
	old.velocity=Vector3.ZERO
	current=null
	city.cancel_mobile_input()
	runner.position=point
	runner.velocity=Vector3.ZERO
	runner.yaw=wrapf(old.rotation.y+old.orbit,-PI,PI)
	runner.pivot.rotation.y=runner.yaw
	runner.view.fov=old.view.fov
	old.set_driver(false)
	rider.dismount(runner)
	runner.weapon_socket.show()
	runner.automated=automated
	runner.collision_layer=original_layer
	runner.collision_mask=original_mask
	runner.set_process_input(true)
	runner.set_physics_process(true)
	if from_cockpit:
		blend_target=null
		city.hud.camera_transition()
		runner.view.make_current()
	else: handoff_camera(runner.view,runner.pivot,old.get_rid())
	city.audio.update_motor(0.,0.,false)
	city.audio.play_at(&"vehicle_latch",point)
	save_state()
	return true

func handoff_camera(target:Camera3D,focus:Node3D,vehicle:RID)->void:
	var source:=get_viewport().get_camera_3d()
	blend_from=source.global_transform
	blend_fov=source.fov
	blend_target=target
	blend_pivot=focus
	blend_elapsed=0.
	blend_query.exclude=[runner.get_rid(),vehicle]
	blend_view.global_transform=blend_from
	blend_view.fov=blend_fov
	blend_view.make_current()

func update_handoff(dt:float)->void:
	if blend_target==null: return
	blend_elapsed+=dt
	if blend_elapsed>=VIEW_BLEND_SECONDS:
		blend_target.make_current()
		blend_target=null
		return
	var eased:=smoothstep(0.,VIEW_BLEND_SECONDS,blend_elapsed)
	var camera_pose:=blend_from.interpolate_with(blend_target.global_transform,eased)
	var focus:=blend_pivot.global_position
	blend_query.transform=Transform3D(Basis.IDENTITY,focus)
	blend_query.motion=camera_pose.origin-focus
	var hit:=get_world_3d().direct_space_state.cast_motion(blend_query)
	if hit.size()==2 and hit[0]<1.:
		camera_pose.origin=focus+blend_query.motion*maxf(0.,hit[0]-.02)
	blend_view.global_transform=camera_pose
	blend_view.fov=lerpf(blend_fov,blend_target.fov,eased)

func exit_position(ride:CharacterBody3D)->Vector3:
	var width:Vector3=ride.tuning.size
	var world:=get_world_3d().direct_space_state
	var clearance:=CapsuleShape3D.new()
	clearance.radius=.32
	clearance.height=1.81
	for offset in [Vector3(-width.x*.5-.77,0,.10),Vector3(width.x*.5+.77,0,.10),Vector3(0,0,width.z*.5+1.06)]:
		var point:Vector3=ride.to_global(offset)
		var excluded:Array[RID]=[runner.get_rid(),ride.get_rid()]
		var line:=PhysicsRayQueryParameters3D.create(ride.position+Vector3.UP*.88,point+Vector3.UP*.88,1,excluded)
		if not world.intersect_ray(line).is_empty(): continue
		var floor_query:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*1.22,point-Vector3.UP*1.45,1,excluded)
		var floor_hit:=world.intersect_ray(floor_query)
		if floor_hit.is_empty() or floor_hit.normal.y<.68: continue
		var floor_position:Vector3=floor_hit.position+Vector3.UP*.040
		if not valid(floor_position): continue
		var shape:=PhysicsShapeQueryParameters3D.new()
		shape.shape=clearance
		shape.transform=Transform3D(Basis.IDENTITY,floor_position+Vector3.UP*.93)
		shape.collision_mask=9
		shape.exclude=[runner.get_rid()]
		if world.intersect_shape(shape,1).is_empty(): return floor_position
	return Vector3.INF

func recover()->void:
	if current==null: return
	var point:Vector3=(RANGE_PARKING if practice else PARKING)[current.variant]
	var angle:=PI
	if not practice:
		var candidate:Vector3=DELIVERY+Vector3(2.1,0,0)
		if runner.position.distance_to(candidate)<runner.position.distance_to(point):
			point=candidate
	current.position=point
	current.rotation.y=angle
	current.speed=0.
	current.velocity=Vector3.ZERO
	current.condition=maxf(36.,current.condition)
	current.energy=maxf(27.,current.energy)
	sync_player()
	city.audio.play_at(&"vehicle_recover",point)
	city.hud.flash("Vehicle recovered at a service bay")
	save_state()

func drive(dt:float)->void:
	if runner==null: return
	update_handoff(dt)
	if current==null:
		if pursuit!=null: pursuit.stop()
		rider.on_foot(runner,dt,nearby(runner.position)!=null)
		return
	var axes:=test_axes if automated else Input.get_vector("move_left","move_right","move_up","move_down")
	var brake:=test_brake if automated else Input.is_action_pressed("jump")
	if not automated and city.hud.mobile_pad!=null:
		axes=(axes+city.hud.mobile_pad.drive_axes()).limit_length()
		brake=brake or city.hud.mobile_pad.held.has(&"handbrake")
	current.tick(dt,axes,brake)
	rider.tick(runner,current,dt)
	sync_player()
	if not valid(runner.position):
		if pursuit!=null: pursuit.stop()
		recover()
		return
	if pursuit!=null: pursuit.tick(dt,current)
	var kph:=absf(current.speed)*3.6
	city.audio.update_motor(kph,current.throttle_ratio,true,current.variant)
	sound_elapsed-=dt
	if sound_elapsed<=0. and kph>6.:
		sound_elapsed=.29
		var sound_origin:Vector3=current.position+Vector3.UP*(current.tuning.size.y+.22)
		city.broadcast_noise(sound_origin,.62+kph*.0048)
	if current.braking and not was_braking and kph>10.:
		city.audio.play_at(&"vehicle_brake",current.position)
	was_braking=current.braking
	chassis_sound_delay=maxf(0.,chassis_sound_delay-dt)
	if current.suspension_impulse>.135 and chassis_sound_delay<=0.:
		city.audio.play_at(&"vehicle_suspension",current.position)
		chassis_sound_delay=.36
	save_elapsed+=dt
	if save_elapsed>=4.:
		save_elapsed=0.
		save_state()

func ride_input(event:InputEvent,sensitivity:float)->void:
	if current==null or automated: return
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		current.look(event.relative,sensitivity)
	elif not city.mobile_session and event is InputEventScreenTouch:
		if event.pressed and look_finger<0 and not city.hud.blocks_touch(event.position):
			look_finger=event.index
		elif not event.pressed and look_finger==event.index:
			look_finger=-1
	elif not city.mobile_session and event is InputEventScreenDrag and event.index==look_finger:
		current.look(event.relative,sensitivity)

func route_goal()->Vector3:
	return DELIVERY if dispatch_phase==1 else Vector3.ZERO
