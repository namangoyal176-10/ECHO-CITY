extends Node3D

const DRESSING=preload("res://world/showcase_dressing.gd")
const RELAY_ART=preload("res://environments/relay_art_pass.gd")
const ASSETS := "res://assets/"
var bulkhead: AnimatableBody3D
var service_door: AnimatableBody3D
var cache_visual: Node3D
var lighting_quality := 1
var probe: ReflectionProbe
var local_lamps: Array[SpotLight3D] = []
var materials := {}
var source_parts := {}
var source_bounds := {}
var block_meshes:Dictionary={}
var local_footprints:Array[Rect2]=[]
var environment: Environment
var sun: DirectionalLight3D
var procedural_sky:Sky
var panorama_sky:Sky

func load_map(name: String) -> Texture2D:
	return load(ASSETS + name + ".jpg")

func finish(key: String, tint: Color, roughness: float, metal := 0.0, maps := "", repeat := Vector2.ONE, emission := 0.0) -> void:
	var material: BaseMaterial3D = StandardMaterial3D.new() if maps.is_empty() or not ResourceLoader.exists(ASSETS + maps + "_arm.jpg") else ORMMaterial3D.new()
	material.albedo_color = tint
	material.roughness = roughness
	material.metallic = metal
	material.uv1_scale = Vector3(repeat.x, repeat.y, 1)
	if not maps.is_empty():
		material.albedo_texture = load_map(maps + "_Diffuse")
		if ResourceLoader.exists(ASSETS + maps + "_nor_gl.jpg"):
			material.normal_enabled = true
			material.normal_texture = load_map(maps + "_nor_gl")
		if material is ORMMaterial3D:
			material.orm_texture = load_map(maps + "_arm")
	if emission > 0:
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = emission
	materials[key] = material

func block(at: Vector3, dimensions: Vector3, surface: String, solid := false, parent: Node3D = self) -> MeshInstance3D:
	var geometry:BoxMesh=block_meshes.get(dimensions)
	if geometry==null:
		geometry=BoxMesh.new()
		geometry.size=dimensions
		if block_meshes.size()<384: block_meshes[dimensions]=geometry
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.material_override = materials[surface]
	mesh.position = at
	if dimensions.y<.07: mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	if solid and dimensions.x>=3. and dimensions.z>=3. and dimensions.y>=2.8:
		var site:=mesh.global_position
		if site.z<73. and site.y<dimensions.y*.5+1.:
			var extent:=Vector2(dimensions.x,dimensions.z)
			local_footprints.append(Rect2(Vector2(site.x,site.z)-extent*.5,extent))
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		parent.add_child(body)
		collider(body, dimensions)
	return mesh

func collider(body: CollisionObject3D, dimensions: Vector3, at := Vector3.ZERO) -> void:
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	hit.position = at
	hit.shape = box
	body.add_child(hit)

func obstacle(parent: Node3D, at: Vector3, dimensions: Vector3, surface: StringName, yaw := 0.) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position=at
	body.rotation.y=yaw
	body.set_meta(&"impact_surface",surface)
	body.add_to_group(&"environment_obstacle")
	parent.add_child(body)
	collider(body,dimensions)
	return body

func solid_kit(name: String, at: Vector3, size: Vector3, yaw := 0., parent: Node3D = self, surface := &"metal") -> Node3D:
	obstacle(parent,at,size*Vector3(.94,.96,.94),surface,yaw)
	return kit(name,at,size,yaw,parent)

func kit(name: String, at: Vector3, size: Vector3, yaw := 0.0, parent: Node3D = self) -> Node3D:
	if not source_parts.has(name):
		var path:=ASSETS+"kit/"+name+".gltf"
		if name=="spacetruck": path=ASSETS+"spacetruck.glb"
		elif ResourceLoader.exists(ASSETS+"vehicles/"+name+".glb"): path=ASSETS+"vehicles/"+name+".glb"
		elif name in ["Pine_1","Pine_3","Fern_1"]: path=ASSETS+"art6/nature/"+name+".glb"
		elif name in ["Prop_Locker","Prop_Crate_Tarp"]: path=ASSETS+"art6/essentials/"+name+".glb"
		elif ResourceLoader.exists(ASSETS+"showcase/"+name+".glb"): path=ASSETS+"showcase/"+name+".glb"
		elif ResourceLoader.exists(ASSETS+"districts/"+name+".glb"): path=ASSETS+"districts/"+name+".glb"
		elif name in ["district_facade","interceptor","basemodule_garage","containers_C","structure_low"]: path=ASSETS+"blackout/"+name+".glb"
		elif name in ["cargo_A_packed","spacetruck_trailer","windturbine_low"]: path=ASSETS+name+".gltf"
		source_parts[name]=load(path)
	var part: Node3D = source_parts[name].instantiate()
	if not source_bounds.has(name):
		var size_min := Vector3(INF,INF,INF)
		var size_max := Vector3(-INF,-INF,-INF)
		for mesh in part.find_children("*","MeshInstance3D",true,false):
			var relative: Transform3D=mesh.transform
			var node: Node3D=mesh.get_parent()
			while node!=part:
				relative=node.transform*relative
				node=node.get_parent()
			var bounds: AABB=relative*mesh.get_aabb()
			size_min=size_min.min(bounds.position)
			size_max=size_max.max(bounds.end)
		source_bounds[name]=AABB(size_min,size_max-size_min)
	var bounds: AABB=source_bounds[name]
	var scale_to_fit:=size/bounds.size.max(Vector3(.01,.01,.01))
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = at
	pivot.rotation.y = yaw
	pivot.scale = scale_to_fit
	pivot.add_child(part)
	part.position = -bounds.get_center()
	return pivot

func marker(caption: String, at: Vector3, tint: Color, size: int, yaw := 0.0, parent: Node3D = self, front_only := false, reach := 0.) -> void:
	if reach>0.:
		var close_label=preload("res://world/art_label.gd").new()
		parent.add_child(close_label)
		close_label.configure(caption,at,tint,size,yaw,reach)
		return
	var label := Label3D.new()
	label.text = caption
	label.font_size = size
	label.modulate = tint
	label.outline_size = 6
	label.pixel_size = 0.009
	label.position = at
	label.rotation.y = yaw
	label.double_sided = not front_only
	parent.add_child(label)

func lamp(at: Vector3, target: Vector3, color: Color, power: float, shadows: bool) -> void:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = power
	light.spot_range = 18.0
	light.spot_angle = 46.0
	light.shadow_enabled = shadows
	if shadows: local_lamps.append(light)
	add_child(light)
	light.position = at
	light.look_at(target, Vector3.UP)

func build_exchange() -> void:
	var world := WorldEnvironment.new()
	environment = Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#111e34")
	sky_material.sky_horizon_color = Color("#506078")
	sky_material.ground_horizon_color = Color("#546579")
	sky_material.ground_bottom_color = Color("#222932")
	sky.sky_material = sky_material
	procedural_sky=sky
	panorama_sky=Sky.new()
	var panorama:=PanoramaSkyMaterial.new()
	panorama.panorama=load(RELAY_ART.NIGHT)
	panorama.energy_multiplier=1.35
	panorama_sky.sky_material=panorama
	panorama_sky.radiance_size=Sky.RADIANCE_SIZE_128
	environment.sky=procedural_sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b6c9d7")
	environment.ambient_light_energy = 0.67
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#576980")
	environment.fog_density = 0.010
	environment.fog_light_energy=.34
	environment.adjustment_enabled=true
	environment.adjustment_contrast=1.045
	environment.adjustment_saturation=.99
	environment.glow_intensity=.38
	environment.glow_bloom=.05
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -35, 0)
	sun.light_color = Color("#c4dafa")
	sun.light_energy = 1.08
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 44
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)

	materials.road=RELAY_ART.road_finish(Color("#828e9b"))
	finish("pave", Color("#acb0b4"), 0.80, 0.0, "worn_concrete_floor", Vector2(2, 5))
	finish("plaster", Color("#657885"), 0.83, 0.0, "plastered_wall", Vector2(3, 3))
	finish("steel", Color("#75889d"), 0.47, 0.64, "metal_plate", Vector2(2, 2))
	finish("conduit", Color("#465c71"), 0.51, 0.76)
	finish("paint", Color("#c7c5ab"), 0.84)
	finish("glass", Color("#274b61"), 0.24, 0.64)
	finish("cyan", Color("#6ef0db"), 0.33, 0.1, "", Vector2.ONE, 1.35)
	finish("amber", Color("#ffb16d"), 0.38, 0.0, "", Vector2.ONE, 1.24)
	finish("leaf", Color("#53695e"), 0.91)
	finish("poster", Color.WHITE, 0.73)
	materials.poster.albedo_texture = load_map("meridian")

	probe=ReflectionProbe.new()
	probe.position=Vector3(0,2.2,1)
	probe.size=Vector3(16,7,25)
	probe.intensity=.56
	probe.interior=false
	add_child(probe)

	block(Vector3(0,-0.15,1),Vector3(12,0.3,39),"road",true)
	for side in [-1,1]:
		block(Vector3(side*7.35,-0.11,1),Vector3(2.7,0.24,39),"pave",true)
		for index in range(6):
			var z := -14.0 + index * 5.75
			if side>0 and index==2 or side<0 and index==3: continue
			if side<0 and index==4: z+=2.0
			var ht := 5.8 + float((index*7 + (2 if side>0 else 0))%5)*1.35
			var extent:=3.65 if side>0 and index==1 else 5.25
			block(Vector3(side*11.3,ht*0.5,z),Vector3(6.6,ht,extent),"plaster",true)
			block(Vector3(side*10.8,ht+0.55,z+0.3),Vector3(4.1,1.1,4.25),"conduit")
			for level in range(1,int(ht/2.2)+1):
				if side>0 and index in [0,4] and level==1:
					kit("district_facade",Vector3(side*7.89,2.33,z),Vector3(extent-.38,3.67,.39),-side*PI*.5)
				elif side<=0 or index not in [0,4] or level>2:
					kit("TopWindow_Straight" if index%2 else "WallAstra_Straight_Window",Vector3(side*7.97,float(level)*2.12,z),Vector3(extent-.50,1.42,.27),-side*PI*.5)
			kit("Column_MetalSupport",Vector3(side*7.73,1.36,z+extent*.40),Vector3(.57,2.72,.54),-side*PI*.5)
			block(Vector3(side*7.37,2.63,z),Vector3(1.75,.20,3.7),"steel")
			block(Vector3(side*6.53,2.54,z),Vector3(.05,.065,3.4),"cyan" if side>0 else "amber")
		for z in [-1.0,7.0,13.5]:
			block(Vector3(side*5.75,1.82,z),Vector3(.14,3.64,.16),"conduit",true)
			kit("Prop_Light_Wide",Vector3(side*5.43,3.46,z),Vector3(.67,.22,.48),side*PI*.5)
			block(Vector3(side*5.33,3.31,z),Vector3(.30,.06,.37),"amber")
		for z in [0.0,5.0,9.1]:
			block(Vector3(side*6.72,.25,z),Vector3(1.03,.5,1.17),"conduit",true)
			if DisplayServer.get_name()!="headless":
				kit("Fern_1",Vector3(side*6.72,.83,z),Vector3(.94,.67,1.10),side*z*.21)
	for at in [Vector3(-7.15,1.76,14.6),Vector3(7.19,1.95,14.9)]:
		if DisplayServer.get_name()!="headless":
			kit("Pine_1" if at.x<0. else "Pine_3",at,Vector3(1.83,3.52,1.72),at.x)
		obstacle(self,Vector3(at.x,.69,at.z),Vector3(.35,1.38,.35),&"vegetation")
	for z in range(-5,16,3):
		block(Vector3(-4.05,.004,float(z)),Vector3(.09,.012,1.65),"paint")
		block(Vector3(4.05,.004,float(z)),Vector3(.09,.012,1.65),"paint")
	for x in [-1.65,-1.10,-.55,0.,.55,1.10,1.65]:
		block(Vector3(x,.006,-3.7),Vector3(.24,.013,1.12),"paint")
	solid_kit("WallBand_Straight_Broken",Vector3(-5.5,.46,7.8),Vector3(1.02,.92,1.88),PI*.16,self,&"stone")
	kit("interceptor",Vector3(-3.45,.69,2.15),Vector3(2.04,1.58,4.02),-.18)
	var parking := obstacle(self,Vector3(-3.45,.69,2.15),Vector3(1.99,1.34,3.82),&"vehicle",-.18)
	parking.add_to_group(&"parked_vehicle")
	block(Vector3(3.95,4.05,-2.25),Vector3(3.72,2.36,.18),"steel")
	var poster := QuadMesh.new()
	poster.size = Vector2(3.50,2.14)
	var screen := MeshInstance3D.new()
	screen.mesh = poster
	screen.material_override = materials.poster
	screen.position = Vector3(3.95,4.05,-2.148)
	add_child(screen)
	for x in [2.52,5.43]:
		block(Vector3(x,1.56,-2.25),Vector3(.12,3.12,.18),"conduit",true)

	RELAY_ART.install(self)
	build_street_details()
	build_blackout_details()
	DRESSING.relay(self)

	# One aligned opening, with the animated body and collision sharing the same transform.
	block(Vector3(0,-.13,-10),Vector3(7.8,.3,10.0),"pave",true)
	for x in [-2.67,2.67]:
		block(Vector3(x,1.72,-5),Vector3(2.46,3.44,.38),"plaster",true)
		kit("WallWindow_Straight",Vector3(x,1.92,-4.79),Vector3(2.21,1.42,.19))
	for x in [-3.88,3.88]:
		block(Vector3(x,1.7,-10),Vector3(.28,3.4,10),"plaster",true)
		for z in [-7.0,-10.4,-13.75]:
			kit("Prop_Vent_Big",Vector3(x-signf(x)*.21,1.60,z),Vector3(1.0,.70,.23),signf(x)*PI*.5)
	for x in [-2.66,2.66]:
		block(Vector3(x,1.7,-15),Vector3(2.42,3.4,.32),"plaster",true)
	block(Vector3(0,3.06,-15),Vector3(2.90,.63,.32),"steel",true)
	service_door=make_door(-15.0)
	marker("SERVICE EXIT",Vector3(0,2.93,-14.74),Color("#6ef0db"),22)
	block(Vector3(0,-.13,-17),Vector3(9.8,.26,4.2),"pave",true)
	block(Vector3(3.9,-.09,-16.1),Vector3(6.0,.20,4.0),"pave",true)
	# Rear store rooms keep the central exit lane wide enough for the camera.
	for x in [-2.64,2.64]:
		block(Vector3(x,1.71,-10.05),Vector3(2.45,3.22,.18),"plaster",true)
	marker("WEST STORE",Vector3(-2.6,2.46,-10.30),Color("#ffb16d"),22,PI)
	kit("Prop_Computer",Vector3(1.41,.89,-8.01),Vector3(.91,1.72,.62),-.25)
	block(Vector3(1.43,.41,-8.05),Vector3(.72,.82,.59),"steel",true)
	kit("Prop_Computer",Vector3(2.62,.80,-12.2),Vector3(.92,1.60,.60),-PI*.5)
	kit("Prop_Crate4",Vector3(-2.94,.45,-11.38),Vector3(1.11,.90,.62),.20)
	block(Vector3(-2.98,.40,-11.37),Vector3(.89,.80,.62),"conduit",true)
	cache_visual=kit("cargo_A_packed",Vector3(-2.74,.37,-12.17),Vector3(.45,.46,.39),.58)
	block(Vector3(2.80,.56,-13.42),Vector3(1.47,.10,.52),"steel",true)
	block(Vector3(2.80,.80,-13.64),Vector3(1.47,.43,.09),"conduit")
	lamp(Vector3(-2.32,3.04,-11.5),Vector3(-2.65,.8,-12.4),Color("#f5a453"),2.9,false)
	block(Vector3(0,3.48,-10),Vector3(7.8,.24,10.0),"conduit",true)
	block(Vector3(0,3.0,-5),Vector3(3.06,.46,.42),"steel",true)
	block(Vector3(0,3.15,-4.73),Vector3(3.58,.065,.13),"cyan")
	kit("Door_Frame_A",Vector3(0,1.42,-4.76),Vector3(3.0,2.78,.18))
	bulkhead=make_door(-5.0)
	for z in [-7.5,-10.4,-13.1]:
		block(Vector3(0,3.28,z),Vector3(4.8,.065,.105),"cyan")
		kit("Platform_DarkPlates",Vector3(2.69,.09,z),Vector3(1.54,.13,1.60))
		block(Vector3(-2.74,.47,z),Vector3(1.21,.92,1.22),"steel",true)
		block(Vector3(-2.74,.94,z),Vector3(.68,.07,.35),"amber")
	marker("RELAY EXCHANGE",Vector3(0,3.99,-4.69),Color("#ffe9c4"),42)
	marker("STREET EXIT",Vector3(0,3.05,-5.28),Color("#8cf4e4"),22,PI)
	marker("CARGO TRANSFER  /  02",Vector3(0,2.69,-14.73),Color("#b1dce7"),30)
	marker("QUARANTINE\nNIGHT SHIFT",Vector3(-7.25,2.03,6.7),Color("#ffcb8a"),29,PI*.5)
	lamp(Vector3(-2.85,6.0,2.38),Vector3(0,0,-2.2),Color("#ffbd7e"),4.0,true)
	lamp(Vector3(2.45,3.11,-8.7),Vector3(-1,0,-10.0),Color("#83dbf0"),3.85,true)
	lamp(Vector3(-2.1,3.12,-13.5),Vector3(0,.2,-11),Color("#ffae6d"),2.6,false)


func make_door(z: float) -> AnimatableBody3D:
	var door:=AnimatableBody3D.new()
	door.sync_to_physics=false
	door.position=Vector3(0,0,z)
	add_child(door)
	kit("Door_DarkMetal",Vector3(0,1.39,0),Vector3(2.83,2.76,.24),0.0,door)
	collider(door,Vector3(2.83,2.76,.24),Vector3(0,1.39,0))
	return door

func build_street_details() -> void:
	# The clinic owns the alley floor. Leave its exterior egress clear.
	kit("windturbine_low",Vector3(11.42,9.88,-10.91),Vector3(2.25,3.84,2.2),.45)
	marker("SERVICE ALLEY",Vector3(8.31,2.66,.19),Color("#6ef0db"),23,-PI*.5)
	solid_kit("electric-delivery-van",Vector3(5.31,1.13,12.4),Vector3(2.20,2.26,4.55),.05,self,&"vehicle")
	solid_kit("Column_Pipes",Vector3(-6.99,1.58,-6.0),Vector3(.51,3.12,.89),PI*.5)
	for offset in range(3):
		kit("WallBand_Straight_Broken",Vector3(-5.6+float(offset)*.32,.14,-5.3-float(offset)*.37),Vector3(.48,.26,.65),float(offset)*1.91)
	kit("Prop_Computer",Vector3(-.81,.61,4.62),Vector3(.52,1.23,.48),.18)
	block(Vector3(-.81,.52,4.62),Vector3(.45,1.02,.42),"steel",true)
	marker("UPLINK",Vector3(-.82,1.39,4.66),Color("#6ef0db"),19)
	lamp(Vector3(5.48,3.5,2.64),Vector3(2.8,0,1.2),Color("#65d7e0"),2.8,false)

func apply_quality(level: int) -> void:
	lighting_quality=level
	var compatible:=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	environment.sky=panorama_sky if level>=1 and not compatible else procedural_sky
	environment.glow_enabled=level>=1 and not compatible
	environment.glow_intensity=.22 if level==1 else .30
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level==2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=53. if level==2 else 37.
	sun.shadow_enabled=level>=1
	for light in local_lamps: light.shadow_enabled=level==2
	probe.visible=level==2 and not compatible
	var viewport:=get_viewport()
	viewport.msaa_3d=Viewport.MSAA_DISABLED if level==0 else Viewport.MSAA_2X
	if not compatible:
		viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if level>=1 else Viewport.SCREEN_SPACE_AA_DISABLED


func build_blackout_details() -> void:
	# Keep structural collision from the known route. These meshes give the block a new skyline and service frontage.
	kit("district_facade",Vector3(-10.40,4.73,9.10),Vector3(5.70,9.46,5.3),PI*.5)
	kit("district_facade",Vector3(12.48,5.28,-10.98),Vector3(7.15,10.56,5.95),-PI*.5)
	kit("basemodule_garage",Vector3(-3.67,2.73,-17.02),Vector3(2.65,.43,2.43),PI*.5)
	kit("structure_low",Vector3(-5.81,1.15,-4.28),Vector3(2.05,2.3,1.85),-.17)
	marker("AFTERLIGHT  /  REPAIRS",Vector3(-7.04,2.93,3.13),Color("#f3ba7c"),21,PI*.5)
	marker("NEXUS EQUIPMENT",Vector3(1.95,2.16,-8.4),Color("#e7c07b"),17,-.20)
	marker("EXTRACTION  /  E",Vector3(0.,1.45,-17.53),Color("#7cfaf1"),19,PI)
	lamp(Vector3(-4.8,4.36,6.2),Vector3(-.69,.12,4.07),Color("#ffc287"),4.20,false)
	lamp(Vector3(6.2,5.31,-.65),Vector3(2.0,.06,-1.53),Color("#7ddafa"),3.15,false)
	lamp(Vector3(1.65,2.98,-12.68),Vector3(2.75,.70,-12.67),Color("#7372ff"),2.5,false)
