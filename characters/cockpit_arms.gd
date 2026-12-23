extends RefCounted

const EXTERIOR_BODY := 1 << 18
const INTERIOR_ARMS := 1 << 19
const LIMBS: Array[StringName] = [
	&"LeftForeArm", &"LeftHand", &"RightForeArm", &"RightHand",
]
static var arm_meshes:Dictionary={}

var source: MeshInstance3D
var arms: MeshInstance3D
var original_layers: int

func equip(suit: Node3D) -> void:
	if not is_instance_valid(arms):
		var skeleton: Skeleton3D = suit.find_children("*","Skeleton3D",true,false).front()
		for candidate: MeshInstance3D in suit.find_children("*","MeshInstance3D",true,false):
			if candidate.skin!=null:
				source=candidate
				break
		if source==null: return
		var arm_mesh:ArrayMesh=arm_meshes.get(source.mesh)
		if arm_mesh==null:
			arm_mesh=build_mesh(source,skeleton)
			arm_meshes[source.mesh]=arm_mesh
		if arm_mesh.get_surface_count()==0: return
		arms=MeshInstance3D.new()
		arms.name="CockpitArms"
		arms.mesh=arm_mesh
		arms.skin=source.skin
		arms.layers=INTERIOR_ARMS
		arms.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arms.transform=source.transform
		source.get_parent().add_child(arms)
		arms.skeleton=arms.get_path_to(skeleton)
		arms.set_surface_override_material(0,source.get_active_material(0))
	original_layers=source.layers
	source.layers=EXTERIOR_BODY
	arms.show()

func release() -> void:
	if not is_instance_valid(arms): return
	source.layers=original_layers
	arms.hide()

static func build_mesh(instance: MeshInstance3D, skeleton: Skeleton3D) -> ArrayMesh:
	var mesh:=ArrayMesh.new()
	var data:=instance.mesh.surface_get_arrays(0)
	var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array=data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var count:int=data[Mesh.ARRAY_VERTEX].size()
	var stride:=bones.size()/count
	var limb_bindings:=PackedByteArray()
	limb_bindings.resize(instance.skin.get_bind_count())
	for index in limb_bindings.size():
		var joint:=instance.skin.get_bind_name(index)
		if joint.is_empty(): joint=skeleton.get_bone_name(instance.skin.get_bind_bone(index))
		limb_bindings[index]=int(joint in LIMBS)
	var matches:=PackedByteArray()
	matches.resize(count)
	for vertex in count:
		var arm_weight:=0.
		for influence in stride:
			var offset:=vertex*stride+influence
			arm_weight+=weights[offset]*limb_bindings[bones[offset]]
		matches[vertex]=int(arm_weight>.55)
	var selected:=PackedInt32Array()
	for index in range(0,indices.size(),3):
		var a:=indices[index]
		var b:=indices[index+1]
		var c:=indices[index+2]
		if matches[a] and matches[b] and matches[c]:
			selected.append(a)
			selected.append(b)
			selected.append(c)
	if selected.is_empty(): return mesh
	data[Mesh.ARRAY_INDEX]=selected
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},instance.mesh.surface_get_format(0)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return mesh
