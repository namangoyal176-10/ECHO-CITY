extends "res://enemies/watcher.gd"

# A faster, narrower-scanning quadruped that investigates sound longer.
func _ready() -> void:
	ground=true
	super._ready()
	brain.profile=brain.profile.duplicate()
	brain.profile.sight_range=15.
	brain.profile.half_fov=42.
	brain.profile.hearing_range=11.
	brain.profile.search_seconds=5.
	brain.profile.patrol_speed=1.85
	brain.profile.chase_speed=4.1
	brain.profile.windup=.98
	brain.profile.attack_range=3.4
	health=82
	shell.scale=Vector3(1.28,1.32,1.75)
	for mesh:MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		for index in range(mesh.mesh.get_surface_count()):
			var source:=mesh.get_active_material(index) as BaseMaterial3D
			if source==null or source.emission_enabled: continue
			var skin:=source.duplicate() as BaseMaterial3D
			skin.albedo_color=Color("#8a6446")
			mesh.set_surface_override_material(index,skin)

func update_signal(color:Color) -> void:
	super.update_signal(Color("#ffa259") if color==Color("#6ce7ec") else color)
