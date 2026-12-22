extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const SAVE=preload("res://save/phase_one_save.gd")
const ROBOT=preload("res://enemies/watcher.gd")

var faults:=0
var world:Node
var profile:=OS.get_temp_dir().path_join("echo7c-%d.cfg" % OS.get_process_id())
var frame_count:=0

func _initialize() -> void:
	run.call_deferred()

func expect(ok:bool, message:String) -> void:
	if ok: return
	faults+=1
	push_error("Phase 7C: "+message)

func frames(ticks:int) -> void:
	for _tick in ticks:
		frame_count+=1
		await physics_frame

func player_at(point: Vector3) -> void:
	world.runner.position=point
	world.runner.velocity=Vector3.ZERO
	world.runner.command=Vector2.ZERO

func intersects(mesh:MeshInstance3D, from:Vector3, to:Vector3) -> bool:
	var faces:=mesh.mesh.get_faces()
	var start:=mesh.to_local(from)
	var end:=mesh.to_local(to)
	for index in range(0,faces.size(),3):
		if Geometry3D.segment_intersects_triangle(start,end,faces[index],faces[index+1],faces[index+2])!=null:
			return true
	return false

func cabin_trial() -> void:
	var ride:CharacterBody3D=world.fleet.traffic[&"suv"]
	var fleet:Node3D=world.fleet
	player_at(ride.position+Vector3(-1.67,.05,0.))
	await frames(7)
	world.interact()
	expect(fleet.current==ride,"vehicle entered using the interaction")
	await frames(29)
	var driver:Node3D=world.runner.suit
	expect(driver.get_parent()==ride.sprung and driver.is_visible_in_tree(),"Raven remains visible on the sprung chassis")
	expect(fleet.rider.contact_error(ride,&"Seat")<.018,"pelvis is aligned with the driver seat")
	var helmet:Vector3=ride.sprung.to_local(fleet.rider.joint(fleet.rider.skeleton.find_bone("head_end")))
	expect(helmet.y<1.89 and helmet.y>1.53 and helmet.x<-.15,"helmet is below the roof and on driver side")

	var shell:MeshInstance3D=ride.model.get_node("Chassis")
	var panes:MeshInstance3D=ride.cabin.glass
	var material:=panes.get_active_material(0) as StandardMaterial3D
	expect(material!=null and material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and material.albedo_color.a<.5,"separate translucent glazing material")
	var front:Vector3=ride.sprung.to_global(Vector3(-.43,1.67,-2.85))
	var eye:Vector3=ride.sprung.to_global(Vector3(-.43,1.67,-.15))
	expect(intersects(panes,front,eye) and not intersects(shell,front,eye),"front sightline through glass reaches the driver")
	var side:Vector3=ride.sprung.to_global(Vector3(-2.,1.67,.24))
	var seat:Vector3=ride.sprung.to_global(Vector3(-.43,1.67,.24))
	expect(intersects(panes,side,seat) and not intersects(shell,side,seat),"exterior side sightline opens into the cabin")
	expect(intersects(shell,ride.sprung.to_global(Vector3(-2.,.74,.24)),ride.sprung.to_global(Vector3(-.43,.74,.24))),"opaque lower door conceals the driver's legs")
	expect(ride.cabin.has_node("DriverSeat") and ride.cabin.has_node("PassengerSeat"),"both seats are fitted")

	expect(ride.view.current,"enter starts in Chase")
	world.request_action(&"vehicle_camera")
	await frames(30)
	expect(ride.view.current and ride.view_mode==ride.View.CLOSE and ride.arm.spring_length<4.2,"Close view shortens the collision-aware arm")
	world.request_action(&"vehicle_camera")
	await frames(5)
	expect(ride.cockpit.current and ride.view_mode==ride.View.COCKPIT,"Cockpit selects the interior camera")
	expect(ride.to_local(ride.cockpit.global_position).distance_to(Vector3(-.38,1.66,.16))<.01,"interior camera stays inside cabin coordinates")
	fleet.test_axes=Vector2(.78,-.7)
	await frames(36)
	expect(absf(ride.controls.rotation.z)>.12 and fleet.rider.contact_error(ride,&"RightGrip")<.035,"steering wheel turns with the driver's hands attached")
	expect(ride.cabin.shown_speed==roundi(absf(ride.speed)*3.6) and ride.cabin.shown_speed>0,"physical speed reaches cabin display")
	var steering_offset:Vector3=ride.controls.to_local(ride.contacts[&"RightGrip"].global_position)
	expect(steering_offset.is_finite(),"steering contact remains in the control frame")
	world.request_action(&"vehicle_camera")
	expect(ride.view.current and ride.view_mode==ride.View.CHASE,"camera cycles back to Chase")
	fleet.test_axes=Vector2.ZERO
	fleet.test_brake=true
	await frames(40)
	world.request_action(&"vehicle_camera")
	world.request_action(&"vehicle_camera")
	expect(ride.cockpit.current and fleet.exit(),"exit works from Cockpit")
	await frames(28)
	expect(world.runner.view.current and driver.get_parent()==world.runner and driver.is_visible_in_tree(),"walking camera and suit restored")
	fleet.test_brake=false

func district_trial() -> void:
	player_at(Vector3(3.25,.08,44.))
	await frames(18)
	var guard:Node3D=world.streamer.active[&"market"].local_guard
	if guard==null:
		expect(false,"Meridian guard streams in Free Roam")
		return
	guard.rotation.y=PI*.5
	guard.route=PackedVector3Array([guard.position])
	guard.route_step=0
	var start:Vector3=guard.position
	for _tick in 330:
		await frames(1)
		if world.integrity<100: break
	expect(guard.vision_checks>0 and guard.attack_count>0 and world.integrity<100,"Meridian Sentinel engages Raven from the main road")
	# Cross the engagement lane at walking speed to verify it can follow rather than staying at the post.
	player_at(Vector3(3.25,.08,50.6))
	for _tick in 180: await frames(1)
	expect(guard.position.distance_to(start)>.65,"district Sentinel changes position during combat")
	var before:int=guard.health
	player_at(Vector3(guard.position.x-.90,.05,guard.position.z))
	var start_shot:Vector3=world.combat_point()
	world.armory.cooldown=0.
	world.armory.launch(start_shot,start_shot.direction_to(guard.eye()))
	await frames(9)
	expect(guard.health<before,"player fire damages the district guard")

func run() -> void:
	var profile_data:=ConfigFile.new()
	profile_data.set_value("Profile","Name","Phase 7C regression fixture")
	expect(SAVE.new().write(profile_data,profile)==OK,"isolated fixture")
	var shell:=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=profile
	shell.launch("story",1,true,false)
	world=shell.world
	world.runner.automated=true
	player_at(Vector3(3.25,.05,44.))
	await frames(23)
	expect(world.guard.process_mode==Node.PROCESS_MODE_DISABLED and world.streamer.active[&"market"].local_guard==null,"Awakening keeps district traversal peaceful")
	var save_before:=FileAccess.get_file_as_bytes(profile)

	shell.launch("vehicle",0,true,false)
	world=shell.world
	world.fleet.automated=true
	world.runner.automated=true
	await frames(6)
	await cabin_trial()
	expect(FileAccess.get_file_as_bytes(profile)==save_before,"vehicle practice preserves bytes")

	shell.launch("free",0,true,false)
	world=shell.world
	world.runner.automated=true
	await district_trial()
	expect(FileAccess.get_file_as_bytes(profile)==save_before,"roaming combat preserves the story profile")
	DirAccess.remove_absolute(world.save_path)
	DirAccess.remove_absolute(profile)
	print("PHASE7C_CABIN_COMBAT completed=",faults==0," frames=",frame_count," faults=",faults)
	quit(0 if faults==0 else 49)
