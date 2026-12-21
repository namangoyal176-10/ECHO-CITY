extends SceneTree

const SHELL = preload("res://campaign/game_shell.tscn")
const PROGRESS = preload("res://campaign/progress.gd")
const CATALOG = preload("res://campaign/catalog.gd")
const SESSION = preload("res://campaign/session.gd")
const CITY = preload("res://world/city_layout.gd")
const RELAY = preload("res://missions/dead_channel.gd")
const BLACKOUT = preload("res://missions/operation_blackout.gd")
const SAVE = preload("res://save/phase_one_save.gd")

var shell: Node
var path := OS.get_temp_dir().path_join("echo-campaign-%d.cfg" % OS.get_process_id())
var faults := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, context: String) -> void:
	if ok: return
	faults+=1
	push_error("Phase 4 campaign: "+context)

func ticks(count: int) -> void:
	for i in range(count): await physics_frame

func start(id: int, replay := false) -> Node:
	shell.launch("story",id,true,replay)
	var world: Node = shell.world
	world.runner.automated=true
	await ticks(4)
	return world

func use(world: Node, at: Vector3) -> void:
	world.runner.position=at-Vector3.UP*.60
	world.runner.velocity=Vector3.ZERO
	await ticks(2)
	world.interact()

func walk(world: Node, point: Vector2) -> void:
	for frame in range(280):
		if world.move_toward_point(point): return
		await physics_frame
	expect(false,"walking route to "+str(point)+" from "+str(world.runner.position))

func has_button(root_node: Node, caption: String) -> bool:
	for node in root_node.find_children("*","Button",true,false):
		if node.text==caption and not node.disabled: return true
	return false

func complete_training(world: Node) -> void:
	world.runner.position=SESSION.TRAINING_START
	world.runner.command=Vector2(0.,-1.)
	world.runner.sprint=true
	world.runner.look(Vector2(-91.,0.))
	await ticks(52)
	world.runner.request_jump()
	await ticks(22)
	world.runner.command=Vector2.ZERO
	world.runner.sprint=false
	world.toggle_city_map()
	world.toggle_city_map()
	world.runner.automated=true
	world.runner.position=Vector3(.52,.05,7.1)
	world.runner.velocity=Vector3.ZERO
	await ticks(4)
	expect(world.fire(),"Suit Pulse reaches the training calibrator")
	expect(world.campaign.state.tutorial_checks==SESSION.ALL_CHECKS,"movement, look, sprint, jump, map and pulse recorded")

func check_results(id: int) -> void:
	await ticks(4)
	expect(shell.world==null and shell.menu.visible, "completion returns controls to results")
	expect(has_button(shell.menu,"Continue") and has_button(shell.menu,"Replay") and has_button(shell.menu,"Return to Menu"), "completion buttons")
	var saved := PROGRESS.new()
	saved.load_from(SAVE.new().read(path))
	expect(saved.completed==id and (saved.available(id+1) or id==5), "persistent sequential unlock "+str(id))

func run() -> void:
	var legacy:=ConfigFile.new()
	legacy.set_value("Progress","Blackout",4)
	legacy.set_value("Progress","EquippedWeapon",2)
	legacy.set_value("City","Market",3)
	legacy.set_value("Vehicles","Delivery",2)
	var migrated:=PROGRESS.new()
	migrated.load_from(legacy,true)
	expect(migrated.completed==4 and migrated.vehicle_available(&"bike") and migrated.vehicle_available(&"suv"),"legacy migration")
	expect(legacy.get_value("Progress","EquippedWeapon")==2 and legacy.get_value("Vehicles","Delivery")==2,"legacy sections retained")
	expect(CATALOG.level(50).chapter==4 and not CATALOG.level(11).playable and CATALOG.level(51).is_empty(),"five chapters and 50 catalog slots")
	var fresh:=PROGRESS.new()
	fresh.load_from(ConfigFile.new())
	expect(not fresh.award(5) and not fresh.vehicle_available(&"bike") and not fresh.upgrade(),"no skipped unlock or free upgrade")

	shell=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=path
	shell.menu.refresh("home")
	for page in ["new","story","levels","armory","garage","practice","settings","credits","quit"]:
		shell.menu.show_page(page)
		expect(shell.menu.content.get_child_count()>=4,"menu page "+page)
	shell.menu.select_level(5)
	expect(not has_button(shell.menu,"Start Mission"),"locked level blocks start")
	shell.menu.select_level(1)
	expect(has_button(shell.menu,"Start Mission"),"level one opens via selection")

	var world:=await start(1)
	await use(world,SESSION.SAFEHOUSE)
	expect(not world.campaign.done,"safehouse requires movement and jump")
	await complete_training(world)
	await use(world,SESSION.SAFEHOUSE)
	await check_results(1)

	world=await start(2)
	await use(world,RELAY.DESK)
	await use(world,RELAY.CACHE)
	expect(world.mission.phase==RELAY.Phase.DISRUPT,"dispatch and relay cell")
	world.runner.position=Vector3(0,.05,-1.7)
	await ticks(4)
	expect(world.fire(),"live Watcher pulse")
	await use(world,RELAY.OUTSIDE)
	await check_results(2)

	world=await start(3)
	await use(world,BLACKOUT.LOCKER)
	expect(world.armory.owned==7 and world.sentinel!=null,"issued game arsenal and sentinel")
	world.runner.position=Vector3(0,.05,-2.8)
	await ticks(4)
	expect(world.fire(),"live Sentinel pulse")
	for i in range(150):
		if not is_instance_valid(world.sentinel) or world.sentinel.defeated: break
		if world.armory.cells[0]==0: world.armory.start_reload()
		var aim: Vector3=world.sentinel.global_position+Vector3.UP*.78
		world.shoot_at(aim)
		await ticks(1)
	expect(world.sentinel.defeated and world.confirmed_hits>0,"armory projectiles defeat Sentinel")
	await use(world,BLACKOUT.MODULE)
	await use(world,BLACKOUT.EXTRACTION)
	await check_results(3)

	world=await start(4)
	expect(world.fleet.licensed(&"bike") and not world.fleet.licensed(&"suv"),"Kestrel unlock")
	await use(world,CITY.MARKET_FUSE)
	expect(world.campaign.puzzle_active(),"fuse starts the breaker puzzle")
	await use(world,SESSION.BREAKERS[0])
	expect(world.campaign.state.routing==0 and world.city_progress.market==1,"wrong order trips the circuit")
	for index in SESSION.SEQUENCE: await use(world,SESSION.BREAKERS[index])
	expect(world.city_progress.market==2 and world.campaign.state.routing==3,"correct sequence powers archive")
	await walk(world,Vector2(19.69,40.75))
	await walk(world,Vector2(19.69,48.31))
	expect(world.runner.position.y>2.3,"reach archive via the real ramp")
	await walk(world,Vector2(17.36,48.31))
	world.interact()
	await check_results(4)

	world=await start(5)
	expect(world.fleet.licensed(&"suv"),"Bastion unlock")
	await use(world,CITY.HOME_ACCESS)
	await use(world,CITY.HOME_HATCH)
	await walk(world,Vector2(-46.59,15.04))
	await walk(world,Vector2(-46.62,8.72))
	expect(world.runner.position.y < -2.3,"shelter stair reaches lower floor")
	await walk(world,Vector2(-47.87,8.74))
	world.interact()
	expect(world.city_progress.home==3 and not world.campaign.done,"reserve alone does not complete rescue")
	await walk(world,Vector2(-45.22,8.66))
	world.interact()
	expect(world.campaign.state.rescue==1,"survivor interaction reachable by foot")
	await walk(world,Vector2(-47.42,8.50))
	world.interact()
	await check_results(5)

	var loaded:=PROGRESS.new()
	loaded.load_from(SAVE.new().read(path))
	expect(loaded.xp==1350 and loaded.salvage==9 and loaded.rank()=="Vanguard","exactly one set of rewards")
	expect(loaded.maximum_integrity()==120 and loaded.finish,"saved suit and cosmetic rewards")
	expect(loaded.collect(&"fixture") and not loaded.collect(&"fixture") and loaded.upgrade() and loaded.maximum_integrity()==140,"unique exploration claim and resource spend")
	var original:=FileAccess.get_file_as_bytes(path)
	world=await start(1,true)
	expect(not world.save_enabled and world.campaign.state.tutorial_checks==0,"replay isolated and mission reset")
	await complete_training(world)
	await use(world,SESSION.SAFEHOUSE)
	await ticks(4)
	expect(shell.world==null and original==FileAccess.get_file_as_bytes(path),"full replay writes no save or XP")
	DirAccess.remove_absolute(path)
	print("PHASE4_CAMPAIGN completed=",faults==0," levels=5 rewards_xp=",loaded.xp-20," replay_isolated=",shell.world==null)
	quit(0 if faults==0 else 41)
