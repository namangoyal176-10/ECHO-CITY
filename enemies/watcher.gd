extends Node3D

const SHELL = preload("res://assets/watcher.glb")
enum State { PATROL, PURSUE, CHARGE, DISRUPTED }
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
	shell=SHELL.instantiate()
	shell.scale=Vector3.ONE*1.38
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
	patrol_time+=dt
	cooldown=maxf(0.,cooldown-dt)
	if disrupted>0:
		disrupted=maxf(0.,disrupted-dt)
		global_position.y=move_toward(global_position.y,.91,dt*.46)
		shell.rotation.z=sin(patrol_time*15.)*.11
		return
	if not animator.is_playing(): animator.play("Idle")
	shell.rotation.z=move_toward(shell.rotation.z,0.,dt)
	var delta:=target-global_position
	var distance:=delta.length()
	var alert:=target.z> -4.70 and distance<8.75 and clear_line(global_position,target)
	var next:=Vector3(2.5+sin(patrol_time*.68)*1.02,1.35,-.65+cos(patrol_time*.68)*1.38)
	if alert:
		rotation.y=lerp_angle(rotation.y,atan2(-delta.x,-delta.z),1.-exp(-10.*dt))
		state=State.PURSUE
		update_signal(Color("#ff814f"))
		next=global_position
		if distance>2.3:
			next=Vector3(target.x,1.35,clampf(target.z,-4.3,7.2))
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
	var proposed:=global_position.move_toward(next,dt*(2.1 if alert else 1.30))
	if clear_line(global_position,proposed):
		global_position=proposed
	global_position.y=move_toward(global_position.y,1.39+sin(patrol_time*3.)*.1,dt*.8)

func update_signal(color: Color) -> void:
	scanner.light_color=color
	optic_finish.albedo_color=color
	optic_finish.emission=color
