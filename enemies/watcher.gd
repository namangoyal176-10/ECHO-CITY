extends Node3D

const SHELL = preload("res://assets/watcher.glb")
enum State { PATROL, PURSUE, CHARGE, DISRUPTED }
var ground:=false
var route:PackedVector3Array
var route_step:=0
var patrol_only:=false
var pursuit_limits:=Rect2()
var health:=100
var defeated:=false
var protected_hull:=false
var hit_flash:=0.
var hit_volume:Area3D
var origin:Vector3
var state := State.PATROL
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
signal stunned

func _ready() -> void:
	origin=position
	var scene:PackedScene=load("res://assets/blackout/sentinel.glb") if ground else SHELL
	shell=scene.instantiate()
	shell.scale=Vector3.ONE*(1.55 if ground else 1.38)
	add_child(shell)
	animator=shell.find_children("*","AnimationPlayer",true,false).front()
	animator.get_animation("Idle").loop_mode=Animation.LOOP_LINEAR
	animator.play("Idle")
	var found:=shell.find_children("*","MeshInstance3D",true,false)
	for mesh in found:
		for index in range(mesh.get_surface_override_material_count()):
			var original: Material=mesh.get_active_material(index)
			if not original is StandardMaterial3D or original.emission_enabled: continue
			var metal: StandardMaterial3D=original.duplicate()
			metal.albedo_color=metal.albedo_color.lerp(Color("#414c62"),.47)
			metal.metallic=.58
			metal.roughness=.43
			mesh.set_surface_override_material(index,metal)
	scanner=OmniLight3D.new()
	scanner.omni_range=2.5
	scanner.light_energy=.68
	scanner.position.y=-.23
	add_child(scanner)
	var sphere:=SphereMesh.new()
	sphere.radius=.135
	sphere.height=.27
	sphere.radial_segments=12
	sphere.rings=6
	optic=MeshInstance3D.new()
	optic.mesh=sphere
	optic.position=Vector3(0,-.03,-.34)
	optic_finish=StandardMaterial3D.new()
	optic_finish.emission_enabled=true
	optic_finish.emission_energy_multiplier=2.0
	optic.material_override=optic_finish
	add_child(optic)
	update_signal(Color("#eb854a"))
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

func receive_energy(amount:int,disable:float) -> void:
	if defeated: return
	health=maxi(1 if protected_hull else 0,health-amount)
	hit_flash=.16
	if health==0:
		defeated=true
		hit_volume.set_deferred("collision_layer",0)
		scanner.visible=false
		optic.visible=false
		if animator.has_animation("Death"): animator.play("Death",.13)
		else: shell.rotation.z=.53
	elif disable>0:
		apply_pulse(disable)

func apply_pulse(duration: float) -> void:
	disrupted=duration
	charge_left=0
	state=State.DISRUPTED
	animator.pause()
	update_signal(Color("#52ecff"))
	stunned.emit()

func clear_line(from: Vector3, to: Vector3) -> bool:
	var ray:=PhysicsRayQueryParameters3D.create(from,to,1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func step(dt: float, target: Vector3) -> void:
	if defeated: return
	hit_flash=maxf(0.,hit_flash-dt)
	patrol_time+=dt
	cooldown=maxf(0.,cooldown-dt)
	if disrupted>0:
		disrupted=maxf(0.,disrupted-dt)
		if not ground: global_position.y=move_toward(global_position.y,.91,dt*.46)
		shell.rotation.z=sin(patrol_time*15.)*.11
		return
	if not animator.is_playing(): animator.play("Idle")
	shell.rotation.z=move_toward(shell.rotation.z,0.,dt)
	var delta:=target-global_position-(Vector3.UP*.80 if ground else Vector3.ZERO)
	var distance:=delta.length()
	var alert:=target.z> -4.70 and target.z<4.15 and distance<8.75 and clear_line(global_position+(Vector3.UP*.8 if ground else Vector3.ZERO),target)
	if not route.is_empty():
		alert=not patrol_only and pursuit_limits.has_point(Vector2(target.x,target.z)) and absf(delta.y)<2.1 and distance<8.75 and clear_line(global_position+(Vector3.UP*.8 if ground else Vector3.ZERO),target)
	var next:=origin+Vector3(sin(patrol_time*.68)*1.02,0,-.65+cos(patrol_time*.68)*1.38)
	if not route.is_empty():
		if global_position.distance_to(route[route_step])<.28:
			route_step=(route_step+1)%route.size()
		next=route[route_step]
	if alert:
		rotation.y=lerp_angle(rotation.y,atan2(-delta.x,-delta.z),1.-exp(-10.*dt))
		state=State.PURSUE
		update_signal(Color("#ff814f"))
		next=global_position
		if distance>2.3:
			next=Vector3(target.x,origin.y,target.z if not route.is_empty() else clampf(target.z,-4.3,5.9))
		if charge_left>0:
			state=State.CHARGE
			charge_left=maxf(0.,charge_left-dt)
			update_signal(Color("#ffd063"))
			if charge_left==0.:
				cooldown=2.0
				if distance<4.25: attack.emit()
		elif distance<3.9 and cooldown==0.:
			charge_left=.75
			warning.emit()
	else:
		state=State.PATROL
		charge_left=0.
		update_signal(Color("#e88b57"))
	var prior:=global_position
	var proposed:=global_position.move_toward(next,dt*(2.1 if alert else 1.30))
	var lift:=Vector3.UP*.6 if ground else Vector3.ZERO
	var advance:=clear_line(global_position+lift,proposed+lift)
	if advance and not route.is_empty():
		var along:=proposed-global_position
		var lateral:=Vector3(-along.z,0.,along.x).normalized()*.32
		advance=clear_line(global_position+lift+lateral,proposed+lift+lateral) and clear_line(global_position+lift-lateral,proposed+lift-lateral)
		if not advance and not alert: route_step=(route_step+1)%route.size()
	if advance:
		global_position=proposed
	if not ground: global_position.y=move_toward(global_position.y,1.39+sin(patrol_time*3.)*.1,dt*.8)
	elif animator.has_animation("Walk"):
		var movement:="Walk" if prior.distance_squared_to(global_position)>.00001 else "Idle"
		if animator.current_animation!=movement: animator.play(movement,.14)
	if hit_flash>0.: update_signal(Color("#ffd9b1"))

func update_signal(color: Color) -> void:
	scanner.light_color=color
	optic_finish.albedo_color=color
	optic_finish.emission=color
