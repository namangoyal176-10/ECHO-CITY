extends "res://tools/phase10_regression.gd"

const ROBOT=preload("res://enemies/watcher.gd")
const OPERATIVES=preload("res://characters/operatives.gd")
var first_damage:=0.
var sentinel_travel:=0.
var drone_travel:=0.
var cover_tested:=false
var guardian_attacks:=0
var difficulty_hits:=[]

func touch(index:int,at:Vector2,pressed:bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.position=at
	event.pressed=pressed
	root.push_input(event,true)

func drag(index:int,at:Vector2,offset:Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.index=index
	event.position=at
	event.relative=offset
	root.push_input(event,true)

func tap(action:StringName) -> void:
	var at:Vector2=city.hud.mobile_pad.buttons[action].rect.get_center()
	touch(8,at,true)
	touch(8,at,false)

func turn(offset:Vector2) -> void:
	if not shell.replay_touch_input:
		super.turn(offset)
		return
	var bounds:Rect2=city.hud.mobile_pad.bounds
	drag(2,bounds.position+bounds.size*Vector2(.62,.37),offset)

func aggro_trial() -> void:
	if not await begin(false): return
	check(city.runner.operative==OPERATIVES.RAVEN and not city.save_enabled,"Raven starts an isolated Quick Battle")
	var sentry:Node3D=city.quick.units[0]
	var drone:Node3D=city.quick.units[1]
	var start_a:Vector3=sentry.position
	var start_b:Vector3=drone.position
	while city.integrity==100 and city.quick.elapsed<3.5: await physics_frame
	first_damage=city.quick.elapsed
	check(city.integrity<100 and city.enemy_bolts.impacts>0,"player takes damage from an unprovoked patrol")
	while drone.attack_count==0 and city.quick.elapsed<4.2: await physics_frame
	check(sentry.attack_count>0 and drone.attack_count>0,"both starting actors release a real attack")
	face(Vector2(4.42,33.30))
	key(KEY_SHIFT,true)
	key(KEY_W,true)
	await frames(34)
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	sentinel_travel=sentry.position.distance_to(start_a)
	drone_travel=drone.position.distance_to(start_b)
	check(city.runner.position.z<35.0 and sentinel_travel>1.4 and drone_travel>1.0,"Raven retreats, Sentinel closes and Watcher changes position")
	check(sentry.state==ROBOT.State.PURSUE or sentry.state==ROBOT.State.CHARGE,"Sentinel stays engaged as Raven retreats")
	# Take the south approach to the Copperline wall, then wait on the protected side.
	for point in [Vector2(9.85,34.03),Vector2(12.0,34.03)]:
		if not await walk(point): return
	var hp:int=city.integrity
	await frames(45)
	cover_tested=not sentry.brain.visible and not drone.brain.visible and city.integrity==hp
	check(cover_tested,"wall and range break contact without through-cover damage")
	check(sentry.state in [ROBOT.State.SEARCH,ROBOT.State.RETURN,ROBOT.State.INVESTIGATE] or drone.state==ROBOT.State.SEARCH,"a patrol actor searches or returns after losing contact")
	press(KEY_F2)
	await frames(4)
	var restart:=button(city.hud,"Restart Quick Battle")
	check(city.hud.panel.visible and restart!=null,"pause offers a Quick Battle restart")
	if restart==null: return
	restart.pressed.emit()
	await frames(18)
	city=shell.world
	check(city!=null and city.quick.defeated==0 and city.integrity==100 and city.quick.elapsed<.5,"restart resets the fight without awarding progress")

func mobile_trial() -> void:
	shell.replay_touch_input=true
	if not await begin(false): return
	check(city.mobile_session and city.runner.operative==OPERATIVES.NOVA,"Nova is selected in the Android input route")
	var pad:Control=city.hud.mobile_pad
	var look:Vector2=pad.bounds.position+pad.bounds.size*Vector2(.62,.37)
	var move:Vector2=pad.bounds.position+pad.bounds.size*Vector2(.13,.82)
	touch(2,look,true)
	tap(&"aim")
	await frames(14)
	var unit:Node3D=city.quick.units[0]
	await aim_at(unit.eye())
	var before:int=unit.health
	var at:Vector3=city.runner.position
	var ammo:int=city.armory.cells[0]
	touch(3,move,true)
	drag(3,move+Vector2(0,-66),Vector2(0,-66))
	tap(&"shoot")
	await frames(12)
	touch(3,move,false)
	check(city.runner.aiming and city.runner.position.distance_to(at)>.04 and city.armory.cells[0]==ammo-1,"aim, fire and move on separate simultaneous contacts")
	for attempt in range(5):
		if unit.defeated: break
		await aim_at(unit.eye())
		tap(&"shoot")
		await frames(16)
	check(unit.health<before and unit.defeated and city.quick.defeated==1,"touch fire damages, defeats and counts a patrol robot")
	touch(2,look,false)
	shell.replay_touch_input=false

func guardian_trial() -> void:
	shell.menu.refresh("practice")
	var training:=button(shell.menu,"Robot Encounters")
	check(training!=null,"Robot Encounters is available")
	if training==null: return
	training.pressed.emit()
	await frames(20)
	city=shell.world
	for setting in 3:
		press(KEY_T)
		await frames(5)
	var boss:Node3D=city.arena_boss
	check(boss!=null,"real T input selects Guardian")
	if boss==null: return
	await frames(190)
	guardian_attacks=boss.attacks
	check(guardian_attacks>0 and city.integrity<100,"Guardian's marked sweep resolves and hits a stationary operative")
	if not await walk(Vector2(0.,2.3)): return
	press(KEY_Q)
	await frames(9)
	check(boss.disrupted>0.,"normal Pulse exposes the Guardian core")
	var before:int=boss.health
	mouse(MOUSE_BUTTON_RIGHT,true)
	await frames(13)
	await aim_at(boss.weakpoint())
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await frames(20)
	mouse(MOUSE_BUTTON_RIGHT,false)
	check(boss.health<before,"normal weapon input damages the exposed Guardian")

func measure_difficulty(profile:ConfigFile) -> void:
	for index in [0,2]:
		profile.set_value("Player","Difficulty",index)
		check(SAVE.new().write(profile,fixture)==OK,"write difficulty choice to sandbox profile")
		if not await begin(false): return
		while city.integrity==100 and city.quick.elapsed<4.5: await physics_frame
		check(city.difficulty==index and city.integrity<100,"selected difficulty provokes a live hit")
		difficulty_hits.append(Vector2(city.quick.elapsed,100-city.integrity))
	if difficulty_hits.size()==2:
		var easy:Vector2=difficulty_hits[0]
		var hard:Vector2=difficulty_hits[1]
		check(hard.x<easy.x and hard.y>easy.y,"Hard reacts faster and inflicts more damage than Easy")

func run() -> void:
	root.size=Vector2i(1280,720)
	shell=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=fixture
	var profile:=ConfigFile.new()
	profile.set_value("Campaign","Completed",3)
	check(SAVE.new().write(profile,fixture)==OK,"isolated test profile initializes")
	var original:=FileAccess.get_file_as_bytes(fixture)
	await aggro_trial()
	check(FileAccess.get_file_as_bytes(fixture)==original,"chase and restart preserve the campaign")
	profile.set_value("Operatives","Selected","nova")
	check(SAVE.new().write(profile,fixture)==OK,"write Nova selection to test fixture")
	await mobile_trial()
	await guardian_trial()
	await measure_difficulty(profile)
	shell.queue_free()
	await process_frame
	DirAccess.remove_absolute(fixture)
	print("PHASE10B_ENEMY_AGGRO completed=%s faults=%d first_damage_s=%.2f sentinel_m=%.2f watcher_m=%.2f cover=%s guardian_attacks=%d difficulty_time_damage=%s" %
		[str(failures==0),failures,first_damage,sentinel_travel,drone_travel,str(cover_tested),guardian_attacks,str(difficulty_hits)])
	quit(int(failures>0))
