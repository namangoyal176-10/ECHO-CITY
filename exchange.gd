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
const ARMORY=preload("res://weapons/energy_armory.gd")
const BLACKOUT=preload("res://missions/operation_blackout.gd")
const SPAWN=Vector3(0,.05,6.1)

var armory:Node3D
var sentinel:Node3D
var blackout:=BLACKOUT.new()
var aiming_toggle:=false
var shooting:=false
var pulse_cooldown:=0.
var combat_smoke:=false
var combat_finish:=false
var confirmed_hits:=0
var tutorial_weapon:=0
var loaded_count:=0
var operation_ticks:=0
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
	combat_smoke="--combat-smoke" in args
	smoke="--smoke" in args or "--benchmark" in args or combat_smoke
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
	armory=ARMORY.new()
	add_child(armory)
	armory.attach(runner.weapon_socket)
	armory.shot.connect(func(slot): audio.play_at([&"shot_echo",&"shot_plasma",&"shot_thunder"][slot],runner.global_position))
	armory.confirmed.connect(func():
		confirmed_hits+=1
		hud.flash("Energy hit"))
	armory.loaded.connect(func():
		loaded_count+=1
		audio.play_at(&"reload",runner.global_position))
	emitter=EMITTER.new()
	emitter.material_override=materials.cyan
	add_child(emitter)
	restore_progress(config)
	blackout.phase=clampi(int(config.get_value("Progress","Blackout",0)),0,BLACKOUT.Phase.COMPLETE) as BLACKOUT.Phase
	blackout.disabled=bool(config.get_value("Progress","SentinelDisrupted",false))
	if blackout.phase>=BLACKOUT.Phase.SENTINEL: unlock_armory()
	if blackout.phase==BLACKOUT.Phase.COMPLETE: armory.refill()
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
		&"aim": aiming_toggle=not aiming_toggle
		&"shoot": shooting=true
		&"reload": armory.start_reload()
		&"swap": armory.switch_to((armory.slot+1)%3)
		&"fullscreen": toggle_fullscreen()

func toggle_settings() -> void:
	hud.panel.visible=not hud.panel.visible
	if hud.touch_row!=null: hud.touch_row.visible=not hud.panel.visible
	runner.automated=hud.panel.visible
	runner.set_physics_process(not hud.panel.visible)
	aiming_toggle=false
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
	elif event.is_action_pressed("fullscreen"):
		toggle_fullscreen()
	elif not hud.panel.visible:
		if event.is_action_pressed("reload"): armory.start_reload()
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_1: armory.switch_to(0)
				KEY_2: armory.switch_to(1)
				KEY_3: armory.switch_to(2)
		if event.is_action_pressed("interact"): interaction_pending=true
		if event.is_action_pressed("pulse"): pulse_pending=true

func toggle_fullscreen() -> void:
	var window:=get_window()
	window.mode=Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func unlock_armory() -> void:
	armory.equipped=true
	runner.armed=true
	armory.present()
	if blackout.phase==BLACKOUT.Phase.SENTINEL and sentinel==null:
		sentinel=WATCHER.new()
		sentinel.ground=true
		sentinel.protected_hull=not blackout.disabled
		sentinel.position=Vector3(2.05,.04,1.0)
		add_child(sentinel)
		sentinel.warning.connect(func(): audio.play_at(&"warning",sentinel.global_position))
		sentinel.attack.connect(hit_player)

func record_blackout() -> void:
	config.set_value("Progress","Blackout",blackout.phase)
	config.set_value("Progress","SentinelDisrupted",blackout.disabled)
	if not smoke and not capture_mode and save.write(config)!=OK:
		push_warning("Operation Blackout save failed.")

func shoot_at(target:Vector3) -> bool:
	var start:Vector3=runner.global_position+Vector3.UP*1.45
	return armory.launch(start,start.direction_to(target))

func aim_target() -> Vector3:
	var camera:Camera3D=runner.view
	var middle:=get_viewport().get_visible_rect().size*.5
	var start:=camera.project_ray_origin(middle)
	var end:=start+camera.project_ray_normal(middle)*38.
	var query:=PhysicsRayQueryParameters3D.create(start,end,5)
	query.collide_with_areas=true
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	return end if hit.is_empty() else hit.position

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
	fixture.set_value("Progress","Blackout",blackout.phase)
	fixture.set_value("Progress","SentinelDisrupted",blackout.disabled)
	if save.write(fixture,path)!=OK: return false
	var result: ConfigFile=save.read(path)
	var write_again: Error=save.write(fixture,path)
	DirAccess.remove_absolute(path)
	if combat_smoke and (int(result.get_value("Progress","Blackout",-1))!=BLACKOUT.Phase.COMPLETE or not result.get_value("Progress","SentinelDisrupted",false)): return false
	return write_again==OK and int(result.get_value("Progress","DeadChannel",-1))==MISSION.Phase.COMPLETE and is_equal_approx(float(result.get_value("Audio","Effects",0.)),.42)

func interact() -> void:
	if mission.phase==MISSION.Phase.COMPLETE:
		var before:=blackout.phase
		if blackout.use(runner.global_position+Vector3.UP*.60):
			if before==BLACKOUT.Phase.ARMORY:
				unlock_armory()
				hud.flash("Armory online  ·  1–3 select  /  Right mouse aim  /  Left mouse fire  /  R reload")
			elif before==BLACKOUT.Phase.NEXUS: hud.flash("NEXUS recovered. Follow the rear service lights.")
			else:
				armory.refill()
				inventory.reward()
				hud.flash("BLACKOUT COMPLETE  /  ARSENAL RESERVES UPGRADED")
			record_blackout()
			audio.play_at(&"reward",runner.global_position)
			return
		if blackout.phase==BLACKOUT.Phase.COMPLETE and runner.global_position.distance_to(MISSION.OUTSIDE)<1.85:
			armory.refill()
			inventory.reward()
			hud.flash("Safe uplink  /  energy supplies replenished")
			return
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
			hud.flash("UPLINK RESTORED  /  NEXUS orders traced to Relay Exchange. Check the armory.")
			audio.play_at(&"reward",runner.global_position)

func fire() -> bool:
	if pulse_cooldown>0. or inventory.pulse_cells<=0: return false
	var receiver:=sentinel if sentinel!=null and not sentinel.defeated and blackout.phase==BLACKOUT.Phase.SENTINEL else guard
	if receiver.disrupted>0 or receiver.defeated: return false
	var start: Vector3=runner.global_position+Vector3.UP*1.35
	var target: Vector3=receiver.global_position+Vector3.UP*(.84 if receiver.ground else 0.)
	if start.distance_to(target)>PULSE.RANGE or not guard.clear_line(start,target):
		hud.flash("Watcher out of pulse range or behind cover.")
		return false
	if not inventory.spend_pulse(): return false
	receiver.apply_pulse(PULSE.DISRUPTION)
	pulse_cooldown=1.24
	if receiver==sentinel and not blackout.disabled:
		blackout.disabled=true
		sentinel.protected_hull=false
		record_blackout()
	emitter.flash(start,target)
	audio.play_at(&"pulse",start)
	var before:=mission.phase
	mission.pulse_confirmed()
	if before!=mission.phase: record_progress()
	return true

func hit_player() -> void:
	integrity=maxi(0,integrity-15)
	runner.reaction=.24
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
		if sentinel!=null:
			sentinel.step(dt,runner.global_position+Vector3.UP)
			if sentinel.defeated and blackout.phase==BLACKOUT.Phase.SENTINEL and blackout.disabled:
				blackout.phase=BLACKOUT.Phase.NEXUS
				record_blackout()
				hud.flash("Sentinel offline  /  NEXUS access granted")
		pulse_cooldown=maxf(0.,pulse_cooldown-dt)
		runner.aiming=armory.equipped and (aiming_toggle or (not smoke and Input.is_action_pressed("aim")))
		if armory.equipped and (shooting or (runner.aiming and not smoke and Input.is_action_pressed("fire"))):
			shoot_at(aim_target())
		armory.tick(dt)
		audio.set_combat(guard.state in [1,2] or (sentinel!=null and not sentinel.defeated and sentinel.state in [1,2]),dt)
		if sentinel!=null and not sentinel.defeated and sentinel.state==1 and Engine.get_physics_frames()%38==0:
			audio.play_at(&"servo",sentinel.global_position)
		runner.weapon_pose=armory.recoil if armory.reload_left<=0. else .9
		runner.reloading=armory.reload_left>0.
		if runner.position.z>4.1 and absf(runner.position.x+.8)<2.4 and integrity<100 and Engine.get_physics_frames()%30==0:
			integrity=mini(100,integrity+3)
		if pulse_pending: fire()
		if interaction_pending: interact()
		if runner.position.y< -6.0:
			runner.position=SPAWN
			runner.velocity=Vector3.ZERO
	pulse_pending=false
	shooting=false
	interaction_pending=false
	hud_elapsed-=dt
	if hud_elapsed<=0:
		hud_elapsed=.1
		hud.objective.text=blackout.objective() if mission.phase==MISSION.Phase.COMPLETE else mission.objective()
		var warning_text: String="  /  ROBOT CHARGING" if guard.state==2 or (sentinel!=null and sentinel.state==2) else "  /  DETECTED" if guard.state==1 or (sentinel!=null and sentinel.state==1) else "  /  CLEAR"
		hud.status.text="INTEGRITY %d   /   PULSE %d   /   %d FPS%s" % [integrity,inventory.pulse_cells,Engine.get_frames_per_second(),warning_text]
		hud.crosshair.visible=runner.aiming
		hud.health.value=integrity
		hud.energy.value=float(inventory.pulse_cells)
		hud.weapon.text=("%s   %d / %d%s" % [ARMORY.NAMES[armory.slot],armory.cells[armory.slot],armory.reserve[armory.slot],"   RECHARGING" if armory.reload_left>0 else ""]) if armory.equipped else "SUIT PULSE"
		if pulse_cooldown>0.: hud.weapon.text+="   ·   PULSE %.1fs" % pulse_cooldown
		var text_now:=mission.prompt(runner.global_position+Vector3.UP*.6)
		if mission.phase==MISSION.Phase.COMPLETE:
			text_now=blackout.prompt(runner.global_position+Vector3.UP*.60)
		if text_now.is_empty() and inventory.pulse_cells==0 and runner.global_position.distance_to(MISSION.OUTSIDE)<1.75:
			text_now="Recharge pulse cells"
		hud.prompt.text=("[E]  " if not OS.has_feature("mobile") else "USE  ")+text_now if not text_now.is_empty() else ""
	if smoke:
		if combat_smoke and step_index>=9: test_blackout()
		else: test_route()

func move_toward_point(goal: Vector2, sprint := false) -> bool:
	var offset:=goal-Vector2(runner.position.x,runner.position.z)
	runner.sprint=sprint
	runner.walk_only=step_index==1
	runner.command=offset.normalized().rotated(runner.yaw) if offset.length()>.28 else Vector2.ZERO
	return offset.length()<=.30

func test_route() -> void:
	elapsed+=1
	var playing: StringName=runner.animator.current_animation
	route_run=route_run or playing in [&"run",&"stance/sprint"]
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
			var valid: bool=save_ok and audio.events_sent>=8 and route_walk and route_run and route_jump and route_crouch and route_camera and route_attack and inventory.pulse_cells==4 and runner.suit.find_children("*","Skeleton3D",true,false).size()==1 and audio.streams.size()==13 and runner.finish_ready
			print("PHASE1_SMOKE completed=",valid," ticks=",elapsed," exits=2 walk=",route_walk," run=",route_run," jump=",route_jump," crouch=",route_crouch," camera=",route_camera," attack=",route_attack," audio=",audio.streams.size()," cues=",audio.events_sent," save=",save_ok," pbr=",runner.finish_ready," reward=",inventory.pulse_cells)
			get_tree().quit(0 if valid else 4)
	if elapsed>=1650 and step_index<9:
		push_error("Phase 1 route stalled at step %d, pos %s, mission %d, guard %s" % [step_index,runner.position,mission.phase,guard.global_position])
		get_tree().quit(6)

func test_blackout() -> void:
	operation_ticks+=1
	match step_index:
		9:
			if move_toward_point(Vector2(0,-8.3),true):
				interact()
				if armory.equipped: step_index=10
		10:
			if move_toward_point(Vector2(0,-2.8)):
				if fire(): step_index=11
		11:
			if sentinel.defeated: step_index=12
			else:
				var target:Vector3=sentinel.global_position+Vector3.UP*.78
				if tutorial_weapon<3:
					if armory.slot!=tutorial_weapon: armory.switch_to(tutorial_weapon)
					if armory.model!=null and shoot_at(target): tutorial_weapon+=1
				else:
					if loaded_count<1: armory.start_reload()
					elif armory.slot!=0: armory.switch_to(0)
					else: shoot_at(target)
		12:
			if move_toward_point(Vector2(0,-11.4)): step_index=13
		13:
			if move_toward_point(Vector2(1.78,-12.57)):
				interact()
				if blackout.phase==BLACKOUT.Phase.ESCAPE: step_index=14
		14:
			if move_toward_point(Vector2(0,-13.4)): step_index=15
		15:
			if move_toward_point(Vector2(0,-17.52)):
				interact()
				if blackout.phase==BLACKOUT.Phase.COMPLETE:
					var good:bool=tutorial_weapon==3 and loaded_count>0 and confirmed_hits>2 and blackout.disabled and armory.reserve[0]==36 and verify_save()
					print("PHASE2_SMOKE completed=",good," weapons=",tutorial_weapon," hits=",confirmed_hits," reloads=",loaded_count," ticks=",operation_ticks," rear_exit=true")
					get_tree().quit(0 if good else 9)
	if operation_ticks>2000:
		push_error("Blackout stalled at step %d, player %s, hits %d" % [step_index,runner.position,confirmed_hits])
		get_tree().quit(9)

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
