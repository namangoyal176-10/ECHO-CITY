extends SceneTree

const SCENE=preload("res://exchange.tscn")
const SAVE=preload("res://save/phase_one_save.gd")
const ARENA=preload("res://world/survival_arena.gd")
const MEMORIES=preload("res://world/echo_memories.gd")
const STALKER=preload("res://enemies/stalker.gd")
const TITAN=preload("res://enemies/titan.gd")
var world:Node3D
var faults:=0
var path:=OS.get_temp_dir().path_join("echo8b-test-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	run.call_deferred()

func expect(ok:bool, text:String) -> void:
	if ok: return
	faults+=1
	push_error("Phase 8B: "+text)

func ticks(count:int) -> void:
	for i in count: await physics_frame

func open(mode:String) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await process_frame
	world=SCENE.instantiate()
	world.launch_options={"mode":mode,"path":path}
	root.add_child(world)
	world.runner.automated=true
	await ticks(5)

func place_player(at:Vector3) -> void:
	world.runner.position=at
	world.runner.velocity=Vector3.ZERO
	world.runner.command=Vector2.ZERO

func run() -> void:
	var profile:=ConfigFile.new()
	profile.set_value("TestMarker","Sentinel","campaign must be byte-identical")
	expect(SAVE.new().write(profile,path)==OK,"campaign fixture")
	var original:=FileAccess.get_file_as_bytes(path)
	await open("survival")
	var arena:Node3D=world.survival
	expect(arena!=null and not world.save_enabled,"survival uses an isolated profile")
	arena.left=0.
	await ticks(2)
	expect(arena.wave==1 and arena.robots.size()==1,"first wave spawns correctly")
	world.damage_player(1000)
	expect(arena.ended and not arena.cleared and world.integrity==0,"death ends the run")
	await ticks(10)
	expect(world.integrity==0,"survival never auto-revives")
	world.reset_arena()
	for expected in range(1,6):
		place_player(Vector3(0,.05,5.3))
		arena.left=0.
		await ticks(2)
		expect(arena.wave==expected and arena.robots.size()==ARENA.WAVES[expected-1].size(),"wave %d roster" % expected)
		for unit in arena.robots:
			if unit.get_script()==STALKER and expected==3:
				unit.position=Vector3(0,.05,.2)
				unit.rotation.y=0.
				place_player(Vector3(0,.05,-1.25))
				for other in arena.robots:
					if other!=unit: other.apply_pulse(8.)
				unit.share_contact(world.combat_point())
				var health_before:int=world.integrity
				for frame in range(420):
					if unit.attack_count>0: break
					await ticks(1)
				expect(unit.attack_count>0 and world.integrity<health_before,"Stalker lands a real close-range strike")
				expect(unit.melee,"Stalker uses contact damage")
			if unit.get_script()==TITAN and expected==4:
				unit.position=Vector3(0,.05,.2)
				unit.rotation.y=0.
				place_player(Vector3(0,.05,-2.75))
				for other in arena.robots:
					if other!=unit: other.apply_pulse(8.)
				await ticks(3)
				var hp:int=unit.health
				var front:Vector3=unit.global_position-unit.global_basis.z*2.
				unit.receive_energy(24,0.,front)
				expect(unit.health==hp,"Titan blocks frontal damage")
				unit.receive_energy(14,0.,unit.global_position+unit.global_basis.z*2.)
				expect(unit.health==hp-14,"Titan rear is vulnerable")
				expect(world.fire() and unit.disrupted>0.,"real Suit Pulse selects and disrupts a Titan")
				unit.receive_energy(21,0.,front)
				expect(unit.health==hp-35,"Titan takes frontal damage while disrupted")
			unit.apply_pulse(1.)
			unit.receive_energy(500,0.)
		if expected<5:
			world.integrity=60
			world.interact()
			expect(world.integrity==86 and not arena.resupply(),"between-wave resupply grants health once")
	expect(arena.ended and arena.cleared and arena.score>1000,"fifth wave awards the clear")
	expect(FileAccess.get_file_as_bytes(path)==original,"campaign bytes unchanged by survival")
	await open("survival")
	expect(world.survival.earned_kit and world.survival.high_score>1000,"survival score and kit persist")
	await open("free")
	var memories:Node3D=world.memories
	expect(memories!=null,"Free Roam restores Echo Memory")
	for id in MEMORIES.SITES:
		var site:Dictionary=MEMORIES.SITES[id]
		place_player(site.at)
		await ticks(40)
		expect(world.playable_at(site.at),"trace is on playable ground "+str(id))
		var stage:=world.get_world_3d().direct_space_state
		var check:=PhysicsRayQueryParameters3D.create(site.at+Vector3.UP*.5,site.at-Vector3.UP*.6,1)
		expect(not stage.intersect_ray(check).is_empty(),"trace has streamed ground "+str(id))
		world.request_action(&"scan")
		expect(memories.found.has(id) and memories.goal()==site.destination,"scan reveals clue and map destination "+str(id))
		place_player(site.destination)
		await ticks(45)
		var before:int=world.campaign.state.xp
		var robot:Node3D=world.wide.closest_robot(site.destination) if id==&"freight" else null
		if robot!=null: robot.apply_pulse(4.)
		expect(memories.use(site.destination+Vector3.UP*.6),"activity responds to Use "+str(id))
		expect(world.campaign.state.xp==before+20 and memories.resolved.has(id),"objective grants progression "+str(id))
		expect(not memories.use(site.destination+Vector3.UP*.6),"activity payout is one-time "+str(id))
	var bike:CharacterBody3D=world.fleet.traffic[&"bike"]
	bike.position=MEMORIES.COURSE[0]
	bike.rotation.y=PI
	place_player(bike.position+Vector3(1.1,0.,0.))
	await ticks(35)
	world.fleet.enter(bike)
	world.fleet.automated=true
	world.fleet.test_axes=Vector2(0,-1)
	await ticks(2)
	world.interact()
	expect(world.memories.driving,"Use starts the trial while riding")
	for frame in range(1960):
		if not world.memories.driving: break
		await ticks(1)
	expect(world.memories.best>0. and world.memories.best<=MEMORIES.DEADLINE,"motorcycle drives all three gates in time")
	expect(world.campaign.state.collected.has(&"transit_trial"),"first drive awards salvage and XP")
	var time_record:float=world.memories.best
	var roam_path:String=world.save_path
	await open("free")
	expect(world.memories.resolved.size()==3 and world.memories.found.size()==3,"all three records persist")
	expect(is_equal_approx(world.memories.best,time_record),"transit trial best time persists")
	expect(FileAccess.get_file_as_bytes(path)==original,"roam side rewards do not modify campaign profile")
	for item in [path,roam_path,path.get_base_dir().path_join("survival-"+path.get_file())]:
		if FileAccess.file_exists(item): DirAccess.remove_absolute(item)
	print("PHASE8B_GAMEPLAY completed=%s faults=%d" % ["true" if faults==0 else "false",faults])
	quit(int(faults>0))
