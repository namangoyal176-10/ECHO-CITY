extends CharacterBody3D

const COCKPIT_ARMS=preload("res://characters/cockpit_arms.gd")
const CABIN=preload("res://vehicles/bastion_cabin.gd")
enum View { CHASE, CLOSE, COCKPIT }
const VIEWS := ["Chase", "Close", "Cockpit"]
const WHEEL_TILT := PI*.40
const TYPES := {
	&"bike": {"name":"Kestrel Motorcycle","asset":"cyberpunk-motorcycle","size":Vector3(.86,1.24,2.28),"power":14.8,"limit":29.,"reverse":5.8,"steer":2.24,"camera":4.25,"energy":.15,"axle":.79},
	&"suv": {"name":"Bastion Armored SUV","asset":"armored_suv","size":Vector3(2.12,2.06,4.72),"power":10.4,"limit":25.,"reverse":7.2,"steer":1.47,"camera":6.25,"energy":.20,"axle":1.47},
}

signal impact(amount:float, at:Vector3, normal:Vector3, surface:StringName, strength:float)
var variant:=&"bike"
var tuning:Dictionary
var speed:=0.
var throttle_ratio:=0.
var energy:=100.
var condition:=100.
var livery:=false
var campaign_livery:=false
var guardian_livery:=false
var livery_mark:MeshInstance3D
var model:Node3D
var sprung:Node3D
var wheels:Array[Node3D]=[]
var wheel_front:Array[bool]=[]
var wheel_radii:Array[float]=[]
var contacts:Dictionary={}
var poles:Dictionary={}
var visual_steer:=0.
var controls:Node3D
var wheel_travel:=PackedFloat32Array()
var suspension_impulse:=0.
var last_spring:=0.
var last_supported:=false
var braking:=false
var stop_material:StandardMaterial3D
var beam:SpotLight3D
var axle_points:Array[Vector3]=[]
var pivot:Node3D
var arm:SpringArm3D
var view:Camera3D
var cabin:Node3D
var cockpit_anchor:Marker3D
var cockpit:Camera3D
var view_mode:=View.CHASE
var cabin_yaw:=0.
var cabin_pitch:=-.13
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
	assemble_visual(dims)
	make_livery(dims)
	make_contacts()
	make_lamps(dims)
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
	view.cull_mask&=~COCKPIT_ARMS.INTERIOR_ARMS
	arm.add_child(view)
	if variant==&"suv":
		cabin=CABIN.new()
		cabin.assemble(city,self)
		cockpit_anchor=Marker3D.new()
		cockpit_anchor.name="DriverEye"
		cockpit_anchor.position=Vector3(-.38,1.66,.16)
		add_child(cockpit_anchor)
		cockpit=Camera3D.new()
		cockpit.near=.079
		cockpit.fov=76.
		cockpit.cull_mask&=~(COCKPIT_ARMS.EXTERIOR_BODY|CABIN.EXTERIOR_GLASS)
		cockpit.rotation.x=cabin_pitch
		cockpit_anchor.add_child(cockpit)

func make_livery(dims:Vector3)->void:
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("#ffb05a") if guardian_livery else Color("#3bd5d8")
	material.emission_enabled=true
	material.emission=Color("#f8994b") if guardian_livery else Color("#48e3e9")
	material.emission_energy_multiplier=.85
	var mark:=BoxMesh.new()
	mark.size=Vector3(dims.x*.42,.032,dims.z*.135)
	mark.material=material
	livery_mark=MeshInstance3D.new()
	livery_mark.mesh=mark
	livery_mark.position=Vector3(0,dims.y*.83,dims.z*.25)
	livery_mark.visible=livery or campaign_livery or guardian_livery
	sprung.add_child(livery_mark)

func apply_livery(enabled:bool)->void:
	livery=enabled
	if livery_mark!=null: livery_mark.visible=enabled or campaign_livery or guardian_livery

func assemble_visual(dims:Vector3)->void:
	var bike:=variant==&"bike"
	var scene_path:="res://assets/vehicles/kestrel_rig.glb" if bike else "res://assets/vehicles/bastion_rig.glb"
	var scene:PackedScene=load(scene_path)
	model=scene.instantiate()
	sprung.add_child(model)
	var bounds:=AABB(Vector3(-.30976,-.45324,-.94962),Vector3(.62160,.90852,1.89820)) if bike else AABB(Vector3(-.54005,-.52506,-.94855),Vector3(1.07963,.93659,1.90024))
	var scale_to_fit:=dims / bounds.size
	model.rotation.y=PI
	model.scale=scale_to_fit
	model.position=Vector3.UP*dims.y*.5 - model.basis*bounds.get_center()
	var names:=["Front","Rear"] if bike else ["FrontLeft","FrontRight","RearLeft","RearRight"]
	for label:String in names:
		var wheel:MeshInstance3D=model.find_child(label,true,false)
		var axle:=Node3D.new()
		axle.name=label+"Suspension"
		var point:=model.transform*wheel.position
		axle.position=point
		sprung.add_child(axle)
		wheel.reparent(axle,false)
		wheel.position=Vector3.ZERO
		wheel.scale=scale_to_fit
		wheel.rotation.y=PI
		# Keep steering and travel spin on separate pivots.
		wheels.append(wheel)
		wheel_front.append(label.begins_with("Front"))
		wheel_radii.append(maxf(.18,point.y))
	var axle:float=tuning.axle
	for fore in [-1,1]:
		for side in [-1,1]:
			axle_points.append(Vector3(side*dims.x*.35,0,float(fore)*axle))
			wheel_travel.append(0.)

func make_contacts()->void:
	var bike:=variant==&"bike"
	var lane:=0. if bike else -.43
	contact(&"Seat",Vector3(lane,1.04 if bike else .95,.22 if bike else .20))
	for side in [-1.,1.]:
		var label:="Left" if side<0. else "Right"
		contact(StringName(label+"Grip"),Vector3(lane+side*(.34 if bike else .19),1.20 if bike else 1.29,-.31 if bike else -.26))
		contact(StringName(label+"Foot"),Vector3(lane+side*(.27 if bike else .14),.55 if bike else .45,.28 if bike else -.30))
		pole(StringName(label+"Grip"),Vector3(lane+side*.70,.85,-.03))
		pole(StringName(label+"Foot"),Vector3(lane+side*(.55 if bike else .35),1.0,-.71))
	make_controls(lane,bike)

func make_controls(lane:float,bike:bool)->void:
	controls=Node3D.new()
	controls.position=Vector3(lane,1.20 if bike else 1.29,-.43 if bike else -.26)
	sprung.add_child(controls)
	var finish:=StandardMaterial3D.new()
	finish.albedo_color=Color("#485761")
	finish.metallic=.62
	finish.roughness=.43
	var grip:=CylinderMesh.new()
	grip.height=.16
	grip.top_radius=.021
	grip.bottom_radius=.021
	grip.material=finish
	for label in [&"LeftGrip",&"RightGrip"]:
		var marker:Marker3D=contacts[label]
		marker.reparent(controls,true)
		if bike:
			var bar:=MeshInstance3D.new()
			bar.mesh=grip
			bar.rotation.z=PI*.5
			bar.position=marker.position+Vector3.DOWN*.023
			controls.add_child(bar)
	if bike:
		for label in [&"LeftFoot",&"RightFoot"]:
			var peg:=MeshInstance3D.new()
			peg.mesh=grip
			peg.rotation.z=PI*.5
			peg.position=contacts[label].position+Vector3(0.,-.115,-.055)
			sprung.add_child(peg)
	else:
		var rim:=TorusMesh.new()
		rim.inner_radius=.158
		rim.outer_radius=.198
		rim.rings=16
		rim.ring_segments=10
		rim.material=finish
		var steering_rim:=MeshInstance3D.new()
		steering_rim.mesh=rim
		steering_rim.rotation.x=WHEEL_TILT
		controls.add_child(steering_rim)
		for angle: float in [0.,PI*.66,-PI*.66]:
			var spoke:=BoxMesh.new()
			spoke.size=Vector3(.029,.022,.165)
			spoke.material=finish
			var beam_mesh:=MeshInstance3D.new()
			beam_mesh.mesh=spoke
			var ray:=Vector3.FORWARD.rotated(Vector3.UP,angle)
			beam_mesh.position=ray*.085
			beam_mesh.rotation.y=angle
			steering_rim.add_child(beam_mesh)

func contact(label:StringName,at:Vector3)->void:
	var marker:=Marker3D.new()
	marker.name=label
	marker.position=at
	sprung.add_child(marker)
	contacts[label]=marker

func pole(label:StringName,at:Vector3)->void:
	var marker:=Marker3D.new()
	marker.name=String(label)+"Pole"
	marker.position=at
	sprung.add_child(marker)
	poles[label]=marker

func make_lamps(dims:Vector3)->void:
	var running:=StandardMaterial3D.new()
	running.albedo_color=Color("#a4dce6")
	running.emission_enabled=true
	running.emission=running.albedo_color
	running.emission_energy_multiplier=1.15
	stop_material=StandardMaterial3D.new()
	stop_material.albedo_color=Color("#d4303f")
	stop_material.emission_enabled=true
	stop_material.emission=stop_material.albedo_color
	stop_material.emission_energy_multiplier=.55
	var bike:=variant==&"bike"
	var offsets:=[0.] if bike else [-dims.x*.35,dims.x*.35]
	for x:float in offsets:
		var lens:=BoxMesh.new()
		lens.size=Vector3(.16 if bike else .26,.053,.025)
		for end in [-1,1]:
			var lamp:=MeshInstance3D.new()
			lamp.mesh=lens
			lamp.material_override=running if end<0 else stop_material
			lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp.position=Vector3(x,dims.y*(.60 if end<0 else .54),end*(dims.z*.5-.018))
			sprung.add_child(lamp)
	beam=SpotLight3D.new()
	beam.position=Vector3(0.,dims.y*.62,-dims.z*.5)
	beam.rotation.x=-.11
	beam.light_color=Color("#c3edff")
	beam.light_energy=.86
	beam.spot_angle=34.
	beam.spot_range=16.
	beam.shadow_enabled=false
	beam.hide()
	sprung.add_child(beam)

func set_driver(enabled:bool)->void:
	beam.visible=enabled
	if enabled:
		view_mode=View.CHASE
		cabin_yaw=0.
		cabin_pitch=-.13
	if not enabled:
		stop_material.emission_energy_multiplier=.55
		sprung.rotation=Vector3.ZERO
		controls.rotation=Vector3.ZERO
		visual_steer=0.
		for wheel in wheels: wheel.get_parent_node_3d().rotation.y=0.

func ground_sample()->float:
	ground_probes=0
	var compression:=0.
	var state:=get_world_3d().direct_space_state
	for i in range(axle_points.size()):
		var from:=to_global(axle_points[i]+Vector3.UP*.60)
		var to:=from-Vector3.UP*1.20
		var query:=PhysicsRayQueryParameters3D.create(from,to,1,[get_rid()])
		collision_checks+=1
		var hit:=state.intersect_ray(query)
		wheel_travel[i]=0.
		if not hit.is_empty() and hit.normal.y>.55:
			ground_probes+=1
			wheel_travel[i]=clampf(.60-from.distance_to(hit.position),-.26,.25)
			compression+=wheel_travel[i]
	return compression/maxi(1,ground_probes)

func take_damage(amount:float)->void:
	condition=maxf(0.,condition-amount)

func tick(dt:float,inputs:Vector2,handbrake:bool)->void:
	var started:=Time.get_ticks_usec()
	last_impact=maxf(0.,last_impact-dt)
	var spring:=ground_sample()
	var supported:=ground_probes>=2 or is_on_floor()
	suspension_impulse=absf(last_spring-spring) if supported and absf(speed)>4. else 0.
	if not last_supported and supported and absf(speed)>5.: suspension_impulse=maxf(.16,suspension_impulse)
	last_supported=supported
	last_spring=spring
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
	if handbrake and supported and is_zero_approx(speed):
		var stopped:=Vector2(velocity.x,velocity.z).move_toward(Vector2.ZERO,dt*16.)
		velocity.x=stopped.x
		velocity.z=stopped.y
	velocity.y=-.25 if is_on_floor() else maxf(-28.,velocity.y-18.8*dt)
	var incoming:=velocity
	var before:=global_position
	var rolling:=absf(speed)>.05 or Vector2(velocity.x,velocity.z).length()>.07
	move_and_slide()
	var traveled:=(global_position-before).dot(-global_basis.z) if rolling else 0.
	for index in range(get_slide_collision_count()):
		var hit:=get_slide_collision(index)
		if hit.get_normal().y>.58: continue
		var alignment:=absf(hit.get_normal().dot(global_basis.z))
		if alignment<.30: continue
		speed*=.26
		var strength:=maxf(0.,-incoming.dot(hit.get_normal()))
		if strength>2.5 and last_impact<=0.:
			last_impact=.58
			var object:=hit.get_collider()
			var surface:=StringName(object.get_meta(&"impact_surface",&"metal")) if object!=null else &"metal"
			var sensitivity:=.66 if surface==&"wood" else .83 if surface==&"vehicle" else 1.
			var damage:=clampf((strength-5.)*1.22*sensitivity,0.,26.)
			take_damage(damage)
			impact.emit(damage,hit.get_position(),hit.get_normal(),surface,strength)
		break
	if supported and absf(drive)>.05:
		energy=maxf(0.,energy-dt*float(tuning.energy)*absf(drive)*(1.+absf(speed)/cap))
	braking=handbrake or (signf(drive)!=signf(speed) and absf(drive)>.1 and absf(speed)>1.)
	visual_steer=lerpf(visual_steer,inputs.x*clampf(absf(speed)/1.2+.36,.36,1.),1.-exp(-dt*11.))
	if variant==&"bike": controls.rotation.y=-visual_steer*.38
	else: controls.quaternion=Quaternion(Vector3.UP.rotated(Vector3.RIGHT,WHEEL_TILT),-visual_steer*.48)
	sprung.position.y=lerpf(sprung.position.y,spring*.48,1.-exp(-dt*12.))
	var roll:=-steering*(.58 if variant==&"bike" else .103)
	sprung.rotation.z=lerpf(sprung.rotation.z,roll,1.-exp(-dt*6.5))
	sprung.rotation.x=lerpf(sprung.rotation.x,-.047 if braking else drive*.025,1.-exp(-dt*8.))
	for i in range(wheels.size()):
		var wheel:=wheels[i]
		var axle:=wheel.get_parent_node_3d()
		axle.rotation.y=-visual_steer*(.38 if variant==&"bike" else .30) if wheel_front[i] else 0.
		var travel:=.5*(wheel_travel[2*i]+wheel_travel[2*i+1]) if variant==&"bike" else wheel_travel[i]
		axle.position.y=lerpf(axle.position.y,wheel_radii[i]+travel*.30,1.-exp(-dt*14.))
		wheel.rotation.x=fposmod(wheel.rotation.x+traveled/wheel_radii[i],TAU)
	stop_material.emission_energy_multiplier=2.5 if braking else .55
	if cabin!=null: cabin.update_speed(speed)
	update_camera(dt)
	physics_peak_us=maxi(physics_peak_us,Time.get_ticks_usec()-started)

func cycle_view(allow_cockpit:=true) -> Camera3D:
	view_mode=(view_mode+1) % (3 if cockpit!=null and allow_cockpit else 2) as View
	if view_mode==View.CLOSE:
		orbit=-1.97 if variant==&"suv" else -1.62
		manual_look=5.
	elif view_mode==View.CHASE:
		orbit=0.
	return cockpit if view_mode==View.COCKPIT else view

func update_camera(dt:float)->void:
	manual_look=maxf(0.,manual_look-dt)
	if manual_look<=0. and absf(speed)>4.: orbit=lerp_angle(orbit,0.,dt*2.2)
	if cockpit!=null:
		cockpit.rotation.y=lerp_angle(cockpit.rotation.y,cabin_yaw,1.-exp(-dt*13.))
		cockpit.rotation.x=lerp_angle(cockpit.rotation.x,cabin_pitch,1.-exp(-dt*13.))
	pivot.rotation.x=lerp_angle(pivot.rotation.x,pitch,1.-exp(-dt*12.))
	pivot.rotation.y=lerp_angle(pivot.rotation.y,orbit,1.-exp(-dt*14.))
	var close:=view_mode==View.CLOSE
	var boom_length:=float(tuning.camera)*.60 if close else float(tuning.camera)+absf(speed)*.075
	arm.spring_length=lerpf(arm.spring_length,boom_length,1.-exp(-dt*4.4))
	view.fov=lerpf(view.fov,62. if close else 64.+absf(speed)*.26,1.-exp(-dt*4.))

func look(relative:Vector2,sensitivity:float)->void:
	if view_mode==View.COCKPIT:
		cabin_yaw=clampf(cabin_yaw-relative.x*.004*sensitivity,-.48,.48)
		cabin_pitch=clampf(cabin_pitch-relative.y*.0036*sensitivity,-.36,.13)
		return
	orbit=wrapf(orbit-relative.x*.0040*sensitivity,-PI,PI)
	pitch=clampf(pitch-relative.y*.0036*sensitivity,-.73,-.055)
	manual_look=2.45

func record()->Dictionary:
	return {"position":global_position,"yaw":rotation.y,"energy":energy,"condition":condition,"livery":livery}
