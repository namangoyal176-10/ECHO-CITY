extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const ROAD=preload("res://world/relay_patrol.gd")
const SAVE=preload("res://save/phase_one_save.gd")
const OPERATIVES=preload("res://characters/operatives.gd")
var city:Node3D
var shell:Node
var mobile:=false
var look_pos:=Vector2.ZERO
var move_pos:=Vector2.ZERO
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,message:String) -> void:
	if ok: return
	failures+=1
	push_error("Phase 9E: "+message)

func frames(count:int) -> void:
	for tick in count: await physics_frame

func key(code:int,pressed:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)

func mouse(button:int,pressed:bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=pressed
	Input.parse_input_event(event)

func touch(at:Vector2,index:int,pressed:bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.position=at
	event.pressed=pressed
	root.push_input(event,true)

func drag(at:Vector2,index:int,offset:Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.index=index
	event.position=at
	event.relative=offset
	root.push_input(event,true)

func tap(action:StringName,desktop:int,mouse_event:=false) -> void:
	if mobile:
		var pad:Control=city.hud.mobile_pad
		check(pad.buttons.has(action),"visible mobile action "+action)
		if not pad.buttons.has(action): return
		var at:Vector2=pad.buttons[action].rect.get_center()
		touch(at,8,true)
		touch(at,8,false)
	elif mouse_event:
		mouse(desktop,true)
		mouse(desktop,false)
	else:
		key(desktop,true)
		key(desktop,false)
	Input.flush_buffered_events()

func turn(offset:Vector2) -> void:
	if mobile: drag(look_pos,2,offset)
	else:
		var event:=InputEventMouseMotion.new()
		event.relative=offset
		root.push_input(event,true)
	Input.flush_buffered_events()

func show_facing(goal:Vector3,pitch:float) -> void:
	var flat:Vector3=goal-city.runner.position
	var bearing:=atan2(-flat.x,-flat.z)
	var factor:float=.0032*city.runner.sensitivity
	turn(Vector2(-angle_difference(city.runner.yaw,bearing),city.runner.pitch-pitch)/factor)

func forward(active:bool) -> void:
	if mobile:
		touch(move_pos,3,active)
		if active: drag(move_pos+Vector2(0,-98),3,Vector2(0,-98))
	else: key(KEY_W,active)
	Input.flush_buffered_events()

func walk_to(point:Vector2) -> void:
	show_facing(Vector3(point.x,0.,point.y),-.12)
	forward(true)
	var arrived:=false
	for tick in 230:
		var at:Vector3=city.runner.position
		if Vector2(at.x,at.z).distance_to(point)<.44:
			arrived=true
			break
		if tick%8==0: show_facing(Vector3(point.x,0.,point.y),-.12)
		await physics_frame
	forward(false)
	await frames(10)
	check(arrived,"walked to %s through movement input, at %s" % [point,city.runner.position])

func aim_at(goal:Vector3) -> void:
	var camera:Camera3D=city.runner.view
	for attempt in 8:
		var local:=camera.to_local(goal)
		var pitch_delta:=atan2(local.y,-local.z)
		var yaw_delta:=atan2(-local.x,-local.z)
		var factor:float=.0032*city.runner.sensitivity
		turn(Vector2(-yaw_delta,-pitch_delta)*.80/factor)
		await frames(2)

func button(at:Node,caption:String) -> Button:
	if at is Button and at.text==caption: return at
	for child in at.get_children():
		var found:=button(child,caption)
		if found!=null: return found
	return null

func patrol_run(touch_mode:bool,operative:StringName) -> void:
	mobile=touch_mode
	shell.replay_touch_input=mobile
	shell.menu.refresh("missions")
	var track:=button(shell.menu,"Track in Free Roam")
	check(track!=null,"Lobby dispatch is accessible")
	if track==null: return
	track.pressed.emit()
	await frames(18)
	city=shell.world
	check(city.runner.operative==operative and city.tracked_activity==ROAD.KEY,"dispatch selected requested operative and contract")
	var unit:Node3D=city.road_patrol.unit
	check(is_instance_valid(unit),"patrol spawned")
	if not is_instance_valid(unit): return
	if mobile:
		var bounds:Rect2=city.hud.mobile_pad.bounds
		look_pos=bounds.position+bounds.size*Vector2(.62,.37)
		move_pos=bounds.position+bounds.size*Vector2(.13,.82)
		touch(look_pos,2,true)
		Input.flush_buffered_events()
		tap(&"swap",KEY_2)
		tap(&"swap",KEY_3)
		tap(&"swap",KEY_1)
	else:
		tap(&"swap",KEY_2)
		tap(&"swap",KEY_3)
		tap(&"swap",KEY_1)
	check(city.armory.slot==0 and city.mounted_correctly(),"equipped visible ECHO-X1 after inventory switching")
	for point in [ROAD.APPROACH[0],ROAD.APPROACH[1],Vector2(3.25,17.85)]:
		await walk_to(point)
	if mobile: tap(&"aim",MOUSE_BUTTON_RIGHT,true)
	else:
		mouse(MOUSE_BUTTON_RIGHT,true)
		Input.flush_buffered_events()
	await frames(14)
	check(city.runner.aiming,"aim input recognized")
	await aim_at(unit.eye())
	var start_health:int=unit.health
	var rounds:int=city.armory.cells[0]
	for shot in 8:
		if unit.defeated: break
		await aim_at(unit.eye())
		var combined_input:=mobile and shot==0
		var original:Vector3=city.runner.position
		if combined_input:
			touch(move_pos,3,true)
			drag(move_pos+Vector2(75,0),3,Vector2(75,0))
		tap(&"shoot",MOUSE_BUTTON_LEFT,true)
		await frames(17)
		if combined_input:
			check(city.runner.aiming and city.runner.position.distance_to(original)>.08 and city.armory.cells[0]==rounds-1,"mobile moves, aims and fires with separate touches")
			touch(move_pos,3,false)
	check(city.armory.cells[0]<rounds,"quick fire consumes ECHO-X1 ammo")
	check(start_health==74 and unit.health==0 and unit.defeated and city.road_patrol.cleared,"actual input reduces Sentinel to zero and clears mission")
	check(unit.animator.current_animation in [&"Death",&"Dead",&"TurnOff"],"defeat animation selected")
	check(unit.vehicle_contact.collision_layer==0,"destroyed enemy frees its collision")
	var saved:String=city.save_path
	var config:=SAVE.new().read(saved)
	var earned:Dictionary=config.get_value("Campaign","Collected",{})
	check(earned.has(ROAD.KEY) and int(config.get_value("Campaign","XP",0))==20 and int(config.get_value("Campaign","Salvage",0))==1,"exact once patrol reward saved")
	if mobile: touch(look_pos,2,false)
	else: mouse(MOUSE_BUTTON_RIGHT,false)
	tap(&"reload",KEY_R)
	await frames(80)
	check(city.armory.cells[0]==8,"normal reload fills ECHO-X1")
	shell.open_home()
	shell.dispatch(ROAD.KEY)
	await frames(17)
	check(shell.world.road_patrol.cleared and shell.world.road_patrol.unit==null,"reward and clear persist on relaunch")
	shell.open_home()
	DirAccess.remove_absolute(saved)

func melee_trial() -> void:
	mobile=false
	shell.replay_touch_input=false
	shell.launch("combat",0,false,false)
	await frames(18)
	city=shell.world
	var unit:Node3D=city.sentinel
	check(unit!=null,"training robot available for melee and collision")
	if unit==null: return
	var from:Vector3=unit.position+Vector3(0,.05,1.4)
	city.runner.position=from
	await frames(3)
	show_facing(unit.position,-.12)
	forward(true)
	await frames(20)
	var separation:=Vector2(city.runner.position.x-unit.position.x,city.runner.position.z-unit.position.z).length()
	forward(false)
	check(separation>.68 and separation<1.65,"walking into a live robot stops before overlap")
	var before:int=unit.health
	var ammo:int=city.armory.cells[city.armory.slot]
	show_facing(unit.position,-.12)
	tap(&"melee",KEY_F)
	await frames(12)
	check(unit.health==before-28 and city.armory.cells[city.armory.slot]==ammo,"melee through F applies impact without spending ammunition")
	tap(&"melee",KEY_F)
	await frames(8)
	check(unit.health==before-28,"rapid second melee blocked by cooldown")
	shell.open_home()

func run() -> void:
	root.size=Vector2i(1280,720)
	shell=SHELL.instantiate()
	root.add_child(shell)
	for use_mobile in [false,true]:
		shell.profile=OS.get_temp_dir().path_join("echo9e-fight-%d-%d.cfg"%[OS.get_process_id(),int(use_mobile)])
		var clean:=ConfigFile.new()
		if use_mobile:
			clean.set_value("Campaign","Completed",3)
			clean.set_value("Operatives","Selected","nova")
			check(SAVE.new().write(clean,shell.profile)==OK,"isolated unlocked Nova fixture")
		await patrol_run(use_mobile,OPERATIVES.NOVA if use_mobile else OPERATIVES.RAVEN)
		DirAccess.remove_absolute(shell.profile)
	await melee_trial()
	shell.queue_free()
	await process_frame
	print("PHASE9E_INPUT_COMBAT completed=%s faults=%d" % [str(failures==0),failures])
	quit(int(failures>0))
