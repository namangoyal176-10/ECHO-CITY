extends RefCounted

const MUZZLES := [Vector3(0,.104,-.664),Vector3(0,.16,-.16),Vector3(0,.17,-.216)]
const LENGTHS := [.88,.48,.62]
const IMPORTS := ["", "res://assets/armory/inferno.glb", "res://assets/armory/thunder.glb"]
const GRIP := [Vector3.ZERO,Vector3(0,.095,.075),Vector3(0,.13,.09)]

static func create(slot: int) -> Node3D:
	var grip:=Node3D.new()
	grip.name=["EchoX1","Inferno","Thunder"][slot]
	if slot==0:
		build_rifle(grip)
		return grip
	var packed:PackedScene=load(IMPORTS[slot])
	var model:Node3D=packed.instantiate()
	grip.add_child(model)
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var transform_to_grip:=mesh.transform
		var ancestor:=mesh.get_parent_node_3d()
		while ancestor!=grip:
			transform_to_grip=ancestor.transform*transform_to_grip
			ancestor=ancestor.get_parent_node_3d()
		var box:=transform_to_grip*mesh.get_aabb()
		bounds=box if first else bounds.merge(box)
		first=false
	var fit:float=LENGTHS[slot]/maxf(.01,bounds.size.z)
	model.scale*=fit
	model.position=GRIP[slot]-bounds.get_center()*fit
	return grip

static func finish(color: Color, metal: float, glow := 0.0) -> StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.albedo_color=color
	material.metallic=metal
	material.roughness=.34
	material.emission_enabled=glow>0.
	material.emission=color
	material.emission_energy_multiplier=glow
	return material

static func piece(parent: Node3D, geometry: Mesh, center: Vector3, material: Material) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=geometry
	part.position=center
	part.material_override=material
	parent.add_child(part)
	return part

static func slab(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> void:
	var box:=BoxMesh.new()
	box.size=size
	piece(parent,box,center,material)

static func extrusion(width: float, outline: PackedVector2Array) -> ArrayMesh:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points:=Geometry2D.triangulate_polygon(outline)
	for index in range(0,points.size(),3):
		for side in [-1.,1.]:
			for offset in ([0,1,2] if side<0. else [2,1,0]):
				var uv:=outline[points[index+offset]]
				surface.add_vertex(Vector3(side*width*.5,uv.y,uv.x))
	for index in outline.size():
		var a:=outline[index]
		var b:=outline[(index+1)%outline.size()]
		for point in [Vector3(-width*.5,a.y,a.x),Vector3(width*.5,b.y,b.x),Vector3(-width*.5,b.y,b.x),Vector3(-width*.5,a.y,a.x),Vector3(width*.5,a.y,a.x),Vector3(width*.5,b.y,b.x)]:
			surface.add_vertex(point)
	surface.generate_normals()
	return surface.commit()

static func build_rifle(parent: Node3D) -> void:
	var chassis:=finish(Color("#394754"),.68)
	var dark:=finish(Color("#111c29"),.27)
	var metal:=finish(Color("#81959a"),.73)
	var pulse:=finish(Color("#45efeb"),.16,1.75)
	var shell:=extrusion(.112,PackedVector2Array([
		Vector2(-.63,.09),Vector2(-.54,.175),Vector2(-.24,.175),Vector2(-.16,.22),
		Vector2(.045,.22),Vector2(.11,.155),Vector2(.245,.148),Vector2(.245,.018),
		Vector2(.15,-.012),Vector2(.065,.044),Vector2(-.38,.018),Vector2(-.55,.022)
	]))
	chassis.cull_mode=BaseMaterial3D.CULL_DISABLED
	piece(parent,shell,Vector3.ZERO,chassis)
	slab(parent,Vector3(0.,-.025,0.),Vector3(.085,.19,.085),dark)
	slab(parent,Vector3(0.,.062,.22),Vector3(.123,.145,.043),dark)
	slab(parent,Vector3(0.,.22,-.085),Vector3(.08,.065,.19),dark)
	slab(parent,Vector3(0.,.265,-.10),Vector3(.065,.022,.051),pulse)
	slab(parent,Vector3(0.,.105,-.618),Vector3(.136,.114,.075),metal)
	slab(parent,Vector3(0.,.104,-.66),Vector3(.08,.053,.014),pulse)
	slab(parent,Vector3(0.,-.015,-.24),Vector3(.073,.093,.144),metal)
	for side in [-1,1]:
		slab(parent,Vector3(side*.057,.104,-.355),Vector3(.014,.043,.40),dark)
		slab(parent,Vector3(side*.066,.107,-.354),Vector3(.006,.022,.368),pulse)
		for index in range(4):
			slab(parent,Vector3(side*.073,.110,-.53+index*.105),Vector3(.014,.066,.025),metal)
