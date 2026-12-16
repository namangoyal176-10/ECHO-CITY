extends Node3D

const RUNNER = preload("res://runner.gd")
const ASSETS := "res://assets/"
const WATCHER = preload("res://assets/watcher.glb")

var runner: CharacterBody3D
var bulkhead: AnimatableBody3D
var sensor_open := false
var guard: Node3D
var guard_animator: AnimationPlayer
var ui: Label
var clock := 0.0
var stun := 0.0
var guard_windup := 0.0
var guard_cooldown := 0.0
var integrity := 100
var reserve := 3
var gate_height := 0.0
var smoke := false
var smoke_state := 0
var elapsed_frames := 0
var entered := false
var run_clip_seen := false
var pulse_seen := false
var walk_clip_seen := false
var shutter_panel: Node3D
var beam: MeshInstance3D
var materials := {}
var source_parts := {}
var benchmark := false

func _ready() -> void:
	register_key("move_left", KEY_A)
	register_key("move_right", KEY_D)
	register_key("move_up", KEY_W)
	register_key("move_down", KEY_S)
	register_key("sprint", KEY_SHIFT)
	register_key("pause", KEY_ESCAPE)
	register_key("pulse", KEY_Q)
	var args := OS.get_cmdline_user_args()
	smoke = "--smoke" in args or "--benchmark" in args
	benchmark = "--benchmark" in args
	build_exchange()
	build_hud()
	runner = RUNNER.new()
	runner.position = Vector3(0, 0.05, 6.1)
	runner.automated = smoke
	add_child(runner)
	if not smoke and DisplayServer.get_name() != "headless" and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	set_physics_process(true)
	if "--review-capture" in args:
		capture_review.call_deferred()

func capture_review() -> void:
	if DisplayServer.get_name()=="headless":
		get_tree().quit(5)
		return
	runner.automated=true
	for tick in range(30):
		await RenderingServer.frame_post_draw
	var exterior := get_viewport().get_texture().get_image()
	var outside_result := exterior.save_png(ProjectSettings.globalize_path("res://relay-exchange-street.png"))
	runner.position=Vector3(.08,.1,-11.7)
	runner.yaw=PI
	runner.pitch=.08
	for tick in range(40):
		await RenderingServer.frame_post_draw
	var interior := get_viewport().get_texture().get_image()
	var inside_result := interior.save_png(ProjectSettings.globalize_path("res://relay-exchange-lobby.png"))
	print("GODOT_CAPTURE street=",outside_result," lobby=",inside_result," renderer=",RenderingServer.get_current_rendering_method())
	get_tree().quit(0 if outside_result==OK and inside_result==OK else 5)

func register_key(action: StringName, key: Key) -> void:
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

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
	var geometry := BoxMesh.new()
	geometry.size = dimensions
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.material_override = materials[surface]
	mesh.position = at
	parent.add_child(mesh)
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

func kit(name: String, at: Vector3, size: Vector3, yaw := 0.0, parent: Node3D = self) -> Node3D:
	if not source_parts.has(name):
		source_parts[name] = load(ASSETS + "spacetruck.glb" if name=="spacetruck" else ASSETS + "kit/" + name + ".gltf")
	var part: Node3D = source_parts[name].instantiate()
	var size_min := Vector3(INF, INF, INF)
	var size_max := Vector3(-INF, -INF, -INF)
	for mesh in part.find_children("*", "MeshInstance3D", true, false):
		var relative: Transform3D = mesh.transform
		var node: Node3D = mesh.get_parent()
		while node != part:
			relative = node.transform * relative
			node = node.get_parent()
		var bounds: AABB = relative * mesh.get_aabb()
		size_min = size_min.min(bounds.position)
		size_max = size_max.max(bounds.end)
	var scale_to_fit := size / (size_max-size_min).max(Vector3(0.01, 0.01, 0.01))
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = at
	pivot.rotation.y = yaw
	pivot.scale = scale_to_fit
	pivot.add_child(part)
	part.position = -(size_max+size_min)*0.5
	return pivot

func marker(caption: String, at: Vector3, tint: Color, size: int, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = size
	label.modulate = tint
	label.outline_size = 6
	label.pixel_size = 0.009
	label.position = at
	label.rotation.y = yaw
	add_child(label)

func lamp(at: Vector3, target: Vector3, color: Color, power: float, shadows: bool) -> void:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = power
	light.spot_range = 18.0
	light.spot_angle = 46.0
	light.shadow_enabled = shadows
	add_child(light)
	light.position = at
	light.look_at(target, Vector3.UP)

func build_exchange() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#182940")
	sky_material.sky_horizon_color = Color("#687b8d")
	sky_material.ground_horizon_color = Color("#546579")
	sky_material.ground_bottom_color = Color("#222932")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a7bdd6")
	environment.ambient_light_energy = 0.58
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#576980")
	environment.fog_density = 0.012
	world.environment = environment
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-34, -35, 0)
	key.light_color = Color("#ffd6a9")
	key.light_energy = 1.12
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 44
	add_child(key)

	finish("road", Color("#9daac1"), 0.48, 0.03, "asphalt_floor", Vector2(5, 14))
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

	block(Vector3(0,-0.15,1),Vector3(12,0.3,39),"road",true)
	for side in [-1,1]:
		block(Vector3(side*7.35,-0.11,1),Vector3(2.7,0.24,39),"pave",true)
		for index in range(6):
			var z := -14.0 + index * 5.75
			var ht := 5.8 + float((index*7 + (2 if side>0 else 0))%5)*1.35
			block(Vector3(side*11.3,ht*0.5,z),Vector3(6.6,ht,5.25),"plaster",true)
			block(Vector3(side*10.8,ht+0.55,z+0.3),Vector3(4.1,1.1,4.25),"conduit")
			for level in range(1,int(ht/2.2)+1):
				kit("WallWindow_Straight",Vector3(side*7.97,float(level)*2.12,z),Vector3(4.75,1.42,.27),-side*PI*.5)
			kit("Column_MetalSupport",Vector3(side*7.73,1.36,z+2.1),Vector3(.57,2.72,.54),-side*PI*.5)
			block(Vector3(side*7.37,2.63,z),Vector3(1.75,.20,3.7),"steel")
			block(Vector3(side*6.53,2.54,z),Vector3(.05,.065,3.4),"cyan" if side>0 else "amber")
		for z in [-1.0,7.0,13.5]:
			block(Vector3(side*5.75,1.82,z),Vector3(.14,3.64,.16),"conduit",true)
			kit("Prop_Light_Wide",Vector3(side*5.43,3.46,z),Vector3(.67,.22,.48),side*PI*.5)
			block(Vector3(side*5.33,3.31,z),Vector3(.30,.06,.37),"amber")
		for z in [0.0,5.0,9.1]:
			block(Vector3(side*6.72,.25,z),Vector3(1.03,.5,1.17),"conduit",true)
			for leaf in range(5):
				var stem := block(Vector3(side*6.72 + .28*cos(float(leaf)*1.8), .62+ .045*leaf,z+.34*sin(float(leaf)*1.8)),Vector3(.14,.43,.19),"leaf")
				stem.rotation.z=.34*cos(float(leaf)*2.1)
	for z in range(-5,16,3):
		block(Vector3(-4.05,.004,float(z)),Vector3(.09,.012,1.65),"paint")
		block(Vector3(4.05,.004,float(z)),Vector3(.09,.012,1.65),"paint")
	for x in [-1.65,-1.10,-.55,0.,.55,1.10,1.65]:
		block(Vector3(x,.006,-3.7),Vector3(.24,.013,1.12),"paint")
	kit("WallBand_Straight_Broken",Vector3(-5.5,.46,7.8),Vector3(1.02,.92,1.88),PI*.16)
	kit("spacetruck",Vector3(-3.45,.85,2.15),Vector3(1.95,1.68,3.75),-.18)
	var parking := StaticBody3D.new()
	parking.position = Vector3(-3.45,.83,2.15)
	add_child(parking)
	collider(parking,Vector3(2.04,1.66,3.8))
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

	# One aligned opening, with the animated body and collision sharing the same transform.
	block(Vector3(0,-.13,-10),Vector3(7.8,.3,10.0),"pave",true)
	for x in [-2.67,2.67]:
		block(Vector3(x,1.72,-5),Vector3(2.46,3.44,.38),"plaster",true)
		kit("WallWindow_Straight",Vector3(x,1.92,-4.79),Vector3(2.21,1.42,.19))
	for x in [-3.88,3.88]:
		block(Vector3(x,1.7,-10),Vector3(.28,3.4,10),"plaster",true)
		for z in [-7.0,-10.4,-13.75]:
			kit("Prop_Vent_Big",Vector3(x-signf(x)*.21,1.60,z),Vector3(1.0,.70,.23),signf(x)*PI*.5)
	block(Vector3(0,1.7,-15),Vector3(7.8,3.40,.32),"plaster",true)
	block(Vector3(0,3.48,-10),Vector3(7.8,.24,10.0),"conduit",true)
	block(Vector3(0,3.0,-5),Vector3(3.06,.46,.42),"steel",true)
	block(Vector3(0,3.15,-4.73),Vector3(3.58,.065,.13),"cyan")
	kit("Door_Frame_A",Vector3(0,1.42,-4.76),Vector3(3.0,2.78,.18))
	bulkhead = AnimatableBody3D.new()
	bulkhead.sync_to_physics = false
	bulkhead.position = Vector3(0,0,-5)
	add_child(bulkhead)
	shutter_panel = kit("Door_DarkMetal",Vector3(0,1.39,0),Vector3(2.83,2.76,.24),0.0,bulkhead)
	collider(bulkhead,Vector3(2.83,2.76,.24),Vector3(0,1.39,0))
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

	guard = WATCHER.instantiate()
	add_child(guard)
	guard.position = Vector3(2.25,1.35,-.8)
	guard.scale = Vector3.ONE * 1.30
	guard_animator = guard.find_children("*","AnimationPlayer",true,false).front()
	guard_animator.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	guard_animator.play("Idle")
	var trail := CylinderMesh.new()
	trail.top_radius=.015
	trail.bottom_radius=.015
	trail.height=1.0
	beam = MeshInstance3D.new()
	beam.mesh=trail
	beam.material_override=materials.cyan
	beam.visible=false
	add_child(beam)

func build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right","top","bottom"]:
		frame.add_theme_constant_override("margin_" + edge,22)
	layer.add_child(frame)
	var layout := VBoxContainer.new()
	layout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(layout)
	var title := Label.new()
	title.text="ECHO CITY    /    RELAY EXCHANGE"
	title.add_theme_font_size_override("font_size",22)
	title.add_theme_color_override("font_outline_color",Color("#152330"))
	title.add_theme_constant_override("outline_size",7)
	layout.add_child(title)
	ui=Label.new()
	ui.add_theme_font_size_override("font_size",17)
	ui.add_theme_color_override("font_outline_color",Color("#152330"))
	ui.add_theme_constant_override("outline_size",6)
	layout.add_child(ui)
	var gap := Control.new()
	gap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
	layout.add_child(gap)
	if OS.has_feature("mobile"):
		var pad := Button.new()
		pad.text="PULSE"
		pad.custom_minimum_size=Vector2(126,58)
		pad.size_flags_horizontal=Control.SIZE_SHRINK_END
		pad.pressed.connect(fire)
		layout.add_child(pad)
	else:
		var keys := Label.new()
		keys.text="WASD  MOVE     SHIFT  RUN     Q  PULSE     ESC  RELEASE MOUSE"
		keys.add_theme_constant_override("outline_size",6)
		keys.add_theme_color_override("font_outline_color",Color("#152330"))
		layout.add_child(keys)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("pulse"):
		fire()

func has_line_of_sight(start: Vector3, target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(start,target,1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func fire() -> void:
	if runner == null or reserve==0 or stun>0.0:
		return
	var start: Vector3 = runner.position + Vector3.UP * 1.35
	if start.distance_to(guard.position)>9.0 or not has_line_of_sight(start,guard.position):
		return
	reserve -= 1
	stun = 4.0
	guard_windup=0.0
	guard_animator.pause()
	var line: Vector3 = guard.position-start
	beam.position=start+line*0.5
	beam.quaternion=Quaternion(Vector3.UP,line.normalized())
	beam.scale.y=line.length()
	beam.visible=true

func tick_guard(dt: float, at: Vector3) -> void:
	guard_cooldown=maxf(0.0,guard_cooldown-dt)
	var target: Vector3=at+Vector3.UP
	var exposed: bool=stun==0.0 and target.distance_to(guard.position)<4.6 and has_line_of_sight(guard.position,target)
	if not exposed:
		guard_windup=0.0
		return
	if guard_windup>0.0:
		guard_windup=maxf(0.0,guard_windup-dt)
		if guard_windup==0.0:
			integrity=maxi(0,integrity-15)
			guard_cooldown=2.0
	elif guard_cooldown==0.0:
		guard_windup=.65
	if integrity==0:
		runner.position=Vector3(0,.10,6.1)
		runner.velocity=Vector3.ZERO
		runner.yaw=0.0
		integrity=100
		reserve=3

func _physics_process(dt: float) -> void:
	clock += dt
	var position_now: Vector3=runner.position
	sensor_open = absf(position_now.x)<1.82 and absf(position_now.z+5.0)<2.6
	gate_height=move_toward(gate_height,2.93 if sensor_open else 0.0,dt*3.8)
	bulkhead.position.y=gate_height
	# The watcher patrols the plaza and remains out of the player collider.
	stun=maxf(0.,stun-dt)
	if stun==0.0:
		if not guard_animator.is_playing():
			guard_animator.play("Idle")
		guard.position=Vector3(2.55+sin(clock*.73)*1.0,1.30+sin(clock*2.2)*.12,-.72+cos(clock*.73)*1.24)
		guard.rotation.y=atan2(position_now.x-guard.position.x,position_now.z-guard.position.z)
	beam.visible=stun>3.90
	tick_guard(dt,position_now)
	var inside := position_now.z < -5.25 and absf(position_now.x)<3.6
	var zone := "WATCHER CHARGING" if guard_windup>0 else ("CARGO TRANSFER" if inside else "STREET LEVEL")
	ui.text="%s    |    INTEGRITY %d    |    PULSE %d    |    %d FPS" % [zone,integrity,reserve,Engine.get_frames_per_second()]
	if smoke:
		run_smoke()

func run_smoke() -> void:
	elapsed_frames += 1
	var z: float=runner.position.z
	var playing: StringName=runner.animator.current_animation
	join_observed_animation(playing)
	match smoke_state:
		0:
			runner.sprint=true
			runner.command=Vector2(0,-1)
			if z<3.7:
				var prior=reserve
				fire()
				pulse_seen=reserve==prior-1
				smoke_state=1
		1:
			runner.sprint=false
			runner.command=Vector2(0,-1)
			if z < -10.3:
				entered=true
				smoke_state=2
		2:
			runner.yaw=PI
			runner.sprint=true
			runner.command=Vector2(0,-1)
			if z>5.2:
				smoke_state=3
		3:
			runner.command=Vector2.ZERO
			if benchmark and elapsed_frames<1800:
				return
			var ok: bool=entered and walk_clip_seen and run_clip_seen and pulse_seen
			print("GODOT_SMOKE entered=",entered," exited=",z>5.2," walk=",walk_clip_seen," run=",run_clip_seen," pulse=",pulse_seen," ticks=",elapsed_frames," rig=",runner.suit.find_children("*","Skeleton3D",true,false).size())
			get_tree().quit(0 if ok else 4)
	if elapsed_frames>950 and smoke_state<3:
		push_error("Traversal timed out at state %d, z=%f, door=%f" % [smoke_state,z,gate_height])
		get_tree().quit(3)

func join_observed_animation(playing: StringName) -> void:
	walk_clip_seen=walk_clip_seen or playing==&"walk"
	run_clip_seen=run_clip_seen or playing==&"run"
