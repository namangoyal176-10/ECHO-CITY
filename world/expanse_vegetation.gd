extends RefCounted

const FOUNDATION = preload("res://world/expanse_foundation.gd")
const WIND = preload("res://environments/foliage_wind.gdshader")
const MODELS := [
	preload("res://assets/expanse/pine.glb"),
	preload("res://assets/art6/nature/Pine_1.glb"),
	preload("res://assets/art6/nature/Pine_3.glb"),
	preload("res://assets/art6/nature/Fern_1.glb"),
]

var foliage: Array[Mesh] = []

func prepare() -> void:
	for index in MODELS.size():
		var source: Node3D = MODELS[index].instantiate()
		var mesh: Mesh = source.find_children("*","MeshInstance3D",true,false).front().mesh
		if index>0:
			mesh=mesh.duplicate()
			var leaf_surface := mesh.get_surface_count()-1
			var original := mesh.surface_get_material(leaf_surface) as BaseMaterial3D
			var wind := ShaderMaterial.new()
			wind.shader=WIND
			wind.set_shader_parameter(&"foliage",original.albedo_texture)
			wind.set_shader_parameter(&"height",2.4 if index==3 else 7.1)
			mesh.surface_set_material(leaf_surface,wind)
		foliage.append(mesh)
		source.free()

func plant(parent: Node3D, transforms: Array[Transform3D], ferns: Array[Transform3D], variant: int, quality: int) -> void:
	var detail_distance := [0.,72.,94.][quality] as float
	var distant := FOUNDATION.batch(parent,foliage[0],transforms,quality>0)
	distant.visibility_range_begin=detail_distance
	distant.visibility_range_begin_margin=6. if detail_distance>0. else 0.
	distant.visibility_range_end=230.
	if detail_distance<=0.: return
	var close: Array[Transform3D] = []
	for instance in transforms:
		close.append(instance.scaled_local(Vector3.ONE*.215))
	var detailed := FOUNDATION.batch(parent,foliage[1+variant],close,quality==2)
	detailed.visibility_range_end=detail_distance
	detailed.visibility_range_end_margin=6.
	if not ferns.is_empty():
		var understory := FOUNDATION.batch(parent,foliage[3],ferns)
		understory.visibility_range_end=43.
