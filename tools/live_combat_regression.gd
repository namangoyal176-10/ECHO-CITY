extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const SAVE=preload("res://save/phase_one_save.gd")
const ROBOT=preload("res://enemies/watcher.gd")
const WIDE=preload("res://world/expanse_layout.gd")

var world:Node
var faults:=0
var elapsed:=0
var path:=OS.get_temp_dir().path_join("echo7-combat-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	run.call_deferred()

func expect(ok:bool, message:String) -> void:
	if ok: return
	faults+=1
	push_error("Phase 7 combat: "+message)

func ticks(count:int) -> void:
	for _frame in count:
		elapsed+=1
		await physics_frame

func place_target(at:Vector3) -> void:
	world.runner.position=at
	world.runner.velocity=Vector3.ZERO
	world.runner.command=Vector2.ZERO

func place_robot(robot:Node3D, at:Vector3) -> void:
	robot.position=at
	robot.route=PackedVector3Array([at])
	robot.route_step=0
	robot.rotation.y=0.

func crossfire() -> void:
	world.sentinel.patrol_only=true
	world.sentinel.brain.transition(ROBOT.State.PATROL)
	world.enemy_bolts.clear()
	place_robot(world.sentinel,Vector3(0,.04,1.80))
	place_target(Vector3(0,.05,-2.4))
	var source:=Vector3(0,.97,1.80)
	var target:Vector3=world.combat_point()
	var props:=Node3D.new()
	world.add_child(props)
	world.block(Vector3(0,1.27,-.42),Vector3(2.05,2.54,.24),"steel",true,props)
	await ticks(5)
	var before:int=world.integrity
	var stopped:int=world.enemy_bolts.blocked
	expect(not world.sentinel.clear_line(source,target),"wall blocks robot line of sight")
	expect(world.enemy_bolts.launch(source,target,23,8.),"enemy projectile launches")
	expect(world.armory.launch(target,target.direction_to(source)),"player projectile launches across same wall")
	await ticks(44)
	expect(world.integrity==before and world.enemy_bolts.blocked==stopped+1,"enemy projectile hits wall before Raven")
	expect(world.sentinel.health==world.sentinel.maximum_health,"player projectile hits wall before Sentinel")
	world.remove_child(props)
	props.queue_free()
	await ticks(4)

	world.request_action(&"shield")
	var strength:float=world.chapter.shield_left
	expect(strength>0.,"arena shield input enables protection")
	world.enemy_bolts.launch(source,target,23,8.)
	await ticks(30)
	expect(world.integrity==before and world.chapter.shield_left<strength-.70,"projectile consumes shield without integrity damage")
	world.chapter.shield_left=0.

	# Fire from the side inside one physics step of impact, after the real dodge starts.
	world.request_action(&"dodge")
	await ticks(3)
	expect(world.runner.dodge_left>.075,"arena dodge input starts the invulnerability window")
	target=world.combat_point()
	world.enemy_bolts.launch(target+Vector3(.58,0,0),target,23,3.)
	await ticks(12)
	expect(world.integrity==before,"dodge absorbs a connecting shot")

func active_contact() -> void:
	place_robot(world.sentinel,Vector3(0,.04,3.))
	place_target(Vector3(0,.05,-4.10))
	for frame in range(240):
		await ticks(1)
		if world.integrity<100: break
	expect(world.sentinel.brain.visible and world.sentinel.vision_checks>0,"Sentinel detects Raven")
	expect(world.sentinel.position.z<2.56,"Sentinel pursues through the range")
	expect(world.integrity<100 and world.enemy_bolts.impacts>0,"live Sentinel ranged attack damages Raven")
	world.reset_arena()
	place_robot(world.sentinel,Vector3(0,.04,.2))
	place_target(Vector3(0,.05,-1.25))
	var impacts_before:int=world.enemy_bolts.impacts
	for frame in range(200):
		await ticks(1)
		if world.integrity<100: break
	expect(world.integrity<100 and world.enemy_bolts.impacts==impacts_before,"Sentinel delivers close contact damage")
	world.cycle_practice_robot()
	place_robot(world.sentinel,Vector3(0,1.35,-.10))
	place_target(Vector3(0,.05,-2.75))
	for frame in range(210):
		await ticks(1)
		if world.integrity<100: break
	expect(not world.sentinel.ground and world.integrity<100 and world.sentinel.attack_count>0,"live Watcher attack damages Raven")
	expect(world.fire() and world.sentinel.state==ROBOT.State.DISRUPTED,"Suit Pulse disrupts a live Watcher")
	var before:int=world.sentinel.health
	var origin:Vector3=world.combat_point()
	for slot in 3:
		expect(world.choose_weapon(slot),"equip weapon "+str(slot))
		world.armory.cooldown=0.
		expect(world.armory.launch(origin,origin.direction_to(world.sentinel.eye())),"fire weapon "+str(slot))
		await ticks(15)
		before-=world.ARMORY.DAMAGE[slot]
		expect(world.sentinel.health==maxi(0,before),"weapon applies expected damage "+str(slot))
	world.armory.cooldown=0.
	world.armory.launch(origin,origin.direction_to(world.sentinel.eye()))
	await ticks(13)
	expect(world.sentinel.defeated and world.sentinel.hit_volume.collision_layer==0,"weapon defeat disables the Watcher collision target")

func boss_trial() -> void:
	world.cycle_practice_robot()
	expect(is_instance_valid(world.additional_target),"mixed scenario spawns a second active robot")
	world.cycle_practice_robot()
	var boss:Node3D=world.arena_boss
	expect(is_instance_valid(boss),"Guardian scenario available")
	if boss==null: return
	world.set_option(&"Difficulty",2.)
	expect(boss.maximum_health==boss.MAX_HEALTH and boss.difficulty==2 and world.difficulty==2,"Hard changes boss scheduling without increasing integrity")
	world.set_option(&"Difficulty",1.)
	place_target(Vector3(0,.05,.70))
	await ticks(7)
	expect(world.fire() and boss.disrupted>0.,"Pulse reaches the boss practice core")
	var before:int=boss.health
	for frame in range(3):
		world.armory.cooldown=0.
		world.shoot_at(boss.weakpoint())
		await ticks(12)
	expect(boss.health<before,"player bolts damage the exposed practice boss")
	world.reset_arena()
	expect(world.arena_boss.health==world.arena_boss.maximum_health and world.integrity==100 and world.enemy_bolts.active.is_empty(),"arena reset restores the fight")

func indoor_trial() -> void:
	place_robot(world.guard,Vector3(0,1.34,-3.23))
	place_target(Vector3(0,.05,-7.36))
	for _frame in 235:
		await ticks(1)
		if world.integrity<100: break
	expect(world.entrance_open and world.guard.brain.visible and world.integrity<100,"Relay Watcher engages a player inside the open Exchange")
	world.integrity=world.maximum_integrity()

func streamed_trial() -> void:
	# Approach the authored Floodline patrol from the south, outside its spawn exclusion zone.
	var door:Vector3=WIDE.HUBS[&"floodline"].door
	place_target(door+Vector3(16.,.05,-31.))
	await ticks(155)
	var drone:Node3D=world.wide.bots.get(&"floodline")
	expect(is_instance_valid(drone),"Free Roam naturally streams the Floodline Watcher")
	if drone==null: return
	place_target(drone.position+Vector3(0,-1.30,-3.6))
	drone.rotation.y=0.
	for frame in range(275):
		await ticks(1)
		if world.integrity<100: break
	expect(world.integrity<100,"streamed Watcher can attack and damage Raven")
	var prior:int=world.campaign.state.salvage
	var xp:int=world.campaign.state.xp
	drone.receive_energy(drone.health,0.)
	await ticks(12)
	world.salvage_patrol(&"floodline")
	expect(world.campaign.state.salvage==prior+1 and world.campaign.state.xp==xp+20,"streamed patrol grants salvage and XP once")
	var roaming:ConfigFile=SAVE.new().read(world.save_path)
	expect(roaming.get_section_keys("Campaign").has("Collected") and roaming.get_value("Campaign","XP",0)==xp+20,"roaming reward persists")

func run() -> void:
	var profile:=ConfigFile.new()
	profile.set_value("Profile","Name","Combat regression fixture")
	profile.set_value("Player","Difficulty",1)
	var saved_error:Error=SAVE.new().write(profile,path)
	expect(saved_error==OK,"prepare isolated profile")
	var shell:=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=path
	shell.menu.refresh("settings")
	shell.menu.write_option("Player","Difficulty",0)
	var original:=FileAccess.get_file_as_bytes(path)
	shell.launch("enemy",0,true,false)
	world=shell.world
	world.runner.automated=true
	await ticks(9)
	expect(world.difficulty==0 and world.sentinel.maximum_health==80 and world.sentinel.brain.alert_delay>.26,"stored Easy settings affect a fresh arena")
	world.set_option(&"Difficulty",1.)
	await crossfire()
	world.reset_arena()
	await active_contact()
	await boss_trial()
	expect(FileAccess.get_file_as_bytes(path)==original,"arena leaves campaign save byte-identical")
	shell.launch("free",0,true,false)
	world=shell.world
	world.runner.automated=true
	expect(world.difficulty==0,"Free Roam inherits saved Easy difficulty")
	await indoor_trial()
	await streamed_trial()
	expect(FileAccess.get_file_as_bytes(path)==original,"Free Roam leaves campaign save byte-identical")
	DirAccess.remove_absolute(world.save_path)
	DirAccess.remove_absolute(path)
	print("PHASE7_COMBAT completed=%s faults=%d physics_frames=%d" % [str(faults==0),faults,elapsed])
	quit(0 if faults==0 else 27)
