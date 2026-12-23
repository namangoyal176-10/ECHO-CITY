extends "res://enemies/watcher.gd"

const RUNNER_RIG=preload("res://assets/art6/essentials/Enemy_QuadShell.glb")

func rig_scene() -> PackedScene:
	return RUNNER_RIG

func optics_kind() -> StringName:
	return &"stalker"

func optic_position() -> Vector3:
	return Vector3(0,.58,-.48)

func _ready() -> void:
	ground=true
	melee_only=true
	base_health=68
	super._ready()
	brain.profile.chase_speed=4.65
	brain.profile.patrol_speed=1.65
	brain.profile.hearing_range=13.
	brain.profile.windup=.72
	brain.profile.attack_cooldown=1.55
	shell.scale=Vector3(.64,.52,.86)
	for mesh:MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		for index in mesh.mesh.get_surface_count():
			var source:=mesh.get_active_material(index) as StandardMaterial3D
			if source==null or source.emission_enabled: continue
			var finish:=source.duplicate() as StandardMaterial3D
			finish.albedo_color=Color("#7e538b")
			mesh.set_surface_override_material(index,finish)
	var collider:=hit_volume.get_child(0) as CollisionShape3D
	collider.position.y=.57
	(collider.shape as CapsuleShape3D).height=1.14

func encounter_name() -> String:
	return "STALKER"

func motor_cue() -> StringName:
	return &"stalker"

func attack_reach() -> float:
	return 1.69

func strike_damage() -> int:
	return 20

func eye() -> Vector3:
	return global_position+Vector3.UP*.72
