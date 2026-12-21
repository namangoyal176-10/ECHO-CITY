extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const SAVE=preload("res://save/phase_one_save.gd")
const CITY=preload("res://world/city_layout.gd")
const WIDE=preload("res://world/expanse_layout.gd")
const RELAY=preload("res://missions/dead_channel.gd")

var world: Node
var faults:=0
var road_floor_faults:=0
var path:=OS.get_temp_dir().path_join("echo4b-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool, message:String) -> void:
	if ok: return
	faults+=1
	push_error("Phase 4B: "+message)

func ticks(count:int) -> void:
	for i in range(count): await physics_frame

func walk(point:Vector2, limit:=700) -> void:
	for i in range(limit):
		if world.move_toward_point(point,true): return
		await physics_frame
	check(false,"walk missed %s at %s" % [point,world.runner.position])

func drive(ride:CharacterBody3D, goal:Vector2, limit:=3400) -> void:
	var min_range:=INF
	for i in range(limit):
		var from:=Vector2(ride.position.x,ride.position.z)
		var offset:=goal-from
		var distance:=offset.length()
		min_range=minf(min_range,distance)
		if ride.position.y < -.18: road_floor_faults+=1
		if distance<1.06 or (min_range<1.5 and distance>min_range+.45): break
		ride.rotation.y=atan2(-offset.x,-offset.y)
		world.fleet.test_axes=Vector2(0.,-clampf(distance/62.,.08,1.))
		world.fleet.test_brake=distance<18. and ride.speed>maxf(4.,distance*.80)
		await physics_frame
	world.fleet.test_axes=Vector2.ZERO
	world.fleet.test_brake=true
	await ticks(52)
	world.fleet.test_brake=false
	check(min_range<1.8,"drive missed %s from %s, closest %.2f, condition %.1f" % [goal,ride.position,min_range,ride.condition])

func run() -> void:
	var config:=ConfigFile.new()
	config.set_value("Profile","Name","World test")
	config.set_value("Progress","DeadChannel",0)
	config.set_value("Audio","Effects",.44)
	check(SAVE.new().write(config,path)==OK,"write isolated story fixture")
	var shell:=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=path
	shell.menu.refresh("home")
	shell.launch("story",1,true,false)
	world=shell.world
	world.runner.automated=true
	await ticks(5)

	await walk(Vector2(2.85,16.05))
	await walk(Vector2(2.85,23.08))
	check(world.zone==&"market" and world.streamer.active.has(&"market"),"uncompleted Awakening walks through real Meridian crossing")
	check(not world.campaign.done and world.campaign.state.tutorial_checks<63,"exploring does not finish tutorial")
	await walk(Vector2(3.25,67.))
	await walk(Vector2(3.25,1029.5),9500)
	var walked_north: float=world.runner.position.z
	check(world.zone==&"outskirts" and walked_north>1028. and world.recovery_count==0,"walk from Relay to the far north during The Awakening")
	check(world.wide.loads>20 and world.wide.releases>12 and world.wide.peak_active<=world.wide.ACTIVE_LIMIT,"foot route streams and unloads chunks")
	world.toggle_settings()
	var skip: Button
	for button in world.hud.panel.find_children("*","Button",true,false):
		if button.text=="Skip Movement Tutorial": skip=button
	check(skip!=null,"pause menu exposes tutorial skip")
	if skip!=null: skip.pressed.emit()
	var dialogs:Array[Node]=world.hud.find_children("*","ConfirmationDialog",true,false)
	check(dialogs.size()==1 and dialogs[0].visible and not world.campaign.done,"skip requires confirmation")
	if not dialogs.is_empty(): dialogs[0].confirmed.emit()
	await ticks(5)
	check(shell.world==null and shell.menu.visible,"confirmed skip reaches mission results")
	var story_bytes:=FileAccess.get_file_as_bytes(path)
	var story_save:=SAVE.new().read(path)
	check(story_save.get_value("Campaign","Completed",0)==1 and story_save.get_value("Progress","DeadChannel",0)==0,"skip unlocks only Dead Channel")
	var roam_path:=path.get_base_dir().path_join("roam-"+path.get_file())

	shell.menu.show_page("free")
	await ticks(5)
	world=shell.world
	world.runner.automated=true
	world.fleet.automated=true
	check(world.free_roam and world.campaign.id==0 and world.save_path==roam_path,"menu launches separate roaming save")
	check(world.armory.owned==7 and world.fleet.licensed(&"bike") and world.fleet.licensed(&"suv"),"fresh roaming grants weapons and both rides")
	# The interaction is exercised independently of the traversal route below.
	world.runner.position=RELAY.DESK-Vector3.UP*.60
	world.interact()
	check(world.mission.phase==RELAY.Phase.TERMINAL,"story terminal cannot advance Dead Channel in Roam")
	world.streamer.ready_at(&"residential",CITY.HOME_CHECKPOINT)
	await ticks(3)
	var shelter: StaticBody3D=world.streamer.active[&"residential"].barrier
	check(shelter.collision_layer==0 and not shelter.visible and world.city_progress.home==0,"shelter open in Roam without a story reward")
	world.runner.position=Vector3(0.,.05,11.4)
	world.runner.velocity=Vector3.ZERO
	await ticks(5)
	await walk(Vector2(2.85,16.02))
	await walk(Vector2(2.85,20.1))
	await walk(Vector2(3.25,70.5))
	await walk(Vector2(3.25,97.1))
	await walk(Vector2(7.93,102.8))
	world.interact()
	var suv: CharacterBody3D=world.fleet.traffic[&"suv"]
	check(world.fleet.current==suv,"SUV can be boarded in Free Roam before campaign unlock")
	if world.fleet.current==suv:
		await drive(suv,Vector2(9.35,106.8),420)
		check(world.fleet.exit(),"safe SUV exit in Free Roam")
	await walk(Vector2(11.52,104.))
	await walk(Vector2(11.52,100.2))
	await walk(Vector2(3.25,100.2))
	await walk(Vector2(-4.3,102.))
	world.interact()
	var bike: CharacterBody3D=world.fleet.traffic[&"bike"]
	check(world.fleet.current==bike,"can walk from Relay and board the Kestrel without a campaign unlock")
	if world.fleet.current!=bike:
		quit(43)
		return

	world.toggle_city_map()
	var map: Control=world.hud.city_map
	var origin: Vector2=map.unproject(Vector2(190,148))
	map.magnify(2.,Vector2(190,148))
	check(map.zoom>1. and map.unproject(Vector2(190,148)).distance_to(origin)<.05,"map zoom preserves location under pointer")
	var old_center:Vector2=map.center
	map.pan(Vector2(20.,-12.))
	check(old_center.distance_to(map.center)>.1 and map.vehicles.size()==2,"map pans and shows both live vehicle positions")
	world.set_waypoint(Vector2(3.25,520.))
	check(world.wide_state.waypoint==Vector2(3.25,520.),"pin persists in roaming state")
	map.clear_pin.pressed.emit()
	check(not world.wide_state.waypoint.is_finite(),"clear button removes pin")
	world.toggle_city_map()
	await drive(bike,Vector2(3.25,112.))
	await drive(bike,Vector2(3.25,520.8))
	await drive(bike,Vector2(-442.6,520.8))
	var west: float=bike.position.x
	await drive(bike,Vector2(512.9,520.8),4800)
	var east: float=bike.position.x
	await drive(bike,Vector2(195.25,520.8))
	await drive(bike,Vector2(195.25,1029.5),3200)
	var north: float=bike.position.z
	await drive(bike,Vector2(195.25,387.0),4000)
	check(road_floor_faults==0 and world.wide.loads>30 and world.wide.releases>20 and world.wide.peak_active<=world.wide.ACTIVE_LIMIT,"road collision and bounded streamed chunks")
	check(east-west>950. and north-73.>950.,"sampled full expanse width and far north")
	print("PHASE4B_WORLD completed=",faults==0," west=",west," east=",east," span_x=",east-west," north=",north,
		" walked_north=",walked_north," floor_faults=",road_floor_faults," loads=",world.wide.loads," releases=",world.wide.releases," peak_chunks=",world.wide.peak_active)
	check(SAVE.new().read(roam_path).has_section("Vehicles") and FileAccess.get_file_as_bytes(path)==story_bytes,"roaming saves do not mutate campaign")
	shell.open_home()
	shell.launch("story",2,true,false)
	check(not shell.world.free_roam and shell.world.campaign.id==2 and shell.world.mission.phase==RELAY.Phase.TERMINAL,"story resumes its own objective after roaming")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(roam_path)
	print("PHASE4B_TRANSITIONS completed=",faults==0)
	quit(0 if faults==0 else 43)
