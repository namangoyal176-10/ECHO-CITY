extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const SAVE=preload("res://save/phase_one_save.gd")
const PROGRESS=preload("res://campaign/progress.gd")
const OPS=preload("res://campaign/chapter_one.gd")

var shell:Node
var world:Node
var chapter:Node3D
var failures:=0
var stage_test:=0
var path:=OS.get_temp_dir().path_join("echo-chapter-%d.cfg"%OS.get_process_id())

func _initialize()->void:
	call_deferred("run")

func check(ok:bool,message:String)->void:
	if ok: return
	failures+=1
	push_error("Chapter One L%d: %s"%[stage_test,message])

func ticks(count:int)->void:
	for i in range(count): await physics_frame

func walk(at:Vector2, timeout:=430)->void:
	for frame in range(timeout):
		if world.move_toward_point(at):
			world.runner.command=Vector2.ZERO
			return
		await physics_frame
	check(false,"path to %s blocked at %s" % [at,world.runner.position])

func park(at:Vector2, timeout:=2300)->void:
	var ride:CharacterBody3D=world.fleet.current
	if ride==null:
		check(false,"no mounted vehicle")
		return
	var arrived:=false
	for frame in range(timeout):
		var offset:=at-Vector2(ride.position.x,ride.position.z)
		var distance:=offset.length()
		if distance<1.12:
			arrived=true
			break
		ride.rotation.y=atan2(-offset.x,-offset.y)
		world.fleet.test_axes=Vector2(0.,-clampf(distance/62.,.085,1.))
		world.fleet.test_brake=distance<18. and ride.speed>maxf(4.,distance*.80)
		await physics_frame
	world.fleet.test_axes=Vector2.ZERO
	world.fleet.test_brake=true
	await ticks(52)
	world.fleet.test_brake=false
	check(arrived,"vehicle route to %s blocked at %s" % [at,ride.position])

func use()->void:
	world.runner.command=Vector2.ZERO
	world.interact()
	await ticks(3)

func run()->void:
	shell=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=path
	var selected:=OS.get_environment("ECHO_CHAPTER_LEVEL").to_int()
	var config:=ConfigFile.new()
	var first:=6 if selected<6 else selected
	var progress:=PROGRESS.new()
	progress.load_from(config)
	for id in range(1,first): progress.award(id)
	config.set_value("Progress","DeadChannel",4)
	config.set_value("Progress","Blackout",4)
	check(SAVE.new().write(config,path)==OK,"fixture written")
	for id in range(first,11 if selected==0 else first+1):
		stage_test=id
		shell.launch("story",id,true,false)
		world=shell.world
		chapter=world.chapter
		world.runner.automated=true
		world.fleet.automated=true
		await ticks(10)
		var before:=failures
		match id:
			6: await hunt()
			7: await escape()
			8: await vault()
			9: await archive()
			10: await guardian()
		await ticks(5)
		var saved:=PROGRESS.new()
		saved.load_from(SAVE.new().read(path))
		check(shell.world==null and saved.completed==id,"completion screen and persisted unlock (stage %d)"%chapter.stage if is_instance_valid(chapter) else "completion screen and persisted unlock")
		print("PHASE5_LEVEL ",id," completed=",failures==before," xp=",saved.xp)
		if failures!=before: break
		if id==10:
			check(saved.suit_tier==3 and saved.rank()=="City Warden","chapter reward persisted")
	if failures==0 and selected==0:
		var contents:=FileAccess.get_file_as_bytes(path)
		shell.launch("story",6,true,true)
		world=shell.world
		chapter=world.chapter
		check(chapter.stage==0 and not world.save_enabled,"level replay starts at zero without writes")
		world.runner.automated=true
		await hunt()
		await ticks(5)
		check(shell.world==null and contents==FileAccess.get_file_as_bytes(path),"completed replay preserves save bytes")
	DirAccess.remove_absolute(path)
	print("PHASE5_CHAPTER completed=",failures==0," selected=",selected," physics_frames=",Engine.get_physics_frames())
	quit(0 if failures==0 else 51)

func hunt()->void:
	await walk(Vector2(42.66,139.65))
	await use()
	check(chapter.stage==1 and chapter.scan(),"calibration unlocks Echo Vision")
	world.runner.touch_crouch=true
	await walk(Vector2(43.,143.1),520)
	await ticks(75)
	check(chapter.stage==2,"stealth scan has located the patrol")
	world.runner.touch_crouch=false
	await walk(Vector2(46.,144.92))
	await use()
	await ticks(90)
	check(chapter.stage==3 and world.runner.position.y>2.17,"authored traverse reaches the physical rooftop")
	await walk(Vector2(46.8,147.75))
	await use()

func escape()->void:
	await walk(Vector2(2.8,527.15))
	await use()
	check(chapter.stage==1,"manifest recovered")
	var suv:=OS.get_environment("ECHO_CHAPTER_RIDE")=="suv"
	if suv:
		await walk(Vector2(7.40,527.15))
		await walk(Vector2(7.40,529.15))
	else: await walk(Vector2(5.05,529.40))
	await use()
	check(world.fleet.current!=null and world.fleet.current.variant==(&"suv" if suv else &"bike"),"board chosen vehicle for chase")
	if world.fleet.current==null: return
	var parked_integrity:float=world.fleet.current.condition
	await ticks(230)
	check(world.fleet.current.condition<parked_integrity,"staying parked lets the telegraphed pursuer land a hit")
	await park(Vector2(3.25,510.))
	await park(Vector2(3.25,474.6))
	check(chapter.stage==2 and chapter.chase.visible,"pursuer and north checkpoint active")
	await park(Vector2(3.25,385.3))
	check(chapter.stage==3,"driven across Floodline bridge")
	await park(Vector2(3.25,354.9))
	check(world.fleet.exit(),"safe dismount after chase")
	await walk(Vector2(-12.65,354.3),620)
	await walk(Vector2(-12.65,350.05))
	await use()

func route(order:Array)->void:
	check(chapter.paused(),"routing window opened")
	if not chapter.paused(): return
	chapter.route_signal((int(order[0])+1)%order.size())
	check(chapter.cue==0 and chapter.paused(),"incorrect circuit resets the trace")
	for index:int in order: chapter.route_signal(index)
	await ticks(3)
	check(not chapter.paused(),"correct route closes window")
	world.runner.automated=true

func vault()->void:
	await walk(Vector2(-40.0,358.7))
	await walk(Vector2(-41.03,358.7))
	await use()
	check(chapter.stage==1 and chapter.contains(world.runner.position),"working culvert lift")
	world.runner.sprint=true
	world.runner.command=Vector2.RIGHT
	await ticks(18)
	world.runner.touch_crouch=true
	await ticks(3)
	check(world.runner.slide_left>0. and world.runner.capsule.height<1.3,"sprint-crouch starts a low slide")
	world.runner.touch_crouch=false
	world.runner.command=Vector2.ZERO
	await ticks(43)
	await walk(Vector2(-61.0,354.55))
	await use()
	await ticks(86)
	check(world.runner.position.z>357.1,"vault physically clears the rail")
	await walk(Vector2(-59.2,358.15))
	await use()
	await route(OPS.POWER_ROUTE)
	await ticks(37)
	check(chapter.stage==2 and chapter.passage.collision_layer==0,"puzzle opens concealed door")
	await walk(Vector2(-60.55,359.64))
	await walk(Vector2(-60.55,362.0))
	await walk(Vector2(-54.,368.5))
	await use()
	check(chapter.stage==3,"sample recovered")
	await walk(Vector2(-60.55,362.0))
	await walk(Vector2(-60.55,359.5))
	await walk(Vector2(-54.8,358.0))
	await walk(Vector2(-54.8,354.1))
	await walk(Vector2(-61.,352.65))
	await use()

func archive()->void:
	await walk(Vector2(-38.,540.8))
	await walk(Vector2(-38.,548.5))
	await walk(Vector2(-40.36,548.77))
	await use()
	check(chapter.stage==1,"Glassline route log recovered through main entrance")
	await walk(Vector2(-38.72,551.75))
	await use()
	await route(OPS.ARCHIVE_ROUTE)
	check(chapter.stage==2,"classified archive unlock")
	await use()

func guardian()->void:
	await walk(Vector2(-33.55,539.83))
	await use()
	check(chapter.stage==1 and chapter.contains(world.runner.position),"Guardian lift works")
	await walk(Vector2(-82.96,539.4))
	var boss:Node3D=chapter.boss
	var zero: int=boss.health
	boss.receive_energy(40,0.)
	check(boss.health==zero,"closed armor rejects weapon hits")
	check(chapter.shield(),"shield activates")
	var hp:int=world.integrity
	world.damage_player(30)
	check(world.integrity==hp and chapter.shield_left<3.2,"shield blocks damage with a finite duration")
	world.runner.command=Vector2.LEFT
	world.runner.dodge_pending=true
	await ticks(2)
	check(world.runner.dodge_left>0.,"dodge starts through the regular controller")
	await walk(Vector2(-82.96,539.4))
	var attack_modes:Dictionary={}
	for phase in range(3):
		if boss.defeated: break
		await ticks(6)
		check(boss.phase==phase,"boss phase order")
		boss.start_warning()
		check(boss.warning_left>.7 and boss.warning_shapes[0].visible,"physical attack warning")
		attack_modes[boss.attack]=true
		if phase==2 and boss.attack!=2:
			await ticks(62)
			boss.start_warning()
			attack_modes[boss.attack]=true
		check(world.fire() and boss.disrupted>0.,"real Suit Pulse opens core")
		for tick in range(150):
			if boss.defeated or boss.phase>phase: break
			world.shoot_at(boss.weakpoint())
			await ticks(1)
		if not boss.defeated:
			world.armory.start_reload()
			await ticks(89)
	check(boss.defeated and chapter.stage==2 and world.confirmed_hits>=12,"projectiles defeat all three boss phases")
	check(attack_modes.size()==3,"beam, strike and multiple rings were observed")
	await walk(Vector2(-81.6,545.7))
	await walk(Vector2(-83.0,550.85))
	await use()
