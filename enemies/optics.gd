extends RefCounted

# One shared mesh per chassis. The outer housing, bevel, and recessed lens are separate surfaces.
static var designs:Dictionary={}
const PROFILES:={
	&"sentinel":[6,.23,.075,.075,Color("#728090")],
	&"watcher":[10,.14,.125,.06,Color("#58717c")],
	&"stalker":[6,.16,.055,.10,Color("#856989")],
	&"titan":[8,.26,.105,.10,Color("#ad814e")],
	&"guardian":[8,.56,.40,.16,Color("#a096b1")],
}

static func mount(kind:StringName,lens:Material) -> MeshInstance3D:
	if not designs.has(kind): designs[kind]=build(kind)
	var module:=MeshInstance3D.new()
	module.name="Optics"
	module.mesh=designs[kind]
	module.set_surface_override_material(1,lens)
	module.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return module

static func build(kind:StringName) -> ArrayMesh:
	var metrics:Array=PROFILES[kind]
	var sides:int=metrics[0]
	var span:float=metrics[1]
	var height:float=metrics[2]
	var depth:float=metrics[3]
	var outer:=loop(sides,span,height,.03)
	var bevel:=loop(sides,span*.78,height*.76,-depth)
	var inset:=loop(sides,span*.58,height*.42,-depth*.82)
	var hull:=SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	band(hull,outer,bevel)
	band(hull,bevel,inset)
	hull.generate_normals()
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=metrics[4]
	metal.metallic=.68
	metal.roughness=.44
	metal.cull_mode=BaseMaterial3D.CULL_DISABLED
	hull.set_material(metal)
	var result:=hull.commit()
	var glass:=SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in sides:
		triangle(glass,Vector3(0.,0.,-depth*.83),inset[index],inset[(index+1)%sides])
	glass.generate_normals()
	return glass.commit(result)

static func loop(sides:int,width:float,height:float,z:float) -> PackedVector3Array:
	var vertices:=PackedVector3Array()
	for index in sides:
		var angle:float=(index+.5)*TAU/sides
		vertices.append(Vector3(cos(angle)*width,sin(angle)*height,z))
	return vertices

static func band(surface:SurfaceTool,outer:PackedVector3Array,inner:PackedVector3Array) -> void:
	for index in outer.size():
		var following:=(index+1)%outer.size()
		triangle(surface,outer[index],outer[following],inner[index])
		triangle(surface,outer[following],inner[following],inner[index])

static func triangle(surface:SurfaceTool,a:Vector3,b:Vector3,c:Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
