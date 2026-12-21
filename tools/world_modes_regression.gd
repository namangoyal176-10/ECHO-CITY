extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const CITY=preload("res://world/city_layout.gd")
const WIDE=preload("res://world/expanse_layout.gd")
const SAVE=preload("res://save/phase_one_save.gd")

var world: Node
var faults:=0
var samples:=0
var path:=OS.get_temp_dir().path_join("echo7b-modes-%d.cfg" % OS.get_process_id())
var seen_modes:=PackedStringArray()
var suv_top:=0.
var traversed:=PackedStringArray()

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, message:String) -> void:
	if ok: return
	faults+=1
	push_error("Phase 7B: "+message)

func ticks(count:int) -> void:
	for _frame in count: await physics_frame

func floor_at(point:Vector2) -> bool:
	var q:=PhysicsRayQueryParameters3D.create(Vector3(point.x,.81,point.y),Vector3(point.x,-.20,point.y),1)
	var hit: Dictionary=world.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.normal.y>.8

func sign_exists(caption:String) -> bool:
	for sign_node in world.find_children("*","Label3D",true,false):
		if caption in sign_node.text: return true
	return false

func blocked_walk(goal:Vector2, near_wall:Vector2) -> void:
	for _frame in 110:
		world.move_toward_point(goal,true)
		await physics_frame
		check(world.runner.position.y>-.21,"barrier approach stays above floor")
	world.runner.command=Vector2.ZERO
	check(Vector2(world.runner.position.x,world.runner.position.z).distance_to(near_wall)<1.0,"reaches visible barrier at "+str(near_wall))
	check(world.recovery_count==0,"wall blocks without teleporting the player")

func walk(point:Vector2, limit:=1700) -> bool:
	for _frame in limit:
		samples+=1
		var at:Vector3=world.runner.position
		if at.y<=-.19 and (not WIDE.UNDERPASS.grow(.50).has_point(Vector2(at.x,at.z)) or at.y<=-2.72):
			check(false,"walk lost terrain at "+str(at))
			return false
		if not str(world.zone) in traversed: traversed.append(world.zone)
		if world.move_toward_point(point,true): return true
		await physics_frame
	check(false,"walking route failed at "+str(world.runner.position)+" toward "+str(point))
	return false

func drive(ride:CharacterBody3D, goal:Vector2, limit:=4200) -> bool:
	var reached:=false
	for _frame in limit:
		var a:=Vector2(ride.position.x,ride.position.z)
		var offset:=goal-a
		var distance:=offset.length()
		samples+=1
		check(ride.position.y>-.19,"SUV remains on continuous terrain at "+str(ride.position))
		suv_top=maxf(suv_top,absf(ride.speed)*3.6)
		if distance<1.5:
			reached=true
			break
		ride.rotation.y=atan2(-offset.x,-offset.y)
		world.fleet.test_axes=Vector2(0.,-clampf(distance/60.,.10,1.))
		world.fleet.test_brake=distance<17. and ride.speed>maxf(3.9,distance*.76)
		await physics_frame
	world.fleet.test_axes=Vector2.ZERO
	world.fleet.test_brake=true
	await ticks(37)
	world.fleet.test_brake=false
	check(reached,"SUV route failed at "+str(ride.position)+" toward "+str(goal))
	return reached

func launch(shell:Node, mode:String) -> void:
	shell.launch(mode,1 if mode=="story" else 0,true,false)
	world=shell.world
	world.runner.automated=true
	world.fleet.automated=true
	await ticks(5)
	seen_modes.append(mode)

func through_button(shell:Node) -> void:
	world.toggle_settings()
	var next:Button
	for control in world.hud.panel.find_children("*","Button",true,false):
		if control.text=="Return to Free Roam": next=control
	check(next!=null,"practice pause shows the Free Roam button")
	if next==null: return
	next.pressed.emit()
	await ticks(6)
	world=shell.world
	world.runner.automated=true
	check(world.free_roam and world.wide.city==world and world.save_path!=path,"button launches open world with roaming save")

func arena(shell:Node, mode:String) -> void:
	await launch(shell,mode)
	check(world.practice and not world.save_enabled and world.wide.city==null and world.streamer.city==null,"range installs no city streaming")
	check(sign_exists("TRAINING PERIMETER") and not sign_exists("THROUGH ROAD") and not sign_exists("LANTERN COURT"),"range signs identify actual accessible routes")
	check(floor_at(Vector2(2.86,18.22)) and not floor_at(Vector2(2.85,25.)),"arena has backed floor up to its barrier")
	world.toggle_city_map()
	check(not world.hud.city_map.large and not world.hud.city_map.visible,"arena hides the open-city map")
	if await walk(Vector2(2.85,16.2),160):
		await blocked_walk(Vector2(2.85,23.),Vector2(2.85,18.05))
	# Start the second collision approach from the sidewalk, clear of the range props.
	world.runner.position=Vector3(-7.,.05,6.16)
	world.runner.velocity=Vector3.ZERO
	await ticks(5)
	await blocked_walk(Vector2(-13.,6.1),Vector2(-7.75,6.1))
	await through_button(shell)

func run() -> void:
	var fixture:=ConfigFile.new()
	fixture.set_value("Profile","Name","World mode regression")
	check(SAVE.new().write(fixture,path)==OK,"write isolated campaign fixture")
	var shell:=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=path
	await launch(shell,"story")
	check(world.campaign.id==1 and world.wide.city==world and sign_exists("THROUGH ROAD"),"story has an open Meridian approach")
	check(floor_at(Vector2(2.85,23.0)) and floor_at(Vector2(-34.,33.0)),"permanent pavements exist before districts are visited")
	var before:=FileAccess.get_file_as_bytes(path)
	await arena(shell,"enemy")
	await arena(shell,"combat")
	await launch(shell,"free")
	check(world.free_roam and world.save_enabled and sign_exists("THROUGH ROAD"),"Free Roam keeps the open network")

	# One continuous walk visits Meridian, Lantern via Market Walk and the west pedestrian
	# link before following the transit spine through all three facilities to Ashwood.
	var walking_route:=[Vector2(2.85,16.0),Vector2(2.85,24.),Vector2(2.85,31.5),Vector2(-34.,31.5),
		Vector2(-34.,78.),Vector2(3.25,78.),Vector2(3.25,133.2),Vector2(17.95,141.04),
		Vector2(27.03,145.5),Vector2(27.03,163.1),Vector2(3.25,166.),Vector2(3.25,343.9),
		Vector2(-40.,344.35),Vector2(-40.,385.),Vector2(-22.94,379.25),Vector2(-22.94,353.8),
		Vector2(3.25,355.04),Vector2(3.25,525.),Vector2(-25.15,535.06),Vector2(-25.15,537.1),Vector2(-38.02,537.1),Vector2(-38.02,540.74),
		Vector2(-38.02,560.01),Vector2(3.25,558.1),Vector2(3.25,1029.5)]
	var walking_ok:=true
	var recoveries:=0
	for point:Vector2 in walking_route:
		if not await walk(point,5100):
			walking_ok=false
			break
		if recoveries!=world.recovery_count:
			print("PHASE7B_RECOVERY leg=",point," cause=",world.hud.toast.text)
			recoveries=world.recovery_count
		if point==Vector2(17.95,141.04):
			check(world.wide.hubs.has(&"freight"),"Freightworks was built before entry")
			check(world.wide.bots.has(&"freight"),"natural guard spawns near Freightworks")
		if point==Vector2(-22.94,353.8): check(world.wide.hubs.has(&"floodline"),"Floodline streamed")
		if point==Vector2(-25.15,535.06):
			check(world.wide.hubs.has(&"glassline"),"Glassline streamed")
			# Isolate the crossing measurement from the optional combat encounter.
			for guard in world.wide.bots.values():
				if guard.position.distance_to(world.runner.position)<30.: guard.receive_energy(guard.health,0.)
			world.enemy_bolts.clear()
			world.interact()
			check(world.wide_state.checkpoint==&"glassline","Glassline checkpoint works on the continuous route")
	var walked_z:float=world.runner.position.z
	check(walking_ok and walked_z>1028. and world.recovery_count==0,"continuous walk reaches Ashwood without recovery")
	check("market" in traversed and "residential" in traversed and world.wide.loads>30 and world.wide.releases>20,"districts and chunk lifetime on walking route")
	var pin:=Vector2(3.25,1028.)
	world.set_waypoint(pin)
	var roaming:=SAVE.new().read(world.save_path)
	check(roaming.get_value("Expanse","Waypoint",Vector2.INF)==pin,"map pin survives in roaming save")
	check(FileAccess.get_file_as_bytes(path)==before,"arenas and exploration preserve original profile bytes")

	await launch(shell,"vehicle")
	check(world.vehicle_practice and not world.practice and not world.save_enabled and sign_exists("THROUGH ROAD"),"vehicle practice streams city with isolated progress")
	var suv:CharacterBody3D=world.fleet.traffic[&"suv"]
	if await walk(Vector2(suv.position.x-1.49,suv.position.z),240):
		world.interact()
	check(world.fleet.current==suv,"SUV mounted by interaction")
	if world.fleet.current==suv:
		for point in [Vector2(3.25,100.),Vector2(3.25,389.),Vector2(3.25,520.9),Vector2(3.25,1029.5)]:
			if not await drive(suv,point): break
	var driven_z:float=suv.position.z
	check(driven_z>1028. and suv_top>50.,"SUV reaches Ashwood across the main bridge")
	check(world.wide.peak_active<=world.wide.ACTIVE_LIMIT and world.wide.releases>10 and world.recovery_count==0,"vehicle streaming stays bounded")
	await through_button(shell)
	DirAccess.remove_absolute(world.save_path)
	DirAccess.remove_absolute(path)
	print("PHASE7B_MODES completed=",faults==0," modes=",seen_modes," districts=",traversed,
		" walk_z=",walked_z," suv_z=",driven_z," suv_kph=",suv_top," samples=",samples," faults=",faults)
	quit(0 if faults==0 else 47)
