extends Node3D

const SHELL = preload("res://assets/art6/essentials/Enemy_EyeDrone.glb")
const SENTINEL_SHELL = preload("res://assets/blackout/sentinel.glb")
const OPTICS=preload("res://enemies/optics.gd")
const DIFFICULTY=preload("res://enemies/combat_difficulty.gd")
const BRAIN=preload("res://enemies/robot_brain.gd")
const State=BRAIN.State
const WATCHER_PROFILE=preload("res://enemies/watcher_profile.tres")
const SENTINEL_PROFILE=preload("res://enemies/sentinel_profile.tres")
const SENSOR_INTERVAL:=.11
var brain:=BRAIN.new()
var state:int:
	get: return brain.state
var nav:NavigationAgent3D
var nav_elapsed:=0.
var nav_goal:=Vector3.INF
var sensor_elapsed:=0.
var have_seen:=false
var local_chase:=false
var attack_allowed:=true
var reposition_goal:=Vector3.INF
var bypass_goal:=Vector3.INF
var bypass_left:=0.
var search_side:=1.
var rig_rest:=Vector3.ZERO
var blocked_time:=0.
var scan_mesh:MeshInstance3D
var impact:MeshInstance3D
var windup_fired:=false
var noise_time:=0.
var nav_queries:=0
var vision_checks:=0
var attack_count:=0
var ground:=false
var callsign:=""
var melee_only:=false
var difficulty:=1
var base_health:=100
var maximum_health:=100
var shot_target:=Vector3.ZERO
var melee:=false
var flank_side:=1.
var tracking:=false
var release_left:=0.
var aim_marker:MeshInstance3D
var aim_finish:StandardMaterial3D
var contact_warning:MeshInstance3D
var collision_probe:SphereShape3D
var clearance:PhysicsShapeQueryParameters3D
var route:PackedVector3Array
var route_step:=0
var patrol_only:=false
var pursuit_limits:=Rect2()
var health:=100
var defeated:=false
var protected_hull:=false
var hit_flash:=0.
var hit_volume:Area3D
var vehicle_contact:AnimatableBody3D
var contact_capsule:CapsuleShape3D
var nearby_actor:=Vector3.INF
const ACTOR_LAYER:=32
var origin:Vector3
var patrol_time := 0.0
var disrupted := 0.0
var charge_left := 0.0
var cooldown := 0.0
var shell: Node3D
var scanner: OmniLight3D
var optic: MeshInstance3D
var optic_finish: StandardMaterial3D
var animator: AnimationPlayer

signal warning
signal attack
signal strike(start: Vector3, target: Vector3, damage: int, contact: bool)
signal destroyed
signal stunned
signal alarm(position:Vector3)
signal motor(position:Vector3)

func _ready() -> void:
	origin=position
	brain.profile=(SENTINEL_PROFILE if ground else WATCHER_PROFILE).duplicate()
	configure_difficulty(difficulty)
	if not ground:
		collision_probe=SphereShape3D.new()
		collision_probe.radius=.39
		clearance=PhysicsShapeQueryParameters3D.new()
		clearance.shape=collision_probe
		clearance.collision_mask=1
	brain.memory=global_position
	if pursuit_limits.size==Vector2.ZERO: pursuit_limits=Rect2(-5.1,-4.76,10.2,8.94)
	add_to_group(&"city_robot")
	if ground:
		nav=NavigationAgent3D.new()
		nav.path_desired_distance=.085
		nav.target_desired_distance=.45
		nav.path_max_distance=1.2
		add_child(nav)
	if route.is_empty():
		route=PackedVector3Array([origin,origin+Vector3(-1.65,.20,.60),origin+Vector3(-1.18,.11,-1.48),origin+Vector3(.75,.28,-1.72)])
		if ground:
			for index in route.size(): route[index].y=origin.y
	var scene:=rig_scene()
	shell=scene.instantiate()
	shell.scale=Vector3.ONE*(1.24 if optics_kind()==&"sentinel" else .79 if ground else 1.02)
	add_child(shell)
	rig_rest=shell.position
	animator=shell.find_children("*","AnimationPlayer",true,false).front()
	for clip in ["Idle","Walk","Run"]:
		if animator.has_animation(clip): animator.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	animator.play("Idle")
	var found:=shell.find_children("*","MeshInstance3D",true,false)
	for mesh in found:
		for index in range(mesh.get_surface_override_material_count()):
			var original: Material=mesh.get_active_material(index)
			if not original is StandardMaterial3D or original.emission_enabled: continue
			var metal: StandardMaterial3D=original.duplicate()
			metal.albedo_color=metal.albedo_color.lerp(Color("#414c62") if ground else Color("#729097"),.38)
			metal.metallic=.58
			metal.roughness=.46 if ground else .36
			mesh.set_surface_override_material(index,metal)
	scanner=OmniLight3D.new()
	scanner.omni_range=2.5
	scanner.light_energy=.68
	scanner.position.y=-.23
	add_child(scanner)
	scanner.distance_fade_enabled=true
	scanner.distance_fade_begin=14.
	scanner.distance_fade_length=8.
	optic_finish=StandardMaterial3D.new()
	optic_finish.emission_enabled=true
	optic_finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	optic_finish.emission_energy_multiplier=1.4 if ground else 1.8
	optic=OPTICS.mount(optics_kind(),optic_finish)
	optic.position=optic_position()
	add_child(optic)
	update_signal(Color("#83d7de"))
	if DisplayServer.get_name()!="headless":
		create_effects()
	hit_volume=Area3D.new()
	hit_volume.collision_layer=4
	hit_volume.collision_mask=0
	hit_volume.monitoring=false
	hit_volume.set_meta("energy_target",self)
	var hit_shape:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.46 if ground else .55
	capsule.height=1.54 if ground else 1.10
	hit_shape.shape=capsule
	hit_shape.position.y=.79 if ground else 0.
	hit_volume.add_child(hit_shape)
	add_child(hit_volume)
	vehicle_contact=AnimatableBody3D.new()
	vehicle_contact.sync_to_physics=false
	vehicle_contact.collision_layer=16 | ACTOR_LAYER
	vehicle_contact.collision_mask=0
	var traffic_shape:=CollisionShape3D.new()
	contact_capsule=CapsuleShape3D.new()
	contact_capsule.radius=.42 if ground else .40
	contact_capsule.height=1.45 if ground else .92
	traffic_shape.shape=contact_capsule
	traffic_shape.position.y=.76 if ground else 0.
	vehicle_contact.add_child(traffic_shape)
	add_child(vehicle_contact)

func optics_kind() -> StringName:
	return &"sentinel" if ground else &"watcher"

func optic_position() -> Vector3:
	return Vector3(0,.79,-.28) if ground else Vector3(0,-.035,-.48)

func rig_scene() -> PackedScene:
	return SENTINEL_SHELL if ground else SHELL

func motor_cue() -> StringName:
	return &"servo" if ground else &"drone_scan"

func strike_damage() -> int:
	return 21 if melee else 17 if ground else 15

func armor_hint() -> String:
	return "Armor locked · disrupt with Suit Pulse"

func encounter_name() -> String:
	if not callsign.is_empty(): return callsign
	return "SENTINEL" if ground else "WATCHER"

func configure_difficulty(index: int) -> void:
	var ratio:=float(health)/maximum_health
	difficulty=index
	maximum_health=roundi(base_health*DIFFICULTY.HEALTH[index])
	health=roundi(maximum_health*ratio)
	brain.alert_delay=.26/DIFFICULTY.REACTION[index]

func create_effects() -> void:
	var fan:=CylinderMesh.new()
	fan.top_radius=.04
	fan.bottom_radius=.54
	fan.height=2.2
	fan.radial_segments=16
	var shade:=StandardMaterial3D.new()
	shade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color=Color(.28,.91,1.,.09)
	fan.material=shade
	scan_mesh=MeshInstance3D.new()
	scan_mesh.mesh=fan
	scan_mesh.position=Vector3(0,-.38,-1.16)
	scan_mesh.rotation.x=PI*.40
	scan_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scan_mesh)
	var spark:=ImmediateMesh.new()
	spark.surface_begin(Mesh.PRIMITIVE_LINES)
	for axis: Vector3 in [Vector3(.27,.26,-.13),Vector3(-.25,.20,.16),Vector3(.11,-.22,-.15),
			Vector3(-.12,-.21,-.21),Vector3(.06,.32,.22),Vector3(-.34,.04,-.16)]:
		spark.surface_add_vertex(axis*.24)
		spark.surface_add_vertex(axis)
	spark.surface_end()
	var spark_finish:=StandardMaterial3D.new()
	spark_finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_finish.albedo_color=Color("#a1f3ff")
	spark_finish.emission_enabled=true
	spark_finish.emission=Color("#b8f8ff")
	impact=MeshInstance3D.new()
	impact.mesh=spark
	impact.material_override=spark_finish
	impact.position=Vector3(0,.52 if ground else .10,-.27)
	impact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(impact)
	impact.hide()
	var beam:=BoxMesh.new()
	beam.size=Vector3(.026,1.,.026)
	aim_finish=StandardMaterial3D.new()
	aim_finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_finish.albedo_color=Color("#ffbf79")
	beam.material=aim_finish
	aim_marker=MeshInstance3D.new()
	aim_marker.mesh=beam
	aim_marker.top_level=true
	aim_marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aim_marker)
	aim_marker.hide()
	if ground and local_chase:
		var disc:=TorusMesh.new()
		disc.inner_radius=.65
		disc.outer_radius=.82
		disc.rings=24
		disc.ring_segments=5
		var glow:=StandardMaterial3D.new()
		glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color=Color("#ff9866")
		contact_warning=MeshInstance3D.new()
		contact_warning.mesh=disc
		contact_warning.material_override=glow
		contact_warning.top_level=true
		contact_warning.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(contact_warning)
		contact_warning.hide()

func receive_energy(amount:int,disable:float, source:=Vector3.INF) -> void:
	if defeated: return
	health=maxi(1 if protected_hull else 0,health-amount)
	hit_flash=.20
	if impact!=null: impact.rotation.z=patrol_time*1.8
	if health==0:
		defeated=true
		brain.transition(State.DEFEATED)
		hit_volume.set_deferred("collision_layer",0)
		vehicle_contact.set_deferred("collision_layer",0)
		scanner.visible=false
		optic.visible=false
		if scan_mesh!=null: scan_mesh.hide()
		if impact!=null:
			impact.show()
			var collapse:=create_tween()
			collapse.tween_property(impact,"scale",Vector3.ONE*2.2,.15)
			collapse.tween_callback(impact.hide)
		if aim_marker!=null: aim_marker.hide()
		if contact_warning!=null: contact_warning.hide()
		destroyed.emit()
		if not ground:
			create_tween().tween_property(shell,"position:y",-.77,.48).set_trans(Tween.TRANS_QUAD)
		play_clip("Death" if animator.has_animation("Death") else "BackFlip" if not ground else "Dead")
	elif disable>0:
		apply_pulse(disable)
	elif state==State.CHARGE and charge_left>.34 and amount>=40:
		charge_left=0.
		tracking=false
		cooldown=maxf(cooldown,.75)
		brain.transition(State.RECOVER)
		if aim_marker!=null: aim_marker.hide()
		if contact_warning!=null: contact_warning.hide()
	elif source.is_finite():
		hear(source,1.)

func apply_pulse(duration:float) -> void:
	if defeated: return
	disrupted=maxf(disrupted,duration)
	charge_left=0.
	tracking=false
	brain.visible=false
	brain.suspicion=0.
	brain.transition(State.DISRUPTED)
	if aim_marker!=null: aim_marker.hide()
	if contact_warning!=null: contact_warning.hide()
	animator.pause()
	update_signal(Color("#52ecff"))
	stunned.emit()

func eye() -> Vector3:
	return global_position+Vector3.UP*(.91 if ground else .02)

func clear_line(from:Vector3, to:Vector3) -> bool:
	if from.is_equal_approx(to): return true
	var ray:=PhysicsRayQueryParameters3D.create(from,to,1 | 8 if local_chase else 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func includes(at:Vector3) -> bool:
	return pursuit_limits.has_point(Vector2(at.x,at.z)) and absf(at.y-eye().y)<2.85

func hear(at:Vector3,loudness:float) -> void:
	if patrol_only or defeated or not includes(at): return
	var range_limit:float=brain.profile.hearing_range*loudness
	var distance:=eye().distance_to(at)
	if distance>range_limit: return
	if not clear_line(eye(),at): range_limit*=.46
	if distance>range_limit: return
	brain.listen(at,.34+loudness*.28)

func share_contact(at:Vector3) -> void:
	if not patrol_only and not defeated and includes(at): brain.receive_alert(at)

func perceive(target:Vector3,stealth:float) -> void:
	var offset:=target-eye()
	var distance:=offset.length()
	var planar:=Vector3(offset.x,0,offset.z).normalized()
	var forward:=-global_basis.z
	var center:=Vector3(forward.x,0,forward.z).normalized().dot(planar)
	var range_limit:float=brain.profile.sight_range*(.36 if stealth>.9 else lerpf(1.,.66,stealth))
	var cone:float=cos(deg_to_rad(brain.profile.half_fov))
	have_seen=false
	# A Stalker can reacquire a target that brushed past its front sensors.
	var in_cone:=center>=cone or (melee_only and distance<2.1)
	if not patrol_only and includes(target) and distance<range_limit and in_cone:
		vision_checks+=1
		have_seen=clear_line(eye(),target)
	if local_chase and not patrol_only and includes(target) and distance<3.0 and not have_seen:
		vision_checks+=1
		have_seen=clear_line(eye(),target)
	var rate:float=lerpf(brain.profile.peripheral_rate,brain.profile.notice_rate,clampf((center-cone)/(1.-cone),0.,1.))
	if local_chase: rate=maxf(rate,1.22 if distance<8.0 else .85)
	brain.observe(SENSOR_INTERVAL,target,have_seen,rate*DIFFICULTY.REACTION[difficulty]*lerpf(1.55,.72,stealth)*lerpf(1.35,.72,distance/maxf(.01,range_limit)))
	if brain.alarm:
		brain.alarm=false
		alarm.emit(brain.memory)

func step(dt:float,target:Vector3,stealth:=0.) -> void:
	if defeated: return
	nearby_actor=target
	hit_flash=maxf(0.,hit_flash-dt)
	release_left=maxf(0.,release_left-dt)
	patrol_time+=dt
	cooldown=maxf(0.,cooldown-dt)
	if disrupted>0.:
		disrupted=maxf(0.,disrupted-dt)
		shell.rotation.z=sin(patrol_time*19.)*.13
		if not ground: shell.position.y=move_toward(shell.position.y,-.38,dt*.66)
		if disrupted==0.:
			brain.transition(State.RECOVER)
			cooldown=maxf(cooldown,.65)
			play_clip("Idle")
		if scan_mesh!=null: scan_mesh.hide()
		if impact!=null: impact.visible=sin(patrol_time*27.)>.35
		return
	sensor_elapsed-=dt
	if sensor_elapsed<=0. and state!=State.RECOVER:
		sensor_elapsed=SENSOR_INTERVAL
		perceive(target,stealth)
	brain.tick(dt,horizontal_distance(brain.memory)<.68 if state in [State.INVESTIGATE,State.SEARCH] else horizontal_distance(route[route_step])<.54)
	var waypoint:=route[route_step]
	if state==State.PATROL and horizontal_distance(waypoint)<.34:
		route_step=(route_step+1)%route.size()
		waypoint=route[route_step]
	var facing:=waypoint
	var goal:=global_position
	var chase:float=brain.profile.chase_speed
	if local_chase: chase*=[.88,1.,1.15][difficulty]
	var speed:float=brain.profile.patrol_speed
	match state:
		State.PATROL,State.RETURN: goal=waypoint
		State.SUSPICIOUS,State.ALERT: facing=brain.memory
		State.INVESTIGATE,State.SEARCH:
			facing=brain.memory
			if horizontal_distance(brain.memory)>.63: goal=brain.memory
			else:
				facing=global_position+Vector3(sin(patrol_time*2.3),0,cos(patrol_time*2.3))
				if local_chase and state==State.SEARCH:
					var offset:Vector3=Vector3.RIGHT.rotated(Vector3.UP,search_side*brain.time_in_state*1.9)*1.15
					goal=inside_limits(brain.memory+offset)
		State.REPOSITION:
			facing=brain.memory
			speed=chase
			goal=reposition_goal
			if horizontal_distance(goal)<.30 or brain.time_in_state>.85:
				brain.transition(State.PURSUE if have_seen else State.SEARCH)
				goal=global_position
		State.PURSUE:
			facing=brain.memory
			speed=chase
			var reach:=attack_reach()
			var distance:=horizontal_distance(brain.memory)
			if local_chase:
				goal=engagement_goal(brain.memory,distance,reach)
			elif ground:
				if distance>(1.12 if melee_only else 1.29 if cooldown>.25 and distance<3.1 else 2.15): goal=brain.memory
			elif have_seen and cooldown>.50 and distance<reach and distance>1.6:
				var lateral:=global_position.direction_to(brain.memory).cross(Vector3.UP)*flank_side
				var step_goal:=global_position+lateral*1.45
				if pursuit_limits.has_point(Vector2(step_goal.x,step_goal.z)): goal=step_goal
				else: flank_side=-flank_side
			elif distance>2.25: goal=brain.memory
			if state==State.PURSUE and attack_allowed and cooldown<=0. and have_seen and eye().distance_to(target)<reach:
				shot_target=target
				melee=melee_only or (ground and eye().distance_to(target)<1.64)
				tracking=not melee
				charge_left=brain.profile.windup*DIFFICULTY.WINDUP[difficulty]
				if local_chase and melee_only and attack_count%2==1: charge_left*=.83
				windup_fired=false
				goal=global_position
				brain.transition(State.CHARGE)
				warning.emit()
		State.CHARGE:
			charge_left=maxf(0.,charge_left-dt)
			if tracking and charge_left>.34 and have_seen: shot_target=target
			elif charge_left<=.34: tracking=false
			facing=shot_target
			if charge_left==0. and not windup_fired:
				windup_fired=true
				flank_side=-flank_side
				cooldown=brain.profile.attack_cooldown*DIFFICULTY.RECOVERY[difficulty]
				release_left=.44
				var close_contact:=eye().distance_to(target)<1.8 and target.distance_to(shot_target)<1.05 and clear_line(eye(),target)
				if (melee and close_contact) or (not melee and clear_line(eye(),shot_target)):
					attack_count+=1
					attack.emit()
					var damage:=roundi(strike_damage()*DIFFICULTY.DAMAGE[difficulty])
					strike.emit(eye(),shot_target,damage,melee)
				if local_chase and have_seen and (not ground or melee_only):
					reposition_goal=side_goal(shot_target,1.75 if melee_only else 1.95,melee_only)
					brain.transition(State.REPOSITION)
				else: brain.transition(State.PURSUE if have_seen else State.SEARCH)
		State.IDLE: facing=global_position+Vector3(sin(patrol_time),0,cos(patrol_time))
	if state!=State.RECOVER: turn_toward(facing,dt)
	var moved:=false
	if release_left<=0.: moved=navigate_to(goal,speed,dt)
	animate(moved,dt)

func inside_limits(at:Vector3) -> Vector3:
	var low:=pursuit_limits.position+Vector2.ONE*.23
	var high:=pursuit_limits.end-Vector2.ONE*.23
	return Vector3(clampf(at.x,low.x,high.x),at.y,clampf(at.z,low.y,high.y))

func side_goal(at:Vector3,span:float,retreat:=false) -> Vector3:
	var toward:=Vector3(at.x-position.x,0.,at.z-position.z).normalized()
	var lateral:=toward.cross(Vector3.UP)*flank_side
	for side:float in [1.,-1.]:
		var candidate:=inside_limits(position+(lateral*side-toward*(.55 if retreat else -.23))*span)
		if horizontal_distance(candidate)>.5 and safe_step(position.lerp(candidate,.24)): return candidate
	return inside_limits(at)

func engagement_goal(at:Vector3,distance:float,reach:float) -> Vector3:
	if not ground:
		if distance>reach-.7: return inside_limits(at)
		if distance<1.5 or cooldown>.15 or not attack_allowed:
			return side_goal(at,1.8,distance<1.5)
		return position
	if melee_only: return inside_limits(at) if distance>1.18 else position
	if distance>(1.55 if optics_kind()==&"titan" else 2.5): return inside_limits(at)
	if cooldown>.25 and distance>1.65: return inside_limits(at)
	return position

func attack_reach() -> float:
	if local_chase and not ground: return 7.6
	return maxf(brain.profile.attack_range,6.4 if ground else 5.8)

func horizontal_distance(at:Vector3) -> float:
	return Vector2(at.x-global_position.x,at.z-global_position.z).length()

func turn_toward(at:Vector3,dt:float) -> void:
	var offset:=at-global_position
	if Vector2(offset.x,offset.z).length_squared()>.015:
		rotation.y=lerp_angle(rotation.y,atan2(-offset.x,-offset.z),1.-exp(-8.0*dt))

func obstructed(from:Vector3,to:Vector3) -> bool:
	var ray:=PhysicsRayQueryParameters3D.create(from,to,1 | 8 | ACTOR_LAYER,[vehicle_contact.get_rid()])
	ray.hit_from_inside=true
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func safe_step(candidate:Vector3)->bool:
	var offset:=candidate-global_position
	if nearby_actor.is_finite() and absf(eye().y-nearby_actor.y)<1.17:
		var next:=Vector2(candidate.x-nearby_actor.x,candidate.z-nearby_actor.z).length_squared()
		var separation:=contact_capsule.radius+.48
		var previous:=horizontal_distance(nearby_actor)
		if next<separation*separation and next<previous*previous: return false
	if not ground:
		var space:=get_world_3d().direct_space_state
		clearance.transform=Transform3D(Basis.IDENTITY,global_position)
		clearance.motion=offset
		if space.cast_motion(clearance)[0]<.999: return false
	var side:=Vector3(-offset.z,0,offset.x).normalized()*(.33 if ground else .40)
	var from:=global_position+Vector3.UP*(.45 if ground else 0.)
	var to:=from+offset
	return not (obstructed(from,to) or obstructed(from+side,to+side) or obstructed(from-side,to-side))

func navigate_to(goal:Vector3,speed:float,dt:float)->bool:
	if (horizontal_distance(goal) if ground else global_position.distance_to(goal))<.16: return false
	if local_chase: return move_in_engagement(goal,speed,dt)
	var waypoint:=goal
	if ground:
		goal.y=origin.y
		waypoint=goal
		nav_elapsed-=dt
		var needs_path:=not nav_goal.is_finite() or goal.distance_to(nav_goal)>.36 or blocked_time>.24
		if needs_path and nav_elapsed<=0. and NavigationServer3D.map_get_iteration_id(nav.get_navigation_map())>0:
			nav_elapsed=.32
			nav_goal=goal
			nav.target_position=goal
			nav_queries+=1
		if nav_queries>0 and not nav.is_navigation_finished():
			var next:=nav.get_next_path_position()
			if horizontal_distance(next)>.031: waypoint=next
		waypoint.y=origin.y
	else:
		waypoint.y=clampf(waypoint.y,origin.y-.05,origin.y+.90)
	var candidate:=global_position.move_toward(waypoint,speed*dt)
	if safe_step(candidate):
		global_position=candidate
		blocked_time=0.
		return true
	blocked_time+=dt
	var delta:=candidate-global_position
	for angle in [.68*flank_side,-.68*flank_side,1.35*flank_side,-1.35*flank_side]:
		var alternate:=global_position+delta.rotated(Vector3.UP,angle)
		if not pursuit_limits.has_point(Vector2(alternate.x,alternate.z)): continue
		if safe_step(alternate):
			global_position=alternate
			return true
	if blocked_time>.68:
		nav_elapsed=0.
		if state in [State.PATROL,State.RETURN]:
			route_step=(route_step+1)%route.size()
		elif state==State.PURSUE and not have_seen:
			brain.transition(State.SEARCH)
		blocked_time=0.
	return false

# Probe the immediate route first. A committed detour prevents alternating
# left and right every physics tick when a crate or car blocks the direct route.
func move_in_engagement(goal:Vector3,speed:float,dt:float) -> bool:
	bypass_left=maxf(0.,bypass_left-dt)
	goal=inside_limits(goal)
	goal.y=origin.y if ground else clampf(goal.y,origin.y-.10,origin.y+1.05)
	var use_bypass:=bypass_left>0. and horizontal_distance(bypass_goal)>.20
	var destination:=bypass_goal if use_bypass else goal
	var candidate:=position.move_toward(destination,speed*dt)
	if position.is_equal_approx(candidate): return false
	if safe_step(candidate):
		position=candidate
		blocked_time=0.
		return true
	bypass_left=0.
	blocked_time+=dt
	var forward:=Vector3(goal.x-position.x,0.,goal.z-position.z).normalized()
	for angle:float in [.82*flank_side,-.82*flank_side,1.48*flank_side,-1.48*flank_side,2.25*flank_side,-2.25*flank_side]:
		var direction:=forward.rotated(Vector3.UP,angle)
		var waypoint:=inside_limits(position+direction*1.9)
		if not ground: waypoint.y=clampf(position.y+.33,origin.y-.10,origin.y+1.12)
		var probe:=position.move_toward(waypoint,.52)
		if horizontal_distance(waypoint)>.44 and safe_step(probe):
			bypass_goal=waypoint
			bypass_left=.72
			position=position.move_toward(waypoint,speed*dt)
			return true
	if blocked_time>.55:
		search_side=-search_side
		flank_side=-flank_side
		if state in [State.PATROL,State.RETURN]: route_step=(route_step+1)%route.size()
		elif state==State.PURSUE and not have_seen: brain.transition(State.SEARCH)
		blocked_time=0.
	return false

func play_clip(clip:String) -> void:
	if clip in ["Death","Dead"] and animator.has_animation("TurnOff"): clip="TurnOff"
	var speed:=1.28 if clip=="Run" else 1.
	if clip=="Run" and not animator.has_animation(clip): clip="Walk"
	if clip=="Charging" and not animator.has_animation(clip): clip="Charge"
	if clip=="Attack" and not animator.has_animation(clip) and animator.has_animation("Shoot"): clip="Shoot"
	if clip=="Charge" and not animator.has_animation(clip): clip="Look" if animator.has_animation("Look") else "Idle"
	if not animator.has_animation(clip): clip="Idle"
	if animator.current_animation!=clip or not animator.is_playing(): animator.play(clip,.12,speed)

func animate(moved:bool,dt:float) -> void:
	var charging:=state==State.CHARGE
	var alert:=state in [State.PURSUE,State.ALERT,State.REPOSITION]
	var searching:=state in [State.SUSPICIOUS,State.INVESTIGATE,State.SEARCH]
	if contact_warning!=null:
		contact_warning.visible=charging and melee
		if contact_warning.visible:
			contact_warning.global_position=Vector3(shot_target.x,global_position.y+.12,shot_target.z)
			var width:=lerpf(.9,1.25,clampf(1.-charge_left,0.,1.))
			contact_warning.scale=Vector3(width,.18,width)
	if aim_marker!=null:
		aim_marker.visible=charging and not melee
		if aim_marker.visible:
			aim_finish.albedo_color=Color("#ffbf79") if tracking else Color("#ff7357")
			var line:=shot_target-eye()
			if line.length_squared()>.01:
				aim_marker.global_position=eye()+line*.5
				aim_marker.quaternion=Quaternion(Vector3.UP,line.normalized())
				aim_marker.scale=Vector3(1.,line.length(),1.)
	if release_left>0.: play_clip("Attack")
	elif charging: play_clip("Charging" if not ground else "Charge")
	elif hit_flash>.06 and animator.has_animation("Hit"): play_clip("Hit")
	elif not ground: play_clip("Idle")
	else: play_clip(("Run" if alert else "Walk") if moved else "Idle")
	if not ground:
		shell.position.y=lerpf(shell.position.y,sin(patrol_time*3.3)*.11,dt*5.)
		var pitch_goal:=-.12 if hit_flash>.06 else .092 if moved else -.075 if charging else 0.
		shell.rotation.x=lerpf(shell.rotation.x,pitch_goal,1.-exp(-dt*9.))
	var roll:=(-.15 if hit_flash>0. else
		flank_side*.17 if state==State.REPOSITION and not ground else
		.11*sin(patrol_time*7.0) if moved and not ground else 0.)
	shell.rotation.z=lerpf(shell.rotation.z,roll,dt*9.)
	if ground and local_chase:
		var recoil:=.14*(release_left/.44) if release_left>0. else -.065 if charging and melee else 0.
		shell.position.z=lerpf(shell.position.z,rig_rest.z+recoil,dt*12.)
		shell.rotation.x=lerpf(shell.rotation.x,-.11 if hit_flash>0. else .065 if moved and alert else 0.,dt*12.)
	if scan_mesh!=null:
		scan_mesh.visible=not ground and (searching or state==State.PATROL) and not patrol_only
		scan_mesh.rotation.z=.14*sin(patrol_time*2.)
	if impact!=null:
		impact.visible=hit_flash>0.
		if impact.visible: impact.scale=Vector3.ONE*(1.+(.20-hit_flash)*2.4)
	if moved or searching:
		noise_time-=dt
		if noise_time<=0.:
			noise_time=.35 if alert else .83
			motor.emit(global_position)
	var status_color:=(Color("#ffe193") if tracking or melee else Color("#ff8865")) if charging else Color("#ff7659") if alert else Color("#ffc074") if searching else Color("#6ce7ec")
	update_signal(Color("#e4ffff") if hit_flash>0. else status_color)

func update_signal(color: Color) -> void:
	var identity:Color={&"sentinel":Color("#8dcbe6"),&"watcher":Color("#9cebe1"),
		&"stalker":Color("#d2abfa"),&"titan":Color("#ffc784")}[optics_kind()]
	var signal_color:=color.lerp(identity,.55) if state in [State.IDLE,State.PATROL,State.RETURN] else color
	scanner.light_color=signal_color
	optic_finish.albedo_color=signal_color
	optic_finish.emission=signal_color
