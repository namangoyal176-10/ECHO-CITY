extends SceneTree

const WORLD = preload("res://exchange.tscn")
const CHUNK = preload("res://world/expanse_chunk.gd")
const LAYOUT = preload("res://world/expanse_layout.gd")
const DRESSING = preload("res://world/district_geometry.gd")
const MAP = preload("res://world/city_layout.gd")

var failures := 0
var hit_data: Array = []

func _initialize() -> void:
	call_deferred("run")

func expect(test: bool, context: String) -> void:
	if test: return
	failures+=1
	push_error("Phase 4 collision: "+context)

func ticks(count: int) -> void:
	for i in range(count): await physics_frame

func reaches(blocker: StaticBody3D, character: CharacterBody3D, from: Vector3, motion: Vector3) -> bool:
	var params:=PhysicsTestMotionParameters3D.new()
	params.from=Transform3D(Basis.IDENTITY,from)
	params.motion=motion
	params.recovery_as_collision=false
	var result:=PhysicsTestMotionResult3D.new()
	var incidental: Array[RID]=[]
	# Isolate the requested prop when two shapes share a sweep, as at the Relay lamppost.
	for i in range(6):
		params.exclude_bodies=incidental
		if not PhysicsServer3D.body_test_motion(character.get_rid(),params,result): return false
		if result.get_collider()==blocker: return true
		incidental.append(result.get_collider_rid())
	return false

func run() -> void:
	var world:=WORLD.instantiate()
	world.launch_options={"mode":"vehicle"}
	root.add_child(world)
	world.fleet.automated=true
	world.runner.automated=true
	await ticks(8)
	world.streamer.ready_at(&"market",MAP.MARKET_CHECKPOINT)
	var poles:=get_nodes_in_group(&"environment_obstacle").filter(func(node): return node.global_position.distance_to(Vector3(-1.26,1.82,38.))<.02)
	expect(poles.size()==1,"market streetlight has one collision proxy")
	var barriers:=get_nodes_in_group(&"environment_obstacle").filter(func(node): return node.global_position.distance_to(Vector3(-5.5,.46,7.8))<.02)
	expect(barriers.size()==1,"Relay barrier has collision")
	var parked:=get_nodes_in_group(&"parked_vehicle").filter(func(node): return node.position.distance_to(Vector3(5.71,.025,25.52))<.05)
	expect(parked.size()==1,"market parked van collision")

	# Build an actual Ashwood chunk as the streamer does, then exercise its scenery bodies.
	var palette: bool=world.wide.prepare_palette()
	expect(palette and world.wide.vegetation.foliage.size()==4,"shared tree and foliage meshes available")
	var chunk:=CHUNK.new()
	world.wide.add_child(chunk)
	var cell:=LAYOUT.cell_for(Vector2(-329.,827.),world.wide.chunk_size)
	chunk.prepare(world,cell,world.wide.chunk_size,world.wide.vegetation)
	while not chunk.step_build(): pass
	await ticks(3)
	var grove:=chunk.get_node_or_null("GroveTrunks") as StaticBody3D
	expect(grove!=null and grove.get_shape_owners().size()>0,"streamed tree batch owns trunk collision")
	var rock: StaticBody3D
	for node in chunk.get_children():
		if node is StaticBody3D and node.get_meta(&"impact_surface",&"")==&"stone":
			rock=node
			break
	expect(rock!=null,"streamed rock collision")

	var raven: CharacterBody3D=world.runner
	var bike: CharacterBody3D=world.fleet.traffic[&"bike"]
	var suv: CharacterBody3D=world.fleet.traffic[&"suv"]
	if not poles.is_empty() and not parked.is_empty() and not barriers.is_empty() and grove!=null and rock!=null:
		var tree: CollisionShape3D=grove.get_child(0)
		var targets := [
			[barriers[0],Vector3(-5.5,0.,7.8)],
			[poles[0],Vector3(-1.26,0.,38.)],
			[parked[0],Vector3(5.71,0.,25.52)],
			[grove,Vector3(tree.global_position.x,0.,tree.global_position.z)],
			[rock,Vector3(rock.global_position.x,0.,rock.global_position.z)],
		]
		for entry in targets:
			var obstacle: StaticBody3D=entry[0]
			var at: Vector3=entry[1]
			for actor in [raven,bike,suv]:
				var stopped:=false
				for direction in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
					if reaches(obstacle,actor,at+direction*3.2+Vector3.UP*.05,-direction*3.5):
						stopped=true
						break
				expect(stopped,"player/vehicle sweep hits "+str(obstacle.get_meta(&"impact_surface")))

	var scenery:=DRESSING.new()
	scenery.city=world
	world.add_child(scenery)
	scenery.streetlamp(Vector3(3.25,0,112.))
	# Use the regular vehicle physics loop and impact signal against a streetlight.
	bike.position=Vector3(3.25,.04,105.)
	bike.rotation.y=PI
	world.runner.position=bike.position+Vector3.RIGHT*1.8
	world.fleet.enter(bike)
	bike.impact.connect(func(damage,at,normal,surface,strength): hit_data.append([damage,at,normal,surface,strength]))
	world.fleet.test_axes=Vector2(0.,-1.)
	await ticks(72)
	expect(not hit_data.is_empty() and bike.condition<100. and bike.position.z<111.,"moving bike strikes lamp instead of tunneling")
	if not hit_data.is_empty():
		expect(hit_data[0][0]>0. and hit_data[0][0]<=26. and hit_data[0][3]==&"metal","classified and bounded impact damage")
	chunk.queue_free()
	await ticks(3)
	expect(not is_instance_valid(grove) and not is_instance_valid(rock),"chunk unload removes scenery collision")
	print("PHASE4_COLLISIONS completed=",failures==0," categories=5 actors=3 impacts=",hit_data.size())
	quit(0 if failures==0 else 42)
