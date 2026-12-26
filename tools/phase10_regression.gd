extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const QUICK=preload("res://world/quick_battle.gd")
const SAVE=preload("res://save/phase_one_save.gd")
var city:Node3D
var shell:Node
var failures:=0
var first_hit:=-1.
var normal_time:=0.
var elite_time:=0.
var stalker_attacks:=0
var titan_attacks:=0
var fixture:=OS.get_temp_dir().path_join("echo10-battle-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,message:String) -> void:
	if ok: return
	failures+=1
	push_error("Phase 10: "+message)

func frames(count:int) -> void:
	for tick in count: await physics_frame

func key(code:int,pressed:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func mouse(button:int,pressed:bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func press(code:int) -> void:
	key(code,true)
	key(code,false)

func turn(offset:Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.relative=offset
	root.push_input(event,true)

func face(goal:Vector2) -> void:
	var flat:=goal-Vector2(city.runner.position.x,city.runner.position.z)
	var bearing:=atan2(-flat.x,-flat.y)
	var scale:float=.0032*city.runner.sensitivity
	turn(Vector2(-angle_difference(city.runner.yaw,bearing),city.runner.pitch+.12)/scale)

func walk(point:Vector2) -> bool:
	face(point)
	key(KEY_W,true)
	var arrived:=false
	for tick in 255:
		if not is_instance_valid(city) or shell.world==null: break
		var position_now:Vector3=city.runner.position
		if Vector2(position_now.x,position_now.z).distance_to(point)<.32:
			arrived=true
			break
		if tick%7==0: face(point)
		await physics_frame
	key(KEY_W,false)
	await frames(9)
	check(arrived,"walk reaches %s from normal controls, at %s" % [point,city.runner.position if shell.world!=null else "run ended"])
	return arrived

func aim_at(position_now:Vector3) -> void:
	var camera:Camera3D=city.runner.view
	for attempt in 8:
		var local:=camera.to_local(position_now)
		var scale:float=.0032*city.runner.sensitivity
		turn(Vector2(-atan2(-local.x,-local.z),-atan2(local.y,-local.z))*.83/scale)
		await frames(2)

func shoot(unit:Node3D,ordinal:int) -> void:
	mouse(MOUSE_BUTTON_RIGHT,true)
	await frames(13)
	var original:int=unit.health
	for index in 13:
		if unit.defeated or shell.world==null: break
		await aim_at(unit.eye())
		mouse(MOUSE_BUTTON_LEFT,true)
		mouse(MOUSE_BUTTON_LEFT,false)
		await frames(18)
		if ordinal==0 and first_hit<0. and unit.health<original: first_hit=city.quick.elapsed
		if city.armory.cells[city.armory.slot]==0:
			press(KEY_R)
			await frames(76)
	mouse(MOUSE_BUTTON_RIGHT,false)
	check(unit.defeated,"weapon inputs defeated %s (health %d, at %s, player %s)" % [unit.encounter_name(),unit.health,unit.position,city.runner.position])

func button(at:Node,caption:String) -> Button:
	if at is Button and at.text==caption: return at
	for child in at.get_children():
		var found:=button(child,caption)
		if found!=null: return found
	return null

func begin(elite:bool) -> bool:
	shell.menu.refresh("home")
	var start:=button(shell.menu,"Elite Quick Battle · Titan" if elite else "Quick Battle")
	check(start!=null,"lobby shows requested Quick Battle")
	if start==null: return false
	start.pressed.emit()
	await frames(18)
	city=shell.world
	check(city!=null and city.quick!=null and city.zone==&"market","starts in Meridian Market")
	if city==null or city.quick==null: return false
	check(city.quick.elite==elite and city.armory.equipped and city.armory.cells[0]>0,"armed and correctly configured")
	check(city.quick.units.size()==2 and city.runner.position.distance_to(city.quick.units[0].position)<10.,"opening patrol immediately nearby")
	return true

func play(elite:bool) -> void:
	if not await begin(elite): return
	var run:Node3D=city.quick
	var safe:=Vector2(4.95,38.50)
	if not await walk(safe): return
	press(KEY_E)
	await frames(8)
	check(run.aid_used and city.signal_trace.cells==1,"interact collects real health recovery supplies")
	await shoot(run.units[0],0)
	if shell.world==null: return
	await shoot(run.units[1],1)
	if shell.world==null or run.stage!=QUICK.Stage.DEPOT: return
	for point in [Vector2(10.5,36.94),Vector2(16.03,36.94),Vector2(16.06,41.73)]:
		if not await walk(point): return
	await shoot(run.units[2],2)
	if is_instance_valid(run): stalker_attacks+=run.units[2].attack_count
	if shell.world==null: return
	if elite:
		for point in [Vector2(16.03,49.4),Vector2(16.03,52.32),Vector2(18.20,52.25)]:
			if not await walk(point): return
		var titan:Node3D=run.units[3]
		for tick in 100:
			if titan.state==titan.State.CHARGE: break
			await physics_frame
		check(titan.state==titan.State.CHARGE,"Titan enters a real attack windup")
		var hp:int=city.integrity
		var warned:bool=titan.state==titan.State.CHARGE
		if warned:
			# Move perpendicular to the locked projectile line.
			face(Vector2(16.1,city.runner.position.z))
			key(KEY_W,true)
			await frames(23)
			key(KEY_W,false)
			for tick in 85:
				if titan.attack_count>0: break
				await physics_frame
		titan_attacks=titan.attack_count
		check(titan_attacks>0 and city.integrity==hp,"moving across the warning line avoids the Titan's attack")
		if not await walk(Vector2(18.20,52.25)): return
		press(KEY_2)
		await frames(18)
		press(KEY_Q)
		await frames(5)
		check(run.units[3].disrupted>0.,"Pulse drops the Titan shield")
		await shoot(run.units[3],3)
		if shell.world==null: return
		for point in [Vector2(16.03,52.25),Vector2(16.03,49.6)]:
			if not await walk(point): return
	if not await walk(Vector2(15.82,46.24)): return
	press(KEY_E)
	await frames(12)
	check(run.stage==QUICK.Stage.ESCORT,"real interact starts the rescue escort")
	for point in [Vector2(16.12,47.84),Vector2(16.12,49.83),Vector2(16.12,52.70)]:
		if not await walk(point): return
	await frames(110)
	check(run.exit_step==QUICK.DEPOT_PATH.size(),"technician walked through north doorway. Step %d, position %s, player %s" % [run.exit_step, run.operator_body.position,city.runner.position])
	if elite: elite_time=run.elapsed
	else: normal_time=run.elapsed
	press(KEY_E)
	await frames(16)
	check(shell.world==null and button(shell.menu,"Play Again")!=null,"extraction shows the results panel")

func run() -> void:
	root.size=Vector2i(1280,720)
	shell=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=fixture
	var campaign:=ConfigFile.new()
	campaign.set_value("Campaign","Completed",3)
	campaign.set_value("Profile","Name","Quick Battle test fixture")
	check(SAVE.new().write(campaign,fixture)==OK,"make isolated fixture")
	var original:=FileAccess.get_file_as_bytes(fixture)
	var roam:=fixture.get_base_dir().path_join("roam-"+fixture.get_file())
	await play(false)
	var earned:=SAVE.new().read(roam)
	check(first_hit>=0. and first_hit<30.,"first combat hit inside thirty simulation seconds")
	check(int(earned.get_value("Campaign","XP",0))==60 and int(earned.get_value("Campaign","Salvage",0))==3,"first clear persists stated reward")
	check(FileAccess.get_file_as_bytes(fixture)==original,"campaign profile byte-identical")
	var loot:Dictionary=earned.get_value("Campaign","Collected",{})
	check(loot.has(QUICK.KEY),"elite unlock persisted")
	if loot.has(QUICK.KEY):
		shell.menu.show_page("quick_armory")
		var upgrade:=button(shell.menu,"Calibrate · 3 field salvage")
		check(upgrade!=null and not upgrade.disabled,"first clear enables calibration")
		if upgrade!=null and not upgrade.disabled: upgrade.pressed.emit()
		earned=SAVE.new().read(roam)
		check(int(earned.get_value("Campaign","CalibratedWeapons",0))==1 and int(earned.get_value("Campaign","Salvage",0))==0,"spend field salvage on real weapon calibration")
		await play(true)
		earned=SAVE.new().read(roam)
		check(int(earned.get_value("Campaign","XP",0))==160 and int(earned.get_value("Campaign","Salvage",0))==4,"elite payout persists without repeating normal reward")
		check(FileAccess.get_file_as_bytes(fixture)==original,"elite and calibration preserve campaign profile")
	check(stalker_attacks>0,"approaching the Depot provokes a live Stalker attack")
	shell.queue_free()
	await process_frame
	DirAccess.remove_absolute(fixture)
	if FileAccess.file_exists(roam): DirAccess.remove_absolute(roam)
	print("PHASE10_QUICK_BATTLE completed=%s faults=%d first_hit_s=%.2f normal_s=%.2f elite_s=%.2f stalker_attacks=%d titan_attacks=%d" % [str(failures==0),failures,first_hit,normal_time,elite_time,stalker_attacks,titan_attacks])
	quit(int(failures>0))
