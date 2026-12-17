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
const CITY=preload("res://world/city_layout.gd")
const STREAM=preload("res://world/district_stream.gd")
const CITY_PROGRESS=preload("res://world/district_progress.gd")
const WEATHER=preload("res://world/city_weather.gd")
const DISTRICT=preload("res://environments/district_perimeter.gd")
const MODELS=preload("res://weapons/weapon_models.gd")
const ARMORY_BENCH:=Vector3(-2.1,.76,5.72)
const PRACTICE_SPAWN:=Vector3(0,.05,7.4)
const SPAWN=Vector3(0,.05,6.1)

var armory:Node3D
var sentinel:Node3D
var blackout:=BLACKOUT.new()
var aiming_toggle:=false
var shooting:=false
var pulse_cooldown:=0.
var combat_smoke:=false
var streamer:Node3D
var weather:Node3D
var city_progress:=CITY_PROGRESS.new()
var zone:=&"relay"
var city_smoke:=false
var city_step:=0
var city_frames:=0
var city_peak_active:=0
var city_camera:=false
var city_lowest_y:=0.
var city_patrol_origin:=Vector3.ZERO
var city_patrol_progress:=false
var city_detour:=false
var city_hit:=false
var practice:=false
var practice_smoke:=false
var district_smoke:=false
var save_enabled:=true
var found_dispatch:=false
var found_supply:=false
var checkpoint_reached:=false
var district_stage:=0
var district_ticks:=0
var recovery_verified:=false
var recovery_count:=0
var pickup:Node3D
var supply_gate:AnimatableBody3D
var bench_stats:=false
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
var capture_city:=false
var hud_elapsed := 0.0

func _ready() -> void:
	INPUT.install()
	var args:=OS.get_cmdline_user_args()
	combat_smoke="--combat-smoke" in args
	district_smoke="--district-smoke" in args
	city_smoke="--city-smoke" in args
	practice_smoke="--practice-smoke" in args
	practice="--practice" in args or practice_smoke
	smoke="--smoke" in args or "--benchmark" in args or combat_smoke or district_smoke or practice_smoke or city_smoke
	benchmark="--benchmark" in args
	capture_city="--city-review" in args
	capture_mode="--review-capture" in args or capture_city
	save_enabled=not (smoke or capture_mode or practice)
	config=save.read() if save_enabled else ConfigFile.new()
	choices={
		&"Music":float(config.get_value("Audio","Music",.55)),
		&"Ambience":float(config.get_value("Audio","Ambience",.58)),
		&"Effects":float(config.get_value("Audio","Effects",.74)),
		&"Sensitivity":float(config.get_value("Player","Sensitivity",1.0)),
		&"Quality":int(config.get_value("Player","Quality",1)),
	}
	build_exchange()
	supply_gate=DISTRICT.build(self)
	city_progress.load_progress(config)
	streamer=STREAM.new()
	add_child(streamer)
	streamer.install(self)
	if "--threaded-city" in args: streamer.use_threads=true
	weather=WEATHER.new()
	add_child(weather)
	weather.bind(environment,sun,materials.road)
	weather.mode=clampi(int(config.get_value("Player","Weather",0)),0,2)
	build_armory_displays()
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
	runner.position=PRACTICE_SPAWN if practice else CITY_PROGRESS.CHECKPOINTS[city_progress.checkpoint] if config.has_section("City") or bool(config.get_value("Exploration","UplinkCheckpoint",false)) else SPAWN
	if not practice: streamer.ready_at(city_progress.checkpoint,runner.position)
	runner.automated=smoke or capture_mode
	runner.sensitivity=clampf(choices[&"Sensitivity"],.25,2.25)
	runner.hud_touch=hud
	add_child(runner)
	runner.footstep.connect(func(): audio.play_at(&"metal_step" if is_interior(runner.position) else &"footstep",runner.global_position))
	runner.landed.connect(func(): audio.play_at(&"footstep",runner.global_position))
	guard=WATCHER.new()
	guard.position=Vector3(2.65,1.34,-.65)
	add_child(guard)
	guard.warning.connect(func(): audio.play_at(&"warning",guard.global_position))
	guard.attack.connect(hit_player)
	if practice:
		guard.hide()
		guard.process_mode=Node.PROCESS_MODE_DISABLED
	armory=ARMORY.new()
	add_child(armory)
	armory.attach(runner.weapon_socket)
	armory.emptied.connect(func(): hud.flash("Cell empty · recharging" if armory.reserve[armory.slot]>0 else "Cell and reserve empty · refill at the safehouse"))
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
	found_dispatch=bool(config.get_value("Exploration","RoofDispatch",false))
	found_supply=bool(config.get_value("Exploration","SupplyRecovered",false))
	checkpoint_reached=bool(config.get_value("Exploration","UplinkCheckpoint",false))
	if blackout.phase>=BLACKOUT.Phase.SENTINEL:
		unlock_armory(int(config.get_value("Progress","EquippedWeapon",0)))
	pickup.visible=not practice and blackout.phase==BLACKOUT.Phase.ARMORY
	if practice:
		unlock_armory()
		armory.practice_refill()
		spawn_sentinel(true)
		hud.flash("Practice mode · 1–3 select · E at safehouse refills all loads")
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
	if save_enabled: save.write(config)

func request_action(action: StringName) -> void:
	match action:
		&"jump": runner.request_jump()
		&"crouch": runner.touch_crouch=not runner.touch_crouch
		&"pulse": pulse_pending=true
		&"interact": interaction_pending=true
		&"settings": toggle_settings()
		&"aim": aiming_toggle=not aiming_toggle
		&"shoot": shooting=true
		&"reload": reload_weapon()
		&"swap": choose_weapon((armory.slot+1)%3)
		&"fullscreen": toggle_fullscreen()
		&"map": toggle_city_map()
		&"weather": cycle_weather()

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
	elif event.is_action_pressed("map"):
		toggle_city_map()
	elif event.is_action_pressed("weather"):
		cycle_weather()
	elif event.is_action_pressed("fullscreen"):
		toggle_fullscreen()
	elif not hud.panel.visible:
		if event.is_action_pressed("reload"): reload_weapon()
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_1: choose_weapon(0)
				KEY_2: choose_weapon(1)
				KEY_3: choose_weapon(2)
		if event.is_action_pressed("interact"): interaction_pending=true
		if event.is_action_pressed("pulse"): pulse_pending=true
		if event.is_action_pressed("fire") and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			if not armory.equipped: hud.flash("Armory locked · follow the mission to collect ECHO-X1")

func toggle_city_map() -> void:
	if not hud.panel.visible: hud.city_map.set_mode(not hud.city_map.large)

func cycle_weather() -> void:
	weather.mode=(weather.mode+1)%3
	config.set_value("Player","Weather",weather.mode)
	if save_enabled: save.write(config)
	hud.flash(String(WEATHER.LABELS[weather.mode]))

func save_city() -> void:
	city_progress.store(config)
	if save_enabled and save.write(config)!=OK: push_warning("Could not write the district save.")

func update_city(dt:float) -> void:
	if practice: return
	streamer.update(runner.position,dt)
	var current:=CITY.area_for(Vector2(runner.position.x,runner.position.z))
	if current!=&"" and current!=zone:
		zone=current
		if city_progress.discover(zone):
			save_city()
			hud.flash(CITY.NAMES[zone]+" discovered")
	var inside:=is_interior(runner.position)
	runner.camera_indoor=inside
	weather.tick(dt,runner.position,lighting_quality,inside)
	audio.set_world(zone,weather.mode,inside,dt)
	for id in streamer.active:
		var section:Node3D=streamer.active[id]
		if id==&"residential" and section.barrier!=null:
			var unlocked:=city_progress.home>=2
			section.barrier.visible=not unlocked
			section.barrier.collision_layer=0 if unlocked else 1
		var mask:=1 if id==&"market" else 2
		if zone!=id or (city_progress.cleared & mask)!=0: continue
		if section.local_guard==null: create_patrol(section,id)
		var robot:Node3D=section.local_guard
		robot.step(dt,runner.global_position+Vector3.UP)
		if robot.defeated:
			city_progress.cleared|=mask
			save_city()

func is_interior(at:Vector3) -> bool:
	if absf(at.x)<3.7 and at.z< -5.1 and at.z> -14.9 and at.y<3.3: return true
	if not streamer.active.has(zone): return false
	if at.y<-.48: return true
	return streamer.active[zone].interior_area.has_point(Vector2(at.x,at.z)) and at.y<5.4

func create_patrol(section:Node3D,id:StringName) -> void:
	var robot:=WATCHER.new()
	var market:=id==&"market"
	robot.ground=market
	robot.route=PackedVector3Array([
		Vector3(7.6,.04,44.),Vector3(7.6,.04,48.),Vector3(9.1,.04,48.),Vector3(9.1,.04,44.)
	] if market else [
		Vector3(-41,1.35,24.2),Vector3(-40.8,1.35,28.9),Vector3(-37.8,1.35,29.0),Vector3(-37.8,1.35,24.)
	])
	robot.pursuit_limits=Rect2(5.7,40,4.25,10.1) if market else Rect2(-43,22.,7.6,8.)
	robot.position=robot.route[0]
	robot.warning.connect(func(): audio.play_at(&"warning",robot.global_position))
	robot.attack.connect(hit_player)
	section.add_child(robot)
	section.local_guard=robot

func interact_city(at:Vector3) -> bool:
	var result:=city_progress.use(zone,at)
	if result==&"": return false
	match result:
		&"checkpoint":
			integrity=100
			hud.flash("Checkpoint recorded")
		&"advance": hud.flash(city_progress.objective(zone))
		&"reward":
			armory.refill()
			integrity=100
			inventory.pulse_cells=INVENTORY.MAX_CELLS if mission.phase==MISSION.Phase.COMPLETE else 3
			hud.flash("Supplies replenished · upgrade part secured (%d)" % city_progress.tech)
	audio.play_at(&"reward",runner.position)
	save_city()
	return true

func toggle_fullscreen() -> void:
	var window:=get_window()
	window.mode=Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func unlock_armory(preferred := 0) -> void:
	# The first rack issues all three training slots. Old saves already past this
	# milestone continue to own them, and an invalid slot falls back to ECHO-X1.
	armory.issue(7,preferred)
	runner.armed=true
	if blackout.phase==BLACKOUT.Phase.SENTINEL and not practice: spawn_sentinel()

func spawn_sentinel(training := false) -> void:
	if sentinel!=null: return
	sentinel=WATCHER.new()
	sentinel.ground=true
	sentinel.protected_hull=not blackout.disabled and not training
	sentinel.position=Vector3(0,.04,.50) if training else Vector3(2.05,.04,1.0)
	add_child(sentinel)
	sentinel.warning.connect(func(): audio.play_at(&"warning",sentinel.global_position))
	if not training: sentinel.attack.connect(hit_player)

func map_goal() -> Vector3:
	if practice: return Vector3.ZERO
	if zone!=&"relay": return city_progress.destinations(zone)
	if mission.phase!=MISSION.Phase.COMPLETE:
		return [MISSION.DESK,MISSION.CACHE,guard.position,MISSION.OUTSIDE][mission.phase]
	return [BLACKOUT.LOCKER,sentinel.position if sentinel!=null else Vector3.ZERO,BLACKOUT.MODULE,BLACKOUT.EXTRACTION,Vector3.ZERO][blackout.phase]

func choose_weapon(index: int) -> bool:
	if not armory.switch_to(index):
		hud.flash("Weapon locked · collect ECHO-X1 during Operation Blackout")
		return false
	config.set_value("Progress","EquippedWeapon",armory.slot)
	if save_enabled: save.write(config)
	return true

func reload_weapon() -> void:
	if not armory.equipped: hud.flash("No weapon equipped")
	elif armory.start_reload(): hud.flash("Recharging "+ARMORY.NAMES[armory.slot])
	elif armory.reload_left<=0.:
		hud.flash("No reserve energy · resupply at the safehouse" if armory.reserve[armory.slot]==0 else "Cell already charged")

func build_armory_displays() -> void:
	var stand: Vector3=BLACKOUT.LOCKER+Vector3(-.05,.24,-.12)
	block(stand-Vector3.UP*.27,Vector3(.80,.40,.42),"steel",true)
	block(stand+Vector3(0.,-.058,.23),Vector3(.72,.026,.04),"cyan")
	pickup=MODELS.create(0)
	add_child(pickup)
	pickup.position=stand+Vector3.UP*.09
	pickup.rotation.y=-PI*.5
	marker("ECHO-X1 / ISSUE RACK",stand+Vector3.UP*.52,Color("#83f4ee"),19)
	for slot in range(3):
		var at:=ARMORY_BENCH+Vector3(-1.32+slot*.75,.36,.20)
		var preview:Node3D=MODELS.create(slot)
		preview.rotation.y=-PI*.5
		add_child(preview)
		preview.position=at
		block(at-Vector3.UP*.26,Vector3(.66,.39,.57),"steel",true)
		marker(ARMORY.NAMES[slot],at+Vector3.UP*.42,ARMORY.COLORS[slot],21)
	marker("ARMORY / E",ARMORY_BENCH+Vector3(-.58,1.03,.19),Color("#a4efdf"),20)

func armory_summary() -> String:
	var stats:=PackedStringArray()
	for slot in range(3):
		stats.append("%d  %s · %d cell · %dm · %d damage%s" % [slot+1,ARMORY.NAMES[slot],ARMORY.CAPACITY[slot],int(ARMORY.RANGE[slot]),ARMORY.DAMAGE[slot]," · disrupts" if slot==2 else ""])
	return "\n".join(stats)

func save_exploration() -> void:
	config.set_value("Exploration","RoofDispatch",found_dispatch)
	config.set_value("Exploration","SupplyRecovered",found_supply)
	config.set_value("Exploration","UplinkCheckpoint",checkpoint_reached)
	if save_enabled: save.write(config)

func interact_district(at: Vector3) -> bool:
	if at.distance_to(ARMORY_BENCH)<1.63:
		bench_stats=not bench_stats
		if practice or armory.equipped:
			armory.practice_refill()
			if practice: inventory.pulse_cells=INVENTORY.MAX_CELLS
			if practice and sentinel.defeated:
				var old:=sentinel
				sentinel=null
				old.process_mode=Node.PROCESS_MODE_DISABLED
				old.queue_free()
				spawn_sentinel(true)
			hud.flash("Safehouse · energy cells replenished")
		else: hud.flash("Training display · campaign weapons are issued during Operation Blackout")
		return true
	if practice: return false
	if at.distance_to(DISTRICT.ROOF_RELAY)<1.27 and not found_dispatch:
		found_dispatch=true
		hud.flash("Night shift log · maintenance cache released in the service alley")
	elif at.distance_to(DISTRICT.SUPPLY_CACHE)<1.35 and found_dispatch and not found_supply:
		found_supply=true
		armory.refill()
		inventory.pulse_cells=INVENTORY.MAX_CELLS if mission.phase==MISSION.Phase.COMPLETE else 3
		hud.flash("Maintenance cache recovered · pulse cells and energy reserves refilled")
	elif at.distance_to(DISTRICT.UPLINK)<1.45 and (not checkpoint_reached or city_progress.checkpoint!=&"relay"):
		checkpoint_reached=true
		city_progress.checkpoint=&"relay"
		save_city()
		hud.flash("Safehouse checkpoint recorded")
	else:
		return false
	save_exploration()
	return true

func district_prompt(at: Vector3) -> String:
	if at.distance_to(ARMORY_BENCH)<1.63: return "Armory previews, loadout stats and resupply"
	if practice: return ""
	if not found_dispatch and at.distance_to(DISTRICT.ROOF_RELAY)<1.27: return "Read the night shift dispatch"
	if found_dispatch and not found_supply and at.distance_to(DISTRICT.SUPPLY_CACHE)<1.35: return "Recover maintenance supplies"
	if (not checkpoint_reached or city_progress.checkpoint!=&"relay") and at.distance_to(DISTRICT.UPLINK)<1.45: return "Activate safehouse checkpoint"
	return ""

func recover_player(message: String) -> void:
	runner.position=PRACTICE_SPAWN if practice else CITY_PROGRESS.CHECKPOINTS[city_progress.checkpoint] if checkpoint_reached or city_progress.checkpoint!=&"relay" else SPAWN
	if not practice: streamer.ready_at(city_progress.checkpoint,runner.position)
	runner.velocity=Vector3.ZERO
	runner.yaw=0.
	runner.command=Vector2.ZERO
	recovery_count+=1
	hud.flash(message)

func record_blackout() -> void:
	config.set_value("Progress","Blackout",blackout.phase)
	config.set_value("Progress","SentinelDisrupted",blackout.disabled)
	if save_enabled and save.write(config)!=OK:
		push_warning("Operation Blackout save failed.")

func shoot_at(target:Vector3) -> bool:
	var start:Vector3=runner.global_position+Vector3.UP*(.95 if runner.crouching else 1.23)
	if armory.model!=null:
		var tip:Vector3=armory.model.to_global(MODELS.MUZZLES[armory.slot])
		# Keep the muzzle behind solid cover when the held mesh intersects a wall.
		var muzzle_clear:=PhysicsRayQueryParameters3D.create(start,tip,1)
		if get_world_3d().direct_space_state.intersect_ray(muzzle_clear).is_empty():
			start=tip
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
	if save_enabled:
		var error:=save.write(config)
		if error!=OK: push_warning("Progress save failed: "+error_string(error))

func verify_save() -> bool:
	var path: String=OS.get_temp_dir().path_join("echocity-phase1-"+str(OS.get_process_id())+".cfg")
	var fixture:=ConfigFile.new()
	fixture.set_value("Progress","DeadChannel",mission.phase)
	fixture.set_value("Audio","Effects",.42)
	fixture.set_value("Progress","Blackout",blackout.phase)
	fixture.set_value("Progress","SentinelDisrupted",blackout.disabled)
	fixture.set_value("Progress","EquippedWeapon",armory.slot)
	fixture.set_value("Exploration","RoofDispatch",found_dispatch)
	fixture.set_value("Exploration","SupplyRecovered",found_supply)
	fixture.set_value("Exploration","UplinkCheckpoint",checkpoint_reached)
	if save.write(fixture,path)!=OK: return false
	var result: ConfigFile=save.read(path)
	var write_again: Error=save.write(fixture,path)
	DirAccess.remove_absolute(path)
	if combat_smoke and (int(result.get_value("Progress","Blackout",-1))!=BLACKOUT.Phase.COMPLETE or not result.get_value("Progress","SentinelDisrupted",false)): return false
	return write_again==OK and int(result.get_value("Progress","DeadChannel",-1))==MISSION.Phase.COMPLETE and is_equal_approx(float(result.get_value("Audio","Effects",0.)),.42) and int(result.get_value("Progress","EquippedWeapon",-1))==armory.slot

func interact() -> void:
	var at:Vector3=runner.global_position+Vector3.UP*.60
	if practice:
		interact_district(at)
		return
	if zone!=&"relay":
		interact_city(at)
		return
	if mission.phase==MISSION.Phase.COMPLETE:
		var before:=blackout.phase
		if blackout.use(runner.global_position+Vector3.UP*.60):
			if before==BLACKOUT.Phase.ARMORY:
				unlock_armory()
				pickup.hide()
				runner.pickup_pose=.56
				hud.flash("ECHO-X1 equipped · INFERNO and THUNDER issued · select with 1–3")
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
	if mission.prompt(at).is_empty() and interact_district(at): return
	match mission.use(at):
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
	var receiver:=sentinel if sentinel!=null and not sentinel.defeated and (practice or blackout.phase==BLACKOUT.Phase.SENTINEL) else guard
	if zone!=&"relay" and streamer.active.has(zone):
		receiver=streamer.active[zone].local_guard
	if receiver==null: return false
	if receiver.disrupted>0 or receiver.defeated or (practice and receiver==guard): return false
	var start: Vector3=runner.global_position+Vector3.UP*1.35
	var target: Vector3=receiver.global_position+Vector3.UP*(.84 if receiver.ground else 0.)
	if start.distance_to(target)>PULSE.RANGE or not guard.clear_line(start,target):
		hud.flash("Watcher out of pulse range or behind cover.")
		return false
	if not inventory.spend_pulse(): return false
	receiver.apply_pulse(PULSE.DISRUPTION)
	pulse_cooldown=1.24
	if not practice and receiver==sentinel and not blackout.disabled:
		blackout.disabled=true
		sentinel.protected_hull=false
		record_blackout()
	emitter.flash(start,target)
	audio.play_at(&"pulse",start)
	var before:=mission.phase
	if not practice and zone==&"relay": mission.pulse_confirmed()
	if before!=mission.phase: record_progress()
	return true

func encounter_state() -> int:
	if zone!=&"relay":
		var section:Node3D=streamer.active.get(zone)
		if section!=null and section.local_guard!=null and not section.local_guard.defeated:
			return section.local_guard.state
		return WATCHER.State.PATROL
	var local:int=guard.state if not guard.defeated else WATCHER.State.PATROL
	var blocker:int=sentinel.state if sentinel!=null and not sentinel.defeated else WATCHER.State.PATROL
	return WATCHER.State.CHARGE if WATCHER.State.CHARGE in [local,blocker] else WATCHER.State.PURSUE if WATCHER.State.PURSUE in [local,blocker] else WATCHER.State.PATROL

func hit_player() -> void:
	integrity=maxi(0,integrity-15)
	runner.reaction=.24
	route_attack=true
	hud.flash("Robot strike   /   integrity damaged")
	audio.play_at(&"warning",runner.global_position)
	if integrity==0:
		recover_player("Recovered at the safehouse" if checkpoint_reached else "Recovered at the Exchange entrance")
		integrity=100
		inventory.pulse_cells=INVENTORY.MAX_CELLS if mission.phase==MISSION.Phase.COMPLETE else 3

func step_door(door: AnimatableBody3D, dt: float, was_open: bool) -> bool:
	var offset: Vector3=runner.global_position-door.global_position
	var open_now:=runner.global_position.y<2.20 and absf(offset.x)<1.95 and absf(offset.z)<(3.2 if was_open else 2.85)
	if open_now!=was_open: audio.play_at(&"door",door.global_position+Vector3.UP)
	door.position.y=move_toward(door.position.y,-2.95 if open_now else 0.0,dt*4.5)
	return open_now

func _physics_process(dt: float) -> void:
	entrance_open=step_door(bulkhead,dt,entrance_open)
	exit_open=step_door(service_door,dt,exit_open)
	supply_gate.position.y=move_toward(supply_gate.position.y,2.3 if found_dispatch else 0.,dt*2.65)
	if not capture_mode and not hud.panel.visible:
		update_city(dt)
		if not practice and zone==&"relay": guard.step(dt,runner.global_position+Vector3.UP)
		if sentinel!=null and zone==&"relay":
			sentinel.step(dt,Vector3(0,1.,25.) if practice else runner.global_position+Vector3.UP)
			if sentinel.defeated and blackout.phase==BLACKOUT.Phase.SENTINEL and blackout.disabled:
				blackout.phase=BLACKOUT.Phase.NEXUS
				record_blackout()
				hud.flash("Sentinel offline  /  NEXUS access granted")
		pulse_cooldown=maxf(0.,pulse_cooldown-dt)
		runner.aiming=armory.equipped and (aiming_toggle or (not smoke and Input.is_action_pressed("aim")))
		if armory.equipped and (shooting or (not smoke and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("fire"))):
			shoot_at(aim_target())
		armory.tick(dt)
		audio.set_combat(encounter_state() in [WATCHER.State.PURSUE,WATCHER.State.CHARGE],dt)
		if sentinel!=null and not sentinel.defeated and sentinel.state==1 and Engine.get_physics_frames()%38==0:
			audio.play_at(&"servo",sentinel.global_position)
		runner.weapon_pose=armory.recoil if armory.reload_left<=0. else .9
		runner.reloading=armory.reload_left>0.
		runner.weapon_slot=armory.slot
		if runner.position.z>4.1 and absf(runner.position.x+.8)<2.4 and integrity<100 and Engine.get_physics_frames()%30==0:
			integrity=mini(100,integrity+3)
		if pulse_pending: fire()
		if interaction_pending: interact()
		if not CITY.valid(runner.position): recover_player("District perimeter · returned to checkpoint")
	pulse_pending=false
	shooting=false
	interaction_pending=false
	hud_elapsed-=dt
	if hud_elapsed<=0:
		hud_elapsed=.1
		hud.objective.text=("Combat practice · all weapons unlocked. Resupply and reset the target at the safehouse." if practice else blackout.objective() if mission.phase==MISSION.Phase.COMPLETE else mission.objective())
		var map_overlay:Control=hud.city_map
		map_overlay.player=runner.position
		map_overlay.heading=runner.yaw
		map_overlay.zone=zone
		map_overlay.discovered=city_progress.discovered
		map_overlay.goal=map_goal()
		map_overlay.visible=not hud.panel.visible
		map_overlay.queue_redraw()
		if zone!=&"relay": hud.objective.text=city_progress.objective(zone)
		hud.armory_stats.visible=bench_stats and runner.position.distance_to(ARMORY_BENCH)<2.5 and not hud.panel.visible
		hud.armory_stats.text=armory_summary() if hud.armory_stats.visible else ""
		var detection:=encounter_state()
		var warning_text: String="  /  ROBOT CHARGING" if detection==WATCHER.State.CHARGE else "  /  DETECTED" if detection==WATCHER.State.PURSUE else "  /  CLEAR"
		hud.status.text="INTEGRITY %d   /   PULSE %d   /   %d FPS%s" % [integrity,inventory.pulse_cells,Engine.get_frames_per_second(),warning_text]
		hud.crosshair.visible=armory.equipped and not hud.panel.visible
		hud.crosshair.modulate.a=1. if runner.aiming else .58
		hud.health.value=integrity
		hud.energy.value=float(inventory.pulse_cells)
		hud.weapon.text=("%s   %d / %d%s" % [ARMORY.NAMES[armory.slot],armory.cells[armory.slot],armory.reserve[armory.slot],"   RECHARGING" if armory.reload_left>0 else ""]) if armory.equipped else "SUIT PULSE"
		if pulse_cooldown>0.: hud.weapon.text+="   ·   PULSE %.1fs" % pulse_cooldown
		var at:Vector3=runner.global_position+Vector3.UP*.6
		var text_now:=mission.prompt(at) if not practice else ""
		if mission.phase==MISSION.Phase.COMPLETE:
			text_now=blackout.prompt(runner.global_position+Vector3.UP*.60)
		if text_now.is_empty(): text_now=district_prompt(at)
		if text_now.is_empty() and inventory.pulse_cells==0 and runner.global_position.distance_to(MISSION.OUTSIDE)<1.75:
			text_now="Recharge pulse cells"
		if zone!=&"relay": text_now=city_progress.prompt(zone,at)
		hud.prompt.text=("[E]  " if not OS.has_feature("mobile") else "USE  ")+text_now if not text_now.is_empty() else ""
	if smoke:
		if city_smoke: test_city()
		elif district_smoke: test_district()
		elif practice_smoke: test_practice()
		elif combat_smoke and step_index>=9: test_blackout()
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
			var valid: bool=save_ok and audio.events_sent>=8 and route_walk and route_run and route_jump and route_crouch and route_camera and route_attack and inventory.pulse_cells==4 and runner.suit.find_children("*","Skeleton3D",true,false).size()==1 and audio.streams.has(&"footstep") and audio.streams.has(&"metal_step") and runner.finish_ready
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
				if armory.equipped and not pickup.visible and runner.pickup_pose>0. and mounted_correctly(): step_index=10
		10:
			if move_toward_point(Vector2(0,-2.8)):
				if fire(): step_index=11
		11:
			if sentinel.defeated: step_index=12
			else:
				var target:Vector3=sentinel.global_position+Vector3.UP*.78
				if tutorial_weapon<3:
					if armory.slot!=tutorial_weapon: armory.switch_to(tutorial_weapon)
					if mounted_correctly() and shoot_at(target): tutorial_weapon+=1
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

func test_district() -> void:
	district_ticks+=1
	match district_stage:
		0:
			if district_ticks<8: return
			var inside:Vector3=runner.position
			var space:=get_world_3d().direct_space_state
			var blocked:=0
			for lane in [
				[Vector3(0,1,17),Vector3(0,1,21)],
				[Vector3(0,1,-17),Vector3(0,1,-21)],
				[Vector3(-7,1,9),Vector3(-10,1,9)],
				[Vector3(7.9,1,9),Vector3(10,1,9)],
				[Vector3(14.7,1,-2.5),Vector3(17,1,-2.5)],
				[Vector3(11,1,-1.),Vector3(11,1,1.)],
			]:
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(lane[0],lane[1],1)).is_empty(): blocked+=1
			if blocked!=6 or DISTRICT.outside(inside) or not pickup.visible or choose_weapon(1) or armory.equipped:
				district_failure("perimeter or locked loadout")
				return
			runner.position=Vector3(0,.05,5.58)
			interact()
			runner.position=Vector3(0,-5,26)
			district_stage+=1
		1:
			if not recovery_verified:
				if not checkpoint_reached or recovery_count!=1 or runner.position.distance_to(DISTRICT.UPLINK)>.22:
					district_failure("checkpoint recovery")
					return
				recovery_verified=true
			if move_toward_point(Vector2(0,-17.75),true): district_stage+=1
		2:
			if move_toward_point(Vector2(5.65,-17.73),true): district_stage+=1
		3:
			if move_toward_point(Vector2(5.73,-7.95)):
				if runner.position.y<3.35:
					district_failure("ramp height")
					return
				district_stage+=1
		4:
			if move_toward_point(Vector2(-1.03,-7.95)): district_stage+=1
		5:
			if move_toward_point(Vector2(-1.10,-10.15)):
				interact()
				if found_dispatch: district_stage+=1
		6:
			# The supply gate must clear both the ray and Raven's capsule.
			if supply_gate.position.y<2.29: return
			runner.position=Vector3(11.42,.05,-3.16)
			runner.velocity=Vector3.ZERO
			district_stage+=1
		7:
			if move_toward_point(Vector2(13.48,-3.13)):
				interact()
				var path:=OS.get_temp_dir().path_join("echo2b-district-"+str(OS.get_process_id())+".cfg")
				var stored:ConfigFile
				if save.write(config,path)==OK:
					stored=save.read(path)
					DirAccess.remove_absolute(path)
				var good:=found_supply and stored!=null and bool(stored.get_value("Exploration","RoofDispatch",false)) and bool(stored.get_value("Exploration","SupplyRecovered",false)) and bool(stored.get_value("Exploration","UplinkCheckpoint",false))
				print("PHASE2B_DISTRICT completed=",good," perimeter=6 checkpoint=",recovery_count," roof=",found_dispatch," supply=",found_supply," ticks=",district_ticks)
				get_tree().quit(0 if good else 11)
	if district_ticks>1800: district_failure("route timeout")

func district_failure(message: String) -> void:
	push_error("District: %s at step %d, %s" % [message,district_stage,runner.position])
	get_tree().quit(11)

func mounted_correctly() -> bool:
	var model:Node3D=armory.model
	if model==null or model.get_parent()!=runner.weapon_socket or not model.is_visible_in_tree(): return false
	var attachment:BoneAttachment3D=runner.weapon_socket.get_parent()
	return attachment.bone_idx>=0 and attachment.bone_name=="RightHand" and model.global_position.distance_to(attachment.global_position)<.075 and model.find_children("*","MeshInstance3D",true,false).size()>0

func test_practice() -> void:
	district_ticks+=1
	if district_ticks<20: return
	match district_stage:
		0:
			if not practice or save_enabled or armory.owned!=7 or not mounted_correctly():
				district_failure("practice rig initialization")
				return
			runner.yaw=0.
			runner.pitch=-.14
			aiming_toggle=true
			district_stage+=1
		1:
			if armory.cooldown>0.: return
			if not choose_weapon(tutorial_weapon) or not mounted_correctly():
				district_failure("model switch")
				return
			for slot in armory.displays:
				if armory.displays[slot].visible!=(slot==tutorial_weapon):
					district_failure("inactive model visibility")
					return
			var target:Vector3=sentinel.global_position+Vector3.UP*.80
			runner.view.look_at(target)
			if shoot_at(aim_target()): tutorial_weapon+=1
			if tutorial_weapon==3: district_stage+=1
		2:
			if armory.cooldown>0.: return
			reload_weapon()
			if armory.reload_left>0.: district_stage+=1
		3:
			if armory.reload_left>0.: return
			# The scripted shots ran through production collision and applied damage.
			var on_screen:bool=runner.view.is_position_in_frustum(armory.model.global_position)
			var good:bool=confirmed_hits>=3 and loaded_count==1 and runner.aiming and on_screen and mounted_correctly() and armory.cells[2]==ARMORY.CAPACITY[2] and not config.has_section("Exploration") and blackout.phase==BLACKOUT.Phase.ARMORY
			print("PHASE2B_PRACTICE completed=",good," models=",armory.displays.size()," hits=",confirmed_hits," reloads=",loaded_count," isolated=",not save_enabled)
			get_tree().quit(0 if good else 12)
	if district_ticks>540: district_failure("practice timeout")

func test_city() -> void:
	city_frames+=1
	city_peak_active=maxi(city_peak_active,streamer.active.size())
	city_lowest_y=minf(city_lowest_y,runner.position.y)
	if city_frames>4600:
		fail_city("route timeout")
		return
	match city_step:
		0:
			if move_toward_point(Vector2(0,16.15),true): city_step+=1
		1:
			if move_toward_point(Vector2(3.28,16.75)): city_step+=1
		2:
			if move_toward_point(Vector2(3.15,37.20),true):
				interact()
				if zone==&"market" and city_progress.checkpoint==&"market": city_step+=1
		3:
			if move_toward_point(Vector2(16.0,37.2),true): city_step+=1
		4:
			if move_toward_point(Vector2(16.0,46.61),true):
				interact()
				if city_progress.market==1: city_step+=1
		5:
			if move_toward_point(Vector2(17.4,43.0)):
				interact()
				if city_progress.market==2: city_step+=1
		6:
			if not city_detour:
				city_detour=move_toward_point(Vector2(17.50,40.74))
			elif move_toward_point(Vector2(19.69,40.75)): city_step+=1
		7:
			if move_toward_point(Vector2(19.69,48.31)):
				if runner.position.y<2.30:
					fail_city("depot upper walkway")
					return
				city_step+=1
		8:
			if move_toward_point(Vector2(17.36,48.31)):
				interact()
				if city_progress.market==3: city_step+=1
		9:
			if move_toward_point(Vector2(19.69,48.30)): city_step+=1
		10:
			if move_toward_point(Vector2(19.69,40.75)): city_step+=1
		11:
			if move_toward_point(Vector2(16.0,40.75)): city_step+=1
		12:
			if move_toward_point(Vector2(16.0,52.0),true): city_step+=1
		13:
			if move_toward_point(Vector2(8.4,52.0)):
				var robot:Node3D=streamer.active[&"market"].local_guard
				city_patrol_progress=city_patrol_progress or (robot!=null and robot.global_position.distance_to(robot.origin)>.35)
				if not armory.equipped: unlock_armory()
				if robot!=null:
					shoot_at(robot.global_position+Vector3.UP*.78)
					city_hit=confirmed_hits>0
				if city_patrol_progress and city_hit: city_step+=1
		14:
			if move_toward_point(Vector2(2.2,52.0)): city_step+=1
		15:
			if move_toward_point(Vector2(1.9,32.0),true): city_step+=1
		16:
			if move_toward_point(Vector2(-34.35,32.0),true): city_step+=1
		17:
			if move_toward_point(Vector2(-34.6,14.40),true):
				interact()
				if zone==&"residential" and city_progress.checkpoint==&"residential": city_step+=1
		18:
			if move_toward_point(Vector2(-49.65,15.68),true): city_step+=1
		19:
			if move_toward_point(Vector2(-49.65,24.52),true):
				interact()
				if city_progress.home==1: city_step+=1
		20:
			if move_toward_point(Vector2(-49.65,30.0)): city_step+=1
		21:
			if move_toward_point(Vector2(-43.35,29.96)): city_step+=1
		22:
			if move_toward_point(Vector2(-43.31,15.35),true):
				interact()
				if city_progress.home==2: city_step+=1
		23:
			if move_toward_point(Vector2(-46.59,15.04)): city_step+=1
		24:
			if move_toward_point(Vector2(-46.62,8.72)): city_step+=1
		25:
			if move_toward_point(Vector2(-47.87,8.74)):
				interact()
				if city_progress.home==3: city_step+=1
		26:
			if move_toward_point(Vector2(-46.60,8.74)): city_step+=1
		27:
			if move_toward_point(Vector2(-46.61,15.38)): city_step+=1
		28:
			if move_toward_point(Vector2(-39.48,14.9)):
				city_camera=runner.view.current and runner.boom.get_hit_length()<=runner.boom.spring_length+.02
				runner.position=Vector3(-140,-7,0)
				city_step+=1
		29:
			if recovery_count!=1 or runner.position.distance_to(CITY.HOME_CHECKPOINT)>.20:
				fail_city("district checkpoint")
				return
			var stored:=verify_city_save()
			weather.mode=2
			weather.tick(.8,runner.position,1,false)
			var fog_ok:=environment.fog_density>.035
			var success:bool=fog_ok and city_hit and stored and city_camera and city_patrol_progress and city_progress.tech==2 and city_peak_active==2 and streamer.releases>0 and city_lowest_y< -2.1
			print("PHASE3_CITY completed=",success," ticks=",city_frames," loads=",streamer.loads," releases=",streamer.releases," max_resident=",city_peak_active," build_peak_ms=",streamer.load_peak_ms," resource_ms=",streamer.resource_peak_ms," patrol=",city_patrol_progress," hits=",confirmed_hits," fog=",fog_ok," camera=",city_camera," save=",stored)
			get_tree().quit(0 if success else 13)

func fail_city(message:String) -> void:
	push_error("City %s at step %d, pos %s, market %d, home %d, zone %s" % [message,city_step,runner.position,city_progress.market,city_progress.home,zone])
	get_tree().quit(13)

func verify_city_save() -> bool:
	var path:=OS.get_temp_dir().path_join("echo3-city-"+str(OS.get_process_id())+".cfg")
	city_progress.store(config)
	if save.write(config,path)!=OK: return false
	var restored:=CITY_PROGRESS.new()
	restored.load_progress(save.read(path))
	DirAccess.remove_absolute(path)
	return restored.market==3 and restored.home==3 and restored.discovered==7 and restored.checkpoint==&"residential" and restored.tech==2

func capture_review() -> void:
	if DisplayServer.get_name()=="headless":
		get_tree().quit(5)
		return
	if capture_city:
		var screenshots:={
			&"relay":[Vector3(1.4,.05,9.30),-.15],
			&"market":[Vector3(3.2,.05,29.7),PI+.12],
			&"residential":[Vector3(-34.3,.05,15.8),PI-.70],
		}
		var count:=0
		for id in screenshots:
			var at:Vector3=screenshots[id][0]
			streamer.ready_at(id,at)
			runner.position=at
			runner.yaw=screenshots[id][1]
			runner.pitch=-.12
			zone=id
			for frame in range(35): await RenderingServer.frame_post_draw
			var file:=OS.get_temp_dir().path_join("echo-city-phase3-"+str(id)+".png")
			if get_viewport().get_texture().get_image().save_png(file)==OK: count+=1
		print("CITY_CAPTURE files=",count)
		get_tree().quit(0 if count==3 else 5)
		return
	if practice:
		var folder:=OS.get_temp_dir()
		runner.aiming=true
		runner.yaw=.20
		runner.pitch=-.16
		var captured:=0
		for slot in range(3):
			armory.switch_to(slot)
			for frame in range(24): await RenderingServer.frame_post_draw
			var file:=folder.path_join("echo-city-phase2b-"+str(slot+1)+".png")
			if get_viewport().get_texture().get_image().save_png(file)==OK: captured+=1
		print("WEAPON_CAPTURE files=",captured," folder=",folder)
		get_tree().quit(0 if captured==3 else 5)
		return
	for index in range(30): await RenderingServer.frame_post_draw
	var outside:=get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://relay-exchange-street.png"))
	runner.position=Vector3(.12,.05,-8.7)
	runner.yaw=PI
	for index in range(32): await RenderingServer.frame_post_draw
	var inside:=get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://relay-exchange-lobby.png"))
	print("CAPTURE outside=",outside," inside=",inside)
	get_tree().quit(0 if outside==OK and inside==OK else 5)
