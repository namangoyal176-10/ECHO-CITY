extends CharacterBody3D

const TYPES := {
	&"bike": {"name":"Kestrel Motorcycle","asset":"cyberpunk-motorcycle","size":Vector3(.86,1.24,2.28),"power":14.8,"limit":29.,"reverse":5.8,"steer":2.24,"camera":4.25,"energy":.15,"axle":.79},
	&"suv": {"name":"Bastion Armored SUV","asset":"armored_suv","size":Vector3(2.12,2.06,4.72),"power":10.4,"limit":25.,"reverse":7.2,"steer":1.47,"camera":6.25,"energy":.20,"axle":1.47},
}

signal impact(amount:float)
var variant:=&"bike"
var tuning:Dictionary
var speed:=0.
var throttle_ratio:=0.
var energy:=100.
var condition:=100.
var livery:=false
var livery_mark:MeshInstance3D
var model:Node3D
var sprung:Node3D
var wheel_hubs:Array[Node3D]=[]
var axle_points:Array[Vector3]=[]
var pivot:Node3D
var arm:SpringArm3D
var view:Camera3D
var pitch:=-.22
var orbit:=0.
var manual_look:=0.
var last_impact:=0.
var ground_probes:=0
var collision_checks:=0
var physics_peak_us:=0

func assemble(city:Node3D,id:StringName)->void:
	variant=id
	tuning=TYPES[id]
	collision_layer=9
	collision_mask=17
	floor_snap_length=.37
	floor_max_angle=deg_to_rad(43.)
	var dims:Vector3=tuning.size
	city.collider(self,dims*Vector3(.94,.78,.94),Vector3.UP*(dims.y*.39+.022))
	sprung=Node3D.new()
	add_child(sprung)
	model=city.kit(tuning.asset,Vector3.UP*dims.y*.50,dims,0.,sprung)
	make_livery(dims)
	make_axles(dims)
	pivot=Node3D.new()
	pivot.position=Vector3.UP*(1.22 if variant==&"bike" else 1.58)
	add_child(pivot)
	arm=SpringArm3D.new()
	arm.spring_length=tuning.camera
	arm.margin=.21
	arm.collision_mask=1
	var sphere:=SphereShape3D.new()
	sphere.radius=.24
	arm.shape=sphere
	pivot.add_child(arm)
	arm.add_excluded_object(get_rid())
	view=Camera3D.new()
	view.fov=65.
	view.near=.10
	arm.add_child(view)

func make_livery(dims:Vector3)->void:
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("#3bd5d8")
	material.emission_enabled=true
	material.emission=Color("#48e3e9")
	material.emission_energy_multiplier=.85
	var mark:=BoxMesh.new()
	mark.size=Vector3(dims.x*.42,.032,dims.z*.135)
	mark.material=material
	livery_mark=MeshInstance3D.new()
	livery_mark.mesh=mark
	livery_mark.position=Vector3(0,dims.y*.83,dims.z*.25)
	livery_mark.visible=livery
	sprung.add_child(livery_mark)

func apply_livery(enabled:bool)->void:
	livery=enabled
	if livery_mark!=null: livery_mark.visible=enabled

func make_axles(dims:Vector3)->void:
	var axle:float=tuning.axle
	var finish:=StandardMaterial3D.new()
	finish.albedo_color=Color("#859baa")
	finish.roughness=.28
	finish.metallic=.73
	var insert:=BoxMesh.new()
	insert.size=Vector3(.035,.20 if variant==&"bike" else .23,.037)
	insert.material=finish
	for fore in [-1,1]:
		for side in [-1,1]:
			var hub:=Node3D.new()
			var x:float=side*dims.x*(.18 if variant==&"bike" else .44)
			hub.position=Vector3(x,.31 if variant==&"bike" else .39,float(fore)*axle)
			sprung.add_child(hub)
			for i in range(3):
				var ray:=MeshInstance3D.new()
				ray.mesh=insert
				ray.rotation.x=TAU*i/3.
				ray.position=Vector3(0,.101,0).rotated(Vector3.RIGHT,ray.rotation.x)
				ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				hub.add_child(ray)
			wheel_hubs.append(hub)
			axle_points.append(Vector3(side*dims.x*.35,0,float(fore)*axle))

func ground_sample()->float:
	ground_probes=0
	var compression:=0.
	var state:=get_world_3d().direct_space_state
	for axle in axle_points:
		var from:=to_global(axle+Vector3.UP*.60)
		var to:=from-Vector3.UP*1.20
		var query:=PhysicsRayQueryParameters3D.create(from,to,1,[get_rid()])
		collision_checks+=1
		var hit:=state.intersect_ray(query)
		if not hit.is_empty() and hit.normal.y>.55:
			ground_probes+=1
			compression+=clampf(.60-from.distance_to(hit.position),-.26,.25)
	return compression/maxi(1,ground_probes)

func take_damage(amount:float)->void:
	condition=maxf(0.,condition-amount)

func tick(dt:float,inputs:Vector2,handbrake:bool)->void:
	var started:=Time.get_ticks_usec()
	last_impact=maxf(0.,last_impact-dt)
	var spring:=ground_sample()
	var supported:=ground_probes>=2 or is_on_floor()
	var drive:=clampf(-inputs.y,-1.,1.)
	throttle_ratio=absf(drive)
	var cap:float=tuning.limit
	if energy<=0. or condition<=0.: drive=0.
	if absf(drive)<.05:
		speed=move_toward(speed,0.,dt*(2.70 if supported else .28))
	elif signf(drive)!=signf(speed) and absf(speed)>.45:
		speed=move_toward(speed,0.,dt*19.)
	else:
		var goal:float=cap*drive if drive>0. else float(tuning.reverse)*drive
		speed=move_toward(speed,goal,dt*float(tuning.power)*(1. if supported else .12))
	if handbrake: speed=move_toward(speed,0.,dt*23.)
	var steer_at:=clampf(absf(speed)/2.6,0.,1.)/(1.+pow(absf(speed)/17.,1.35)*.72)
	var steering:=inputs.x*steer_at*signf(speed)
	if supported: rotation.y=wrapf(rotation.y-steering*float(tuning.steer)*dt*(1.22 if handbrake else 1.),-PI,PI)
	var toward:=(-global_basis.z)*speed
	var follow:=minf(1.,dt*(3.2 if handbrake else 12.5) if supported else dt*.55)
	velocity.x=lerpf(velocity.x,toward.x,follow)
	velocity.z=lerpf(velocity.z,toward.z,follow)
	velocity.y=-.25 if is_on_floor() else maxf(-28.,velocity.y-18.8*dt)
	var original:=absf(speed)
	move_and_slide()
	for index in range(get_slide_collision_count()):
		var hit:=get_slide_collision(index)
		if hit.get_normal().y>.58: continue
		var alignment:=absf(hit.get_normal().dot(global_basis.z))
		if alignment<.30: continue
		speed*=.26
		if original>5.0 and last_impact<=0.:
			last_impact=.58
			var damage:=clampf((original-4.0)*1.32,1.,28.)
			take_damage(damage)
			impact.emit(damage)
		break
	if supported and absf(drive)>.05:
		energy=maxf(0.,energy-dt*float(tuning.energy)*absf(drive)*(1.+absf(speed)/cap))
	sprung.position.y=lerpf(sprung.position.y,spring*.65,minf(1.,dt*12.))
	var roll:=steering*(.48 if variant==&"bike" else .103)
	sprung.rotation.z=lerpf(sprung.rotation.z,roll,minf(1.,dt*6.5))
	for hub in wheel_hubs: hub.rotation.x=fmod(hub.rotation.x-dt*speed/(.31 if variant==&"bike" else .39),TAU)
	update_camera(dt)
	physics_peak_us=maxi(physics_peak_us,Time.get_ticks_usec()-started)

func update_camera(dt:float)->void:
	manual_look=maxf(0.,manual_look-dt)
	if manual_look<=0. and absf(speed)>4.: orbit=lerp_angle(orbit,0.,dt*2.2)
	pivot.rotation=Vector3(pitch,orbit,0)
	arm.spring_length=lerpf(arm.spring_length,float(tuning.camera)+absf(speed)*.075,dt*4.4)
	view.fov=lerpf(view.fov,64.+absf(speed)*.26,dt*4.)

func look(relative:Vector2,sensitivity:float)->void:
	orbit=wrapf(orbit-relative.x*.0040*sensitivity,-PI,PI)
	pitch=clampf(pitch-relative.y*.0036*sensitivity,-.73,-.055)
	manual_look=2.45

func record()->Dictionary:
	return {"position":global_position,"yaw":rotation.y,"energy":energy,"condition":condition,"livery":livery}
