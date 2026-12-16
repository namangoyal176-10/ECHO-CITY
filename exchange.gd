extends "res://environments/relay_exchange.gd"

const RUNNER=preload("res://characters/raven.gd")
const WATCHER=preload("res://enemies/watcher.gd")
const PULSE=preload("res://abilities/pulse_tuning.gd")
const EMITTER=preload("res://weapons/pulse_emitter.gd")
const MISSION=preload("res://missions/dead_channel.gd")
const INVENTORY=preload("res://inventory/field_inventory.gd")
const SAVE=preload("res://save/phase_one_save.gd")
const SOUND=preload("res://audio/soundstage.gd")
const HUD=preload("res://ui/showcase_hud.gd")
const INPUT=preload("res://input/control_bindings.gd")
const SPAWN=Vector3(0,.05,6.1)

var runner: CharacterBody3D
var guard: Node3D
var emitter: MeshInstance3D
var audio: Node
var hud: CanvasLayer
var mission := MISSION.new()
var inventory := INVENTORY.new()
var save := SAVE.new()
var config: ConfigFile
var choices: Dictionary
var integrity := 100
var pulse_pending := false
var interaction_pending := false
var entrance_open := false
var exit_open := false
var elapsed := 0
var step_index := 0
var route_walk := false
var route_run := false
var route_jump := false
var route_crouch := false
var route_attack := false
var route_camera := false
var smoke := false
var benchmark := false
var capture_mode := false
var hud_elapsed := 0.0

func _ready() -> void:
	INPUT.install()
	var args:=OS.get_cmdline_user_args()
	smoke="--smoke" in args or "--benchmark" in args
	benchmark="--benchmark" in args
	capture_mode="--review-capture" in args
	config=ConfigFile.new() if smoke or capture_mode else save.read()
	choices={
		&"Music":float(config.get_value("Audio","Music",.55)),
		&"Ambience":float(config.get_value("Audio","Ambience",.58)),
		&"Effects":float(config.get_value("Audio","Effects",.74)),
		&"Sensitivity":float(config.get_value("Player","Sensitivity",1.0)),
		&"Quality":int(config.get_value("Player","Quality",1)),
	}
	build_exchange()
	apply_quality(clampi(int(choices[&"Quality"]),0,2))
	audio=SOUND.new()
	add_child(audio)
	for bus in [&"Music",&"Ambience",&"Effects"]: audio.volume(bus,choices[bus])
	hud=HUD.new()
	add_child(hud)
	hud.settings(choices)
	hud.action_requested.connect(request_action)
	hud.option_changed.connect(set_option)
	runner=RUNNER.new()
	runner.position=SPAWN
	runner.automated=smoke or capture_mode
	runner.sensitivity=clampf(choices[&"Sensitivity"],.25,2.25)
	runner.hud_touch=hud
	add_child(runner)
	runner.footstep.connect(func(): audio.play_at(&"footstep",runner.global_position))
	runner.landed.connect(func(): audio.play_at(&"footstep",runner.global_position))
	guard=WATCHER.new()
	guard.position=Vector3(2.65,1.34,-.65)
	add_child(guard)
	guard.warning.connect(func(): audio.play_at(&"warning",guard.global_position))
	guard.attack.connect(hit_player)
	emitter=EMITTER.new()
	emitter.material_override=materials.cyan
	add_child(emitter)
	restore_progress(config)
	if mission.phase>=MISSION.Phase.DISRUPT: cache_visual.visible=false
	if not runner.automated and DisplayServer.get_name()!="headless" and not OS.has_feature("mobile"):
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if capture_mode: capture_review.call_deferred()

func set_option(option: StringName,value: float) -> void:
	choices[option]=value
	if option==&"Sensitivity":
		runner.sensitivity=value
	elif option==&"Quality":
		apply_quality(int(value))
	else:
		audio.volume(option,value)
	config.set_value("Player" if option in [&"Sensitivity",&"Quality"] else "Audio",option,value)
	if not smoke and not capture_mode: save.write(config)

func request_action(action: StringName) -> void:
	match action:
		&"jump": runner.request_jump()
		&"crouch": runner.touch_crouch=not runner.touch_crouch
		&"pulse": pulse_pending=true
		&"interact": interaction_pending=true
		&"settings": toggle_settings()

func toggle_settings() -> void:
	hud.panel.visible=not hud.panel.visible
	if hud.touch_row!=null: hud.touch_row.visible=not hud.panel.visible
	runner.automated=hud.panel.visible
	runner.command=Vector2.ZERO
	runner.touch_move=-1
	runner.touch_look=-1
	runner.touch_vector=Vector2.ZERO
	if not OS.has_feature("mobile"):
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if hud.panel.visible else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("settings"):
		toggle_settings()
	elif event.is_action_pressed("pause"):
		if hud.panel.visible: toggle_settings()
		else: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	elif not hud.panel.visible:
		if event.is_action_pressed("interact"): interaction_pending=true
		if event.is_action_pressed("pulse"): pulse_pending=true

func restore_progress(from: ConfigFile) -> void:
	var fallback:=MISSION.Phase.COMPLETE if from.get_value("Progress","DeadChannelComplete",false) else MISSION.Phase.TERMINAL
	mission.phase=clampi(int(from.get_value("Progress","DeadChannel",fallback)),MISSION.Phase.TERMINAL,MISSION.Phase.COMPLETE) as MISSION.Phase
	inventory.has_relay_cell=mission.phase in [MISSION.Phase.DISRUPT,MISSION.Phase.DELIVER]
	if mission.phase==MISSION.Phase.COMPLETE: inventory.reward()

func record_progress() -> void:
	config.set_value("Progress","DeadChannel",mission.phase)
	if not smoke and not capture_mode:
		var error:=save.write(config)
		if error!=OK: push_warning("Progress save failed: "+error_string(error))

func verify_save() -> bool:
	var path: String=OS.get_temp_dir().path_join("echocity-phase1-"+str(OS.get_process_id())+".cfg")
	var fixture:=ConfigFile.new()
	fixture.set_value("Progress","DeadChannel",mission.phase)
	fixture.set_value("Audio","Effects",.42)
	if save.write(fixture,path)!=OK: return false
	var result: ConfigFile=save.read(path)
	var write_again: Error=save.write(fixture,path)
	DirAccess.remove_absolute(path)
	return write_again==OK and int(result.get_value("Progress","DeadChannel",-1))==MISSION.Phase.COMPLETE and is_equal_approx(float(result.get_value("Audio","Effects",0.)),.42)

func interact() -> void:
	if inventory.pulse_cells==0 and runner.global_position.distance_to(MISSION.OUTSIDE)<1.75:
		inventory.pulse_cells=INVENTORY.MAX_CELLS if mission.phase==MISSION.Phase.COMPLETE else 3
		hud.flash("Uplink reserve restored your pulse cells.")
		audio.play_at(&"reward",runner.global_position)
		return
	match mission.use(runner.global_position+Vector3.UP*.6):
		&"dispatch":
			record_progress()
			hud.flash("Dispatch recovered. The reserve cell is in the West Store.")
			audio.play_at(&"warning",runner.global_position)
		&"cache":
			inventory.has_relay_cell=true
			record_progress()
			cache_visual.visible=false
			hud.flash("Relay cell secured. The Watcher is guarding the street uplink.")
			audio.play_at(&"reward",runner.global_position)
		&"complete":
			inventory.has_relay_cell=false
			inventory.reward()
			record_progress()
			hud.flash("UPLINK RESTORED   /   PULSE CAPACITY INCREASED TO FOUR")
			audio.play_at(&"reward",runner.global_position)

func fire() -> bool:
	if guard.disrupted>0 or inventory.pulse_cells<=0: return false
	var start: Vector3=runner.global_position+Vector3.UP*1.35
	var target: Vector3=guard.global_position
	if start.distance_to(target)>PULSE.RANGE or not guard.clear_line(start,target):
		hud.flash("Watcher out of pulse range or behind cover.")
		return false
	if not inventory.spend_pulse(): return false
	guard.apply_pulse(PULSE.DISRUPTION)
	emitter.flash(start,target)
	audio.play_at(&"pulse",start)
	var before:=mission.phase
	mission.pulse_confirmed()
	if before!=mission.phase: record_progress()
	return true

func hit_player() -> void:
	integrity=maxi(0,integrity-15)
	route_attack=true
	hud.flash("Watcher strike   /   integrity damaged")
	audio.play_at(&"warning",runner.global_position)
	if integrity==0:
		runner.position=SPAWN
		runner.velocity=Vector3.ZERO
		runner.yaw=0.0
		integrity=100
		inventory.pulse_cells=INVENTORY.MAX_CELLS if mission.phase==MISSION.Phase.COMPLETE else 3

func step_door(door: AnimatableBody3D, dt: float, was_open: bool) -> bool:
	var offset: Vector3=runner.global_position-door.global_position
	var open_now:=absf(offset.x)<1.95 and absf(offset.z)<(3.2 if was_open else 2.85)
	if open_now!=was_open: audio.play_at(&"door",door.global_position+Vector3.UP)
	door.position.y=move_toward(door.position.y,2.95 if open_now else 0.0,dt*4.5)
	return open_now

func _physics_process(dt: float) -> void:
	entrance_open=step_door(bulkhead,dt,entrance_open)
	exit_open=step_door(service_door,dt,exit_open)
	if not capture_mode and not hud.panel.visible:
		guard.step(dt,runner.global_position+Vector3.UP)
		if pulse_pending: fire()
		if interaction_pending: interact()
		if runner.position.y< -6.0:
			runner.position=SPAWN
			runner.velocity=Vector3.ZERO
	pulse_pending=false
	interaction_pending=false
	hud_elapsed-=dt
	if hud_elapsed<=0:
		hud_elapsed=.1
		hud.objective.text=mission.objective()
		var warning_text: String="  /  WATCHER CHARGING" if guard.state==2 else ""
		hud.status.text="INTEGRITY %d   /   PULSE %d   /   %d FPS%s" % [integrity,inventory.pulse_cells,Engine.get_frames_per_second(),warning_text]
		var text_now:=mission.prompt(runner.global_position+Vector3.UP*.6)
		if text_now.is_empty() and inventory.pulse_cells==0 and runner.global_position.distance_to(MISSION.OUTSIDE)<1.75:
			text_now="Recharge pulse cells"
		hud.prompt.text=("[E]  " if not OS.has_feature("mobile") else "USE  ")+text_now if not text_now.is_empty() else ""
	if smoke: test_route()

func move_toward_point(goal: Vector2, sprint := false) -> bool:
	var offset:=goal-Vector2(runner.position.x,runner.position.z)
	runner.sprint=sprint
	runner.walk_only=step_index==1
	runner.command=offset.normalized().rotated(runner.yaw) if offset.length()>.28 else Vector2.ZERO
	return offset.length()<=.30

func test_route() -> void:
	elapsed+=1
	var playing: StringName=runner.animator.current_animation
	route_run=route_run or playing==&"run"
	route_walk=route_walk or playing==&"walk"
	route_jump=route_jump or (runner.position.y>.37 and not runner.is_on_floor() and playing==&"stance/airborne")
	route_crouch=route_crouch or (runner.crouching and runner.capsule.height<1.3)
	route_camera=route_camera or (runner.view.current and runner.boom.get_hit_length() <= runner.boom.spring_length+.01)
	match step_index:
		0:
			if elapsed==12: runner.request_jump()
			if move_toward_point(Vector2(0,-7.7),true):
				interact()
				if mission.phase==MISSION.Phase.CACHE_SEARCH: step_index+=1
		1:
			if move_toward_point(Vector2(0,-11.2)): step_index+=1
		2:
			runner.touch_crouch=true
			if move_toward_point(Vector2(-2.60,-12.32)):
				interact()
				if mission.phase==MISSION.Phase.DISRUPT: step_index+=1
		3:
			runner.touch_crouch=false
			if move_toward_point(Vector2(0,-12.35)): step_index+=1
		4:
			if move_toward_point(Vector2(0,-16.4)): step_index+=1
		5:
			if move_toward_point(Vector2(0,-8.55)): step_index+=1
		6:
			if move_toward_point(Vector2(0,-1.7)): step_index+=1
		7:
			if guard.state==2: route_attack=true
			if route_attack and integrity<100 and fire(): step_index+=1
		8:
			if move_toward_point(Vector2(0,4.6),true):
				interact()
				if mission.phase==MISSION.Phase.COMPLETE: step_index+=1
		9:
			if benchmark and elapsed<1800: return
			var save_ok:=verify_save()
			var valid: bool=save_ok and audio.events_sent>=8 and route_walk and route_run and route_jump and route_crouch and route_camera and route_attack and inventory.pulse_cells==4 and runner.suit.find_children("*","Skeleton3D",true,false).size()==1 and audio.streams.size()==7 and runner.finish_ready
			print("PHASE1_SMOKE completed=",valid," ticks=",elapsed," exits=2 walk=",route_walk," run=",route_run," jump=",route_jump," crouch=",route_crouch," camera=",route_camera," attack=",route_attack," audio=",audio.streams.size()," cues=",audio.events_sent," save=",save_ok," pbr=",runner.finish_ready," reward=",inventory.pulse_cells)
			get_tree().quit(0 if valid else 4)
	if elapsed>=1650 and step_index<9:
		push_error("Phase 1 route stalled at step %d, pos %s, mission %d, guard %s" % [step_index,runner.position,mission.phase,guard.global_position])
		get_tree().quit(6)

func capture_review() -> void:
	if DisplayServer.get_name()=="headless":
		get_tree().quit(5)
		return
	for index in range(30): await RenderingServer.frame_post_draw
	var outside:=get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://relay-exchange-street.png"))
	runner.position=Vector3(.12,.05,-8.7)
	runner.yaw=PI
	for index in range(32): await RenderingServer.frame_post_draw
	var inside:=get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://relay-exchange-lobby.png"))
	print("CAPTURE outside=",outside," inside=",inside)
	get_tree().quit(0 if outside==OK and inside==OK else 5)
