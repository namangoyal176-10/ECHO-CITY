extends "res://enemies/watcher.gd"

const RIG=preload("res://assets/art6/essentials/Enemy_Trilobite.glb")
var barrier:MeshInstance3D
var barrier_material:StandardMaterial3D
var absorbed_left:=0.

func _ready() -> void:
	ground=true
	local_chase=true
	base_health=145
	super._ready()
	brain.profile.chase_speed=2.05
	brain.profile.patrol_speed=1.10
	brain.profile.windup=1.20
	brain.profile.attack_cooldown=2.45
	shell.scale=Vector3(1.18,.97,1.20)
	for mesh:MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		for index in mesh.mesh.get_surface_count():
			var source:=mesh.get_active_material(index) as StandardMaterial3D
			if source==null or source.emission_enabled: continue
			var finish:=source.duplicate() as StandardMaterial3D
			finish.albedo_color=Color("#877052")
			finish.roughness=.51
			mesh.set_surface_override_material(index,finish)
	var collider:=hit_volume.get_child(0) as CollisionShape3D
	var capsule:=collider.shape as CapsuleShape3D
	capsule.radius=.73
	capsule.height=1.86
	collider.position.y=.93
	contact_capsule.radius=.57
	barrier=MeshInstance3D.new()
	var plate:=SphereMesh.new()
	plate.radius=.80
	plate.height=1.60
	plate.radial_segments=16
	plate.rings=8
	barrier.mesh=plate
	barrier.position=Vector3(0.,.93,-.51)
	barrier.scale=Vector3(1.04,1.07,.24)
	barrier.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barrier_material=StandardMaterial3D.new()
	barrier_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	barrier_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	barrier.material_override=barrier_material
	add_child(barrier)

func optics_kind() -> StringName:
	return &"titan"

func optic_position() -> Vector3:
	return Vector3(0,1.12,-.63)

func rig_scene() -> PackedScene:
	return RIG

func encounter_name() -> String:
	return "TITAN"

func motor_cue() -> StringName:
	return &"titan"

func armor_hint() -> String:
	return "Titan front shield · flank, Suit Pulse or THUNDER"

func strike_damage() -> int:
	return 25

func shields(source:Vector3) -> bool:
	if disrupted>0.: return false
	if not source.is_finite(): return true
	var direction:=source-global_position
	direction.y=0.
	return (-global_basis.z).dot(direction.normalized())>=-.12

func receive_energy(amount:int,disable:float,source:=Vector3.INF) -> void:
	if defeated: return
	if shields(source):
		absorbed_left=.28
		if disable>0.: apply_pulse(disable)
		else: hear(source,1.)
		return
	super.receive_energy(amount,disable,source)

func step(dt:float,target:Vector3,stealth:=0.) -> void:
	super.step(dt,target,stealth)
	absorbed_left=maxf(0.,absorbed_left-dt)
	barrier.visible=not defeated and disrupted<=0.
	var tint:=Color(.21,.60,1.,.15+absorbed_left*1.45)
	if state==State.CHARGE: tint=tint.lerp(Color(1.,.55,.23,.30),.7)
	barrier_material.albedo_color=tint
