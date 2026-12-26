extends "res://environments/relay_exchange.gd"

signal mission_finished(id: int, replay: bool)
signal quick_finished(summary:Dictionary)
signal quick_restart(elite:bool, combat_difficulty:int)
signal menu_requested
signal roam_requested

const DIFFICULTY=preload("res://enemies/combat_difficulty.gd")
const ENEMY_BOLTS=preload("res://weapons/hostile_energy.gd")
const GUARDIAN=preload("res://enemies/guardian.gd")
const PRACTICE_ABILITIES=preload("res://campaign/chapter_one.gd")
const TRIALS := ["Sentinel", "Watcher", "Mixed patrol", "Guardian"]
var difficulty:=1
var enemy_bolts:Node3D
var additional_target:Node3D
var arena_boss:Node3D
var hit_marker_left:=0.

const CAMPAIGN=preload("res://campaign/session.gd")
var launch_options: Dictionary = {}
var campaign
var save_path := "user://phase-one.cfg"
var launch_zone := &""
var free_roam := false
const OPERATIVES=preload("res://characters/operatives.gd")
const AID_POINT=preload("res://world/relay_checkpoint_art.gd")
const QUICK=preload("res://world/quick_battle.gd")
var quick:Node3D
var quick_mode:=false
const ROAD_PATROL=preload("res://world/relay_patrol.gd")
var road_patrol:Node3D
var chapter:Node3D
var chapter_clearance:=0
var scout_xp:=0

const RUNNER=preload("res://characters/raven.gd")
const NAV=preload("res://enemies/patrol_navigation.gd")
const WATCHER=preload("res://enemies/watcher.gd")
const PULSE=preload("res://abilities/pulse_tuning.gd")
const EMITTER=preload("res://weapons/pulse_emitter.gd")
const MISSION=preload("res://missions/dead_channel.gd")
const INVENTORY=preload("res://inventory/field_inventory.gd")
const SAVE=preload("res://save/phase_one_save.gd")
const SOUND=preload("res://audio/soundstage.gd")
const CATALOG=preload("res://campaign/catalog.gd")
const HUD=preload("res://ui/showcase_hud.gd")
const INPUT=preload("res://input/control_bindings.gd")
const ARMORY=preload("res://weapons/energy_armory.gd")
const BLACKOUT=preload("res://missions/operation_blackout.gd")
const FLEET=preload("res://vehicles/fleet.gd")
const WIDE=preload("res://world/expanse_layout.gd")
const WIDE_STREAM=preload("res://world/expanse_stream.gd")
const WIDE_STATE=preload("res://world/expanse_state.gd")
const CITY=preload("res://world/city_layout.gd")
const STREAM=preload("res://world/district_stream.gd")
const CITY_PROGRESS=preload("res://world/district_progress.gd")
const WEATHER=preload("res://world/city_weather.gd")
const SIGNAL_TRACE=preload("res://missions/signal_trace.gd")
const DISTRICT=preload("res://environments/district_perimeter.gd")
const MODELS=preload("res://weapons/weapon_models.gd")
const ARMORY_BENCH:=Vector3(-2.1,.76,5.72)
const PRACTICE_SPAWN:=Vector3(0,.05,7.4)
const SPAWN=Vector3(0,.05,6.1)

const TREE_DETAIL=preload("res://world/expanse_vegetation.gd")
const DIAGNOSTICS=preload("res://mobile/diagnostics.gd")
const MOBILE=preload("res://mobile/profile.gd")
var mobile_session:=false
var diagnostics:=DIAGNOSTICS.new()
var diagnostics_left:=0.
var suspended:=false
var app_foreground:=true
var app_focused:=true
var mobile_dirty:=false
var input_resume_left:=0.
var armory:Node3D
var sentinel:Node3D
var blackout:=BLACKOUT.new()
var aiming_toggle:=false
var shooting:=false
var fire_buffer:=0.
var melee_windup:=0.
var melee_cooldown:=0.
const MELEE_REACH:=1.88
var pulse_cooldown:=0.
var combat_smoke:=false
var streamer:Node3D
var weather:Node3D
var city_progress:=CITY_PROGRESS.new()
var fleet:Node3D
var vehicle_practice:=false
var vehicle_range_smoke:=false
var vehicle_profile:=false
var vehicle_smoke:=false
var vehicle_ticks:=0
var vehicle_step:=0
var vehicle_measure:=0
var vehicle_init_yaw:=0.
var vehicle_suv_speed:=0.
var test_vehicle_obstacles:Node3D
var vehicle_top_speed:=0.
var vehicle_bridge_speed:=0.
var vehicle_floors:=0
var vehicle_transit:=false
var zone:=&"relay"
var wide:Node3D
var wide_state:=WIDE_STATE.new()
var wide_smoke:=false
var wide_frames:=0
var wide_stage:=0
var wide_tunnel_depth:=0.
var wide_tunnel_step:=0
var wide_enemy_saved:=false
var wide_annex_step:=0
var wide_pump_walk:=false
var wide_annex_walk:=false
var wide_crossed:=false
var wide_floor_faults:=0
var wide_room_verified:=false
var wide_checkpoint_verified:=false
var wide_profile:=false
var wide_profile_leg:=0
var west_smoke:=false
var capture_expanse:=false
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
const SURVIVAL=preload("res://world/survival_arena.gd")
var survival:Node3D
const MEMORIES=preload("res://world/echo_memories.gd")
var memories:Node3D
const OPENING=preload("res://campaign/relay_opening.gd")
const CLINIC=preload("res://environments/relay_clinic.gd")
var clinic:Node3D
const FIELDWORK=preload("res://world/district_fieldwork.gd")
var fieldwork:Node3D
var tracked_activity:=&""
const MARKET_TRADE=preload("res://world/market_exchange.gd")
var enemy_practice:=false
var enemy_practice_smoke:=false
var practice_variant:=0
var signal_trace:=SIGNAL_TRACE.new()
var trace_smoke:=false
var trace_step:=0
var trace_frames:=0
var trace_verified:=false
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
var issue_label:Label3D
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
	mobile_session=OS.has_feature("mobile") or bool(launch_options.get("touch_test",false))
	var args:=PackedStringArray() if OS.has_feature("mobile") else OS.get_cmdline_user_args()
	combat_smoke="--combat-smoke" in args
	district_smoke="--district-smoke" in args
	city_smoke="--city-smoke" in args
	vehicle_smoke="--vehicle-smoke" in args
	vehicle_range_smoke="--vehicle-range-smoke" in args
	vehicle_profile="--vehicle-profile" in args
	vehicle_practice=("--vehicle-practice" in args and launch_options.is_empty()) or vehicle_range_smoke
	wide_smoke="--wide-smoke" in args
	west_smoke="--west-link-smoke" in args
	wide_profile="--wide-profile" in args
	trace_smoke="--trace-smoke" in args
	practice_smoke="--practice-smoke" in args
	enemy_practice_smoke="--enemy-practice-smoke" in args
	enemy_practice=("--enemy-practice" in args and launch_options.is_empty()) or enemy_practice_smoke
	var mode := str(launch_options.get("mode",""))
	var survival_mode:=mode=="survival"
	enemy_practice = enemy_practice or mode=="enemy" or survival_mode
	vehicle_practice = vehicle_practice or mode=="vehicle"
	practice=("--practice" in args and launch_options.is_empty()) or practice_smoke or enemy_practice or mode=="combat"
	smoke="--smoke" in args or "--benchmark" in args or combat_smoke or district_smoke or practice_smoke or city_smoke or trace_smoke or enemy_practice_smoke or wide_smoke or west_smoke or vehicle_smoke or vehicle_range_smoke
	benchmark="--benchmark" in args
	capture_city="--city-review" in args
	capture_expanse="--expanse-review" in args
	capture_mode="--review-capture" in args or capture_city or capture_expanse
	var profile_path:=str(launch_options.get("path",SAVE.PATH))
	var operative_profile:=save.read(profile_path)
	quick_mode=mode=="quick"
	free_roam=mode=="free" or quick_mode
	save_path=roaming_path(profile_path) if free_roam else profile_path
	save_enabled=not (smoke or capture_mode or practice or vehicle_practice or quick_mode or launch_options.get("replay",false))
	config=save.read(save_path) if save_enabled or not launch_options.is_empty() else ConfigFile.new()
	if free_roam:
		var source:=save.read(profile_path)
		for section in ["Player","Audio","Mobile"]:
			if not source.has_section(section): continue
			for key in source.get_section_keys(section):
				if not config.has_section_key(section,key): config.set_value(section,key,source.get_value(section,key))
	if mode in ["story","free","quick"]:
		campaign=CAMPAIGN.new()
		campaign.install(self,launch_options)
		chapter=campaign.operation
		chapter_clearance=campaign.state.completed
		if free_roam:
			# Carry suit capacity and the selected cosmetic into Roam without lending its rewards back.
			var profile_state:=CAMPAIGN.PROGRESS.new()
			profile_state.load_from(save.read(profile_path),profile_path==SAVE.PATH)
			chapter_clearance=profile_state.completed
			campaign.state.suit_tier=maxi(campaign.state.suit_tier,profile_state.suit_tier)
			campaign.state.pulse_tier=profile_state.pulse_tier
			campaign.state.calibrated_weapons|=profile_state.calibrated_weapons
			campaign.state.equipped_finish=profile_state.equipped_finish
			campaign.state.equipped_amber=profile_state.equipped_amber
	difficulty=DIFFICULTY.selection(save.read(profile_path) if practice else config)
	if quick_mode: difficulty=clampi(int(launch_options.get("quick_difficulty",difficulty)),0,2)
	integrity=maximum_integrity()
	choices={
		&"Difficulty":difficulty,
		&"DamageNumbers":float(config.get_value("Player","DamageNumbers",0.)),
		&"Music":float(config.get_value("Audio","Music",.55)),
		&"Ambience":float(config.get_value("Audio","Ambience",.58)),
		&"Effects":float(config.get_value("Audio","Effects",.74)),
		&"Sensitivity":float(config.get_value("Player","Sensitivity",1.0)),
		&"Quality":int(config.get_value("Player","Quality",1)),
	}
	if mobile_session: MOBILE.read_into(config,choices)
	build_exchange()
	if not practice and not quick_mode:
		clinic=CLINIC.new()
		add_child(clinic)
		clinic.install(self)
		integrity=maximum_integrity()
	supply_gate=DISTRICT.build(self,practice)
	city_progress.load_progress(config)
	wide_state.restore(config)
	signal_trace.restore(config)
	streamer=STREAM.new()
	add_child(streamer)
	wide=WIDE_STREAM.new()
	add_child(wide)
	if not practice:
		streamer.install(self)
		var crossing:=AID_POINT.new()
		streamer.add_child(crossing)
		crossing.install(self)
		wide.install(self,wide_state)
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
	if mobile_session: hud.enable_mobile(choices)
	hud.settings(choices,not launch_options.is_empty(),campaign!=null and campaign.id==1,enemy_practice,
		practice,not launch_options.is_empty() and (practice or vehicle_practice),survival_mode,quick_mode)
	hud.health.max_value=maximum_integrity()
	hud.action_requested.connect(request_action)
	hud.option_changed.connect(set_option)
	hud.city_map.waypoint_changed.connect(set_waypoint)
	hud.city_map.activity_selected.connect(track_activity)
	tracked_activity=StringName(config.get_value("Exploration","TrackedActivity",""))
	runner=RUNNER.new()
	if campaign!=null:
		var appearance_file:=save.read(profile_path) if free_roam else config
		runner.appearance=RUNNER.FINISH.selection(appearance_file,chapter_clearance)
	runner.position=spawn_position()
	if not practice:
		if launch_zone!=&"": streamer.ready_at(launch_zone,runner.position)
		elif wide_state.checkpoint!=&"": wide.build_hub(wide_state.checkpoint)
		else: streamer.ready_at(city_progress.checkpoint,runner.position)
	var operative_clearance:=int(operative_profile.get_value("Campaign","Completed",0))
	if not smoke and not capture_mode and mode in ["free","quick","combat","enemy","vehicle","survival"]:
		runner.operative=OPERATIVES.selected(operative_profile,operative_clearance)
	runner.model_scene=OPERATIVES.model(operative_profile,runner.operative)
	if free_roam: campaign.state.nova_active=runner.operative==OPERATIVES.NOVA
	if runner.operative==OPERATIVES.NOVA and hud.foot_help!=null:
		hud.foot_help.text=hud.foot_help.text.replace("H CELL","G CLOAK  ·  H CELL")
	scout_xp=int(save.read(roaming_path(profile_path)).get_value("Campaign","NovaXP",0)) if runner.operative==OPERATIVES.NOVA else 0
	runner.scout_outfit=bool(operative_profile.get_value("Operatives","ScoutOutfit",false)) and OPERATIVES.nova_level(scout_xp)>=2
	runner.automated=smoke or capture_mode
	runner.sensitivity=clampf(choices[&"Sensitivity"],.25,2.25)
	runner.hud_touch=hud
	runner.mobile_control=mobile_session
	runner.parkour_enabled=enemy_practice or chapter_clearance>=6 or (campaign!=null and campaign.id>=6)
	runner.slide_enabled=enemy_practice or chapter_clearance>=8 or (campaign!=null and campaign.id>=8)
	if quick_mode: runner.yaw=QUICK.FACING
	add_child(runner)
	fleet=FLEET.new()
	add_child(fleet)
	if not practice and not quick_mode: fleet.install(self,runner,vehicle_practice,smoke or capture_mode)
	if vehicle_practice: hud.flash("Vehicle practice · E boards · drive north to the Floodline bridges")
	runner.footstep.connect(func():
		audio.play_at(&"metal_step" if is_interior(runner.position) else &"footstep",runner.global_position)
		var speed:=Vector2(runner.velocity.x,runner.velocity.z).length()
		if not runner.crouching and speed>3.65: broadcast_noise(runner.position+Vector3.UP*.35,.75 if speed>5.1 else .43))
	runner.landed.connect(func(): audio.play_at(&"footstep",runner.global_position))
	enemy_bolts=ENEMY_BOLTS.new()
	add_child(enemy_bolts)
	enemy_bolts.install(self)
	guard=WATCHER.new()
	guard.position=Vector3(2.65,1.34,-.65)
	guard.pursuit_limits=Rect2(-5.1,-15.3,10.2,19.25 if free_roam else 22.)
	add_child(guard)
	bind_robot(guard)
	NAV.install(self,[Rect2(-2.55,-4.45,1.59,8.39),Rect2(-.96,-4.45,1.92,8.39),
		Rect2(.96,-4.45,1.83,8.39),Rect2(-.96,-15.1,1.92,10.65)])
	if practice or quick_mode or (campaign!=null and campaign.id==1):
		guard.hide()
		guard.process_mode=Node.PROCESS_MODE_DISABLED
		guard.vehicle_contact.collision_layer=0
	armory=ARMORY.new()
	add_child(armory)
	armory.attach(runner.weapon_socket)
	armory.amplified=chapter_clearance>=9
	armory.coating=MODELS.finish(operative_profile,operative_clearance)
	if campaign!=null: armory.calibrated=campaign.state.calibrated_weapons
	armory.reserve_pouch=free_roam and bool(config.get_value("Copperline","Pouch",false))
	armory.emptied.connect(func(): hud.flash("Cell empty · recharging" if armory.reserve[armory.slot]>0 else "Cell and reserve empty · refill at the safehouse"))
	armory.shot.connect(func(slot):
		runner.break_cloak()
		audio.play_at([&"shot_echo",&"shot_plasma",&"shot_thunder"][slot],runner.global_position)
		broadcast_noise(runner.position+Vector3.UP*.92,1.15))
	armory.confirmed.connect(func(target):
		confirmed_hits+=1
		hit_marker_left=.16
		audio.play_at(&"robot_hit",target.global_position)
		if not target.defeated and target==current_boss():
			hud.flash("Guardian · %d integrity" % target.health))
	armory.damage_reported.connect(func(target,amount):
		if choices.get(&"DamageNumbers",0.)>.5:
			var point:Vector3=target.weakpoint() if target==current_boss() else target.eye()
			hud.combat_feedback.number(point+Vector3.UP*.55,amount))
	armory.armored.connect(func(target): hud.flash("Guardian core takes damage only while exposed" if target==current_boss() else target.armor_hint() if target.has_method("armor_hint") else "Armor locked · disrupt with Suit Pulse"))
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
	pickup.visible=not practice and not free_roam and blackout.phase==BLACKOUT.Phase.ARMORY
	issue_label.enabled=pickup.visible
	if quick_mode:
		var can_elite:bool=campaign.state.collected.has(QUICK.KEY)
		quick=QUICK.new()
		add_child(quick)
		quick.install(self,can_elite and launch_options.get("activity",&"")==QUICK.ELITE_KEY)
		tracked_activity=QUICK.KEY
		wide_state.waypoint=Vector2.INF
		unlock_armory(clampi(int(config.get_value("QuickBattle","Loadout",0)),0,2))
		armory.practice_refill()
		inventory.reward()
		zone=&"market"
		hud.city_map.discovered=3
		hud.city_map.battle_view=true
	elif free_roam:
		fieldwork=FIELDWORK.new()
		add_child(fieldwork)
		fieldwork.install(self)
		road_patrol=ROAD_PATROL.new()
		add_child(road_patrol)
		road_patrol.install(self)
		var requested:=StringName(launch_options.get("activity",""))
		if requested!=&"":
			track_activity(requested)
		elif tracked_activity==&"" and not road_patrol.cleared:
			tracked_activity=ROAD_PATROL.KEY
			hud.flash("First contract · follow the Relay road to the Sentinel patrol")
		unlock_armory()
		armory.practice_refill()
		inventory.reward()
	if survival_mode:
		survival=SURVIVAL.new()
		add_child(survival)
		survival.install(self,profile_path)
	if practice:
		unlock_armory()
		armory.practice_refill()
		if survival==null: spawn_sentinel(true)
		if survival==null: hud.flash("Enemy practice · T cycles encounters · F2 resets the range" if enemy_practice else "Practice mode · 1–3 select · E at safehouse refills all loads")
	if blackout.phase==BLACKOUT.Phase.COMPLETE: armory.refill()
	if enemy_practice:
		inventory.pulse_cells=INVENTORY.MAX_CELLS
		chapter=PRACTICE_ABILITIES.new()
		chapter.city=self
		chapter_clearance=10
	if chapter!=null:
		add_child(chapter)
		chapter.setup_suit_fx()
		if campaign!=null and campaign.id>=6:
			chapter.setup()
			unlock_armory(int(config.get_value("Progress","EquippedWeapon",0)))
			inventory.reward()
		if campaign!=null and (free_roam or campaign.id>=2) and not campaign.replay and not quick_mode:
			memories=MEMORIES.new()
			add_child(memories)
			memories.install(self)
		hud.set_advanced(runner.parkour_enabled or free_roam or practice,runner.slide_enabled,chapter_clearance>=8 or (campaign!=null and campaign.id>=9),memories!=null,runner.operative==OPERATIVES.NOVA)
	if mission.phase>=MISSION.Phase.DISRUPT: cache_visual.visible=false
	if campaign!=null and campaign.id>0:
		var briefing_topic:=CATALOG.level(campaign.id)
		hud.start_briefing(campaign.id,briefing_topic.name,briefing_topic.comms)
	if campaign!=null and campaign.id==1:
		hud.flash("VALE / Follow the cyan beacons to the sheltered safehouse.")
		campaign.setup_training()
		if campaign.state.tutorial_checks==0 and DisplayServer.get_name()!="headless" and not runner.automated:
			var shot:=OPENING.new()
			add_child(shot)
			shot.start(runner.view)
	if not runner.automated and DisplayServer.get_name()!="headless" and not OS.has_feature("mobile"):
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if mobile_session:
		hud.mobile_pad.view_drag.connect(mobile_look)
		hud.refresh_mobile(armory.equipped,false)
		apply_mobile()
	if capture_mode: capture_review.call_deferred()

static func roaming_path(profile: String) -> String:
	return profile.get_base_dir().path_join("roam-"+profile.get_file())

func story_active(level: int) -> bool:
	return not free_roam and (campaign==null or campaign.id==level)

func pulse_reserve() -> int:
	return INVENTORY.MAX_CELLS if free_roam or mission.phase==MISSION.Phase.COMPLETE else 3

func write_progress() -> Error:
	return save.write(config,save_path) if save_enabled else OK

func maximum_integrity() -> int:
	var base:int=campaign.state.maximum_integrity() if campaign!=null else 100
	return base+(10 if clinic!=null and clinic.evacuated else 0)

func populate_campaign_district(section: Node3D, id: StringName) -> void:
	if campaign!=null: campaign.decorate(section,id)

func set_option(option: StringName,value: float) -> void:
	if option in MOBILE.CONTROL or option in MOBILE.VIDEO:
		choices[option]=MOBILE.bounded(option,value)
		config.set_value("Mobile",option,choices[option])
		hud.update_touch_settings(choices)
		apply_mobile()
		mobile_dirty=true
		return
	choices[option]=value
	if option==&"DamageNumbers":
		config.set_value("Player",option,value)
	elif option==&"Sensitivity":
		runner.sensitivity=value
	elif option==&"Quality":
		apply_quality(int(value))
		if mobile_session:
			for key in MOBILE.VIDEO:
				if config.has_section_key("Mobile",key): config.erase_section_key("Mobile",key)
			MOBILE.read_into(config,choices)
			apply_mobile()
	elif option==&"Difficulty":
		difficulty=clampi(int(value),0,2)
		if survival!=null: reset_arena()
		for bot in get_tree().get_nodes_in_group(&"city_robot"): bot.configure_difficulty(difficulty)
		var boss:=current_boss()
		if boss!=null: boss.configure_difficulty(difficulty)
	else:
		audio.volume(option,value)
	config.set_value("Player" if option in [&"Sensitivity",&"Quality",&"Difficulty"] else "Audio",option,value)
	if save_enabled: write_progress()

func request_action(action: StringName) -> void:
	if suspended: return
	if action==&"diagnostics":
		diagnostics.enabled=not diagnostics.enabled
		diagnostics_left=0.
		hud.flash("Diagnostics enabled" if diagnostics.enabled else "Diagnostics off")
		if not diagnostics.enabled: hud.show_diagnostics(false,"")
		return
	if action==&"diagnostics_export":
		update_diagnostics()
		if diagnostics.export()==OK:
			if DisplayServer.get_name()!="headless": DisplayServer.clipboard_set(diagnostics.report())
			hud.flash("Diagnostics saved and copied to clipboard" if DisplayServer.get_name()!="headless" else "Diagnostics saved")
		else: hud.flash("Could not write diagnostics")
		return
	if action==&"skip_tutorial":
		if campaign!=null and campaign.id==1: campaign.finish()
		return
	if action==&"restart_quick" and quick!=null:
		quick_restart.emit(quick.elite,difficulty)
		return
	if action==&"menu":
		menu_requested.emit()
		return
	if action==&"free_roam":
		roam_requested.emit()
		return
	if action==&"vehicle_recover":
		if mounted(): fleet.recover()
		return
	if mounted() and action not in [&"settings",&"map",&"interact",&"vehicle_camera"]: return
	match action:
		&"vehicle_camera": fleet.cycle_vehicle_camera()
		&"scan":
			if fieldwork!=null and fieldwork.scan(runner.global_position+Vector3.UP*.6): return
			if memories!=null and memories.scan(runner.global_position+Vector3.UP*.6): return
			if chapter!=null: chapter.scan()
		&"shield":
			if runner.operative==OPERATIVES.NOVA: engage_cloak()
			elif chapter!=null: chapter.shield()
		&"guard_shield": if chapter!=null: chapter.shield()
		&"dodge": runner.dodge_pending=true
		&"jump": runner.request_jump()
		&"crouch": runner.touch_crouch=not runner.touch_crouch
		&"pulse": pulse_pending=true
		&"interact": interaction_pending=true
		&"settings": toggle_settings()
		&"aim": aiming_toggle=not aiming_toggle
		&"shoot": shooting=true
		&"melee": start_melee()
		&"reload": reload_weapon()
		&"swap": choose_weapon((armory.slot+1)%3)
		&"fullscreen": toggle_fullscreen()
		&"map": toggle_city_map()
		&"weather": cycle_weather()
		&"enemy": cycle_practice_robot()
		&"arena_reset": reset_arena()
		&"log": switch_objective()
		&"field_cell": use_field_cell()

func toggle_settings() -> void:
	if hud.city_map.large: toggle_city_map()
	hud.panel.visible=not hud.panel.visible
	cancel_mobile_input()
	if not hud.panel.visible: flush_mobile_settings()
	if hud.panel.visible: audio.update_motor(0.,0.,false)
	hud.set_vehicle_mode(mounted())
	runner.automated=hud.panel.visible or smoke or capture_mode or mounted()
	runner.set_physics_process(not hud.panel.visible and not mounted())
	aiming_toggle=false
	runner.command=Vector2.ZERO
	runner.touch_move=-1
	runner.touch_look=-1
	runner.touch_vector=Vector2.ZERO
	if not OS.has_feature("mobile"):
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if hud.panel.visible else Input.MOUSE_MODE_CAPTURED

func mounted()->bool:
	return is_instance_valid(fleet) and fleet.current!=null

func _input(event:InputEvent)->void:
	if suspended: return
	if mobile_session and hud!=null and not hud.panel.visible and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		if hud.mobile_pad.input_event(event): get_viewport().set_input_as_handled()
		return
	if mounted() and not hud.panel.visible and not hud.city_map.large:
		fleet.ride_input(event,runner.sensitivity)

func _unhandled_input(event: InputEvent) -> void:
	if suspended: return
	if chapter!=null and chapter.paused(): return
	if event.is_action_pressed("settings"):
		toggle_settings()
	elif event.is_action_pressed("pause"):
		if hud.panel.visible: toggle_settings()
		elif hud.city_map.large: toggle_city_map()
		else: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("dodge") and mounted() and not hud.panel.visible and not hud.city_map.large:
		fleet.cycle_vehicle_camera()
	elif event.is_action_pressed("map"):
		toggle_city_map()
	elif event.is_action_pressed("weather"):
		cycle_weather()
	elif event.is_action_pressed("log"):
		switch_objective()
	elif event.is_action_pressed("field_cell"):
		use_field_cell()
	elif event.is_action_pressed("enemy") and enemy_practice:
		cycle_practice_robot()
	elif event.is_action_pressed("fullscreen"):
		toggle_fullscreen()
	elif not hud.panel.visible and not hud.city_map.large:
		if event.is_action_pressed("reload"): reload_weapon()
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_1: choose_weapon(0)
				KEY_2: choose_weapon(1)
				KEY_3: choose_weapon(2)
		if event.is_action_pressed("interact"): interaction_pending=true
		if event.is_action_pressed("pulse"): pulse_pending=true
		if event.is_action_pressed("scan"): request_action(&"scan")
		if event.is_action_pressed("shield"): request_action(&"shield")
		if event.is_action_pressed("guard_shield"): request_action(&"guard_shield")
		if event.is_action_pressed("melee"): request_action(&"melee")
		if event.is_action_pressed("fire") and not mounted():
			if not mouse_ready():
				Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			elif armory.equipped: request_action(&"shoot")
			else: hud.flash("Armory locked · follow the mission to collect ECHO-X1")

func toggle_city_map() -> void:
	if practice or hud.panel.visible: return
	var opened:bool=not hud.city_map.large
	hud.city_map.set_mode(opened)
	cancel_mobile_input()
	if opened and campaign!=null: campaign.note_map()
	if opened: audio.update_motor(0.,0.,false)
	runner.command=Vector2.ZERO
	runner.touch_move=-1
	runner.touch_look=-1
	runner.touch_vector=Vector2.ZERO
	runner.automated=opened or smoke or capture_mode or mounted()
	runner.set_physics_process(not opened and not mounted())
	hud.set_vehicle_mode(mounted())
	if not OS.has_feature("mobile"):
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if opened else Input.MOUSE_MODE_CAPTURED

func set_waypoint(point:Vector2)->void:
	if practice: return
	if point.is_finite() and not CITY.valid(Vector3(point.x,0,point.y)) and not WIDE.valid(Vector3(point.x,0,point.y)):
		hud.flash("Pin must be on land or a bridge")
		return
	wide_state.waypoint=point
	tracked_activity=&""
	config.set_value("Exploration","TrackedActivity","")
	save_wide()
	hud.flash("Waypoint placed" if point.is_finite() else "Waypoint cleared")

func activity_markers() -> Dictionary:
	if quick!=null: return {QUICK.KEY:{"position":quick.objective,"name":quick.heading(),"done":quick.objective==Vector3.ZERO}}
	var markers:Dictionary=fieldwork.objectives() if fieldwork!=null else {}
	if free_roam:
		if road_patrol!=null: markers[ROAD_PATROL.KEY]=road_patrol.marker()
		if clinic!=null:
			markers[&"clinic"]={"position":CLINIC.PATIENT if clinic.routed else CLINIC.FRONT,"name":"Relay Night Clinic","done":clinic.evacuated}
		markers[&"transit_trial"]={"position":MEMORIES.COURSE[0],"name":"Transit Trial","done":campaign.state.collected.has(&"transit_trial")}
		markers[&"copperline"]={"position":MARKET_TRADE.CONSOLE,"name":"Copperline exchange","done":false}
		markers[&"repeater"]={"position":MARKET_TRADE.REPEATER,"name":"Meridian repeater","done":bool(config.get_value("Copperline","Repeater",false))}
		var stock:bool=config.get_value("Copperline","Register",false)
		markers[&"stockyard"]={"position":MARKET_TRADE.EQUIPMENT if stock else MARKET_TRADE.REGISTER,"name":"Guarded stockyard","done":bool(config.get_value("Copperline","Stock",false))}
	if memories!=null:
		for key in MEMORIES.SITES:
			if not memories.found.has(key): continue
			var entry:Dictionary=MEMORIES.SITES[key]
			var done:bool=memories.resolved.has(key)
			markers[StringName("echo_"+str(key))]={"position":entry.at if done else entry.destination,"name":entry.name,"done":done}
	return markers

func track_activity(id:StringName) -> void:
	var markers:=activity_markers()
	if not markers.has(id): return
	tracked_activity=id
	wide_state.waypoint=Vector2.INF
	config.set_value("Exploration","TrackedActivity",str(id))
	save_wide()
	hud.flash("Tracking "+markers[id].name)

func spawn_position()->Vector3:
	if quick_mode:
		launch_zone=&"market"
		return QUICK.SPAWN
	if vehicle_practice: return FLEET.PRACTICE_START
	if practice: return PRACTICE_SPAWN
	if campaign!=null:
		var override: Vector3=campaign.spawn_override()
		if override.is_finite():
			launch_zone=CITY.area_for(Vector2(override.x,override.z))
			return override
	if wide_state.checkpoint!=&"": return WIDE.HUBS[wide_state.checkpoint].checkpoint
	if config.has_section("City") or bool(config.get_value("Exploration","UplinkCheckpoint",false)) or checkpoint_reached or city_progress.checkpoint!=&"relay":
		return CITY_PROGRESS.CHECKPOINTS[city_progress.checkpoint]
	return SPAWN

func save_wide()->void:
	wide_state.record(config)
	if save_enabled and write_progress()!=OK: push_warning("Could not write the district exploration save.")

func interact_wide(at:Vector3)->void:
	var result:=wide_state.use(at)
	if result==&"":
		var cell:StringName=wide.field_near(at)
		if cell==&"": return
		wide_state.fields[cell]=true
		if campaign!=null and campaign.state.collect(cell): campaign.persist()
		result=&"reward"
	var active_hub:=wide_state.hub_at(at)
	match result:
		&"checkpoint":
			integrity=maximum_integrity()
			hud.flash("District checkpoint recorded")
		&"entry":
			var notes:={&"freight":"Dispatch: relief containers never reached the shelter. Reserve room released.",
				&"floodline":"Pump log: crews kept the bridges open through the blackout. Reserve room released.",
				&"glassline":"Annex log: a field team diverted spare power into the shelter buses. Reserve room released."}
			hud.flash(notes[active_hub])
		&"reward":
			armory.refill()
			integrity=maximum_integrity()
			inventory.pulse_cells=pulse_reserve()
			hud.flash("Reserve recovered · integrity, ammunition and suit energy restored")
	audio.play_at(&"reward",at)
	save_wide()

func cycle_weather() -> void:
	weather.mode=(weather.mode+1)%3
	config.set_value("Player","Weather",weather.mode)
	if save_enabled: write_progress()
	hud.flash(String(WEATHER.LABELS[weather.mode]))

func salvage_patrol(id:StringName) -> void:
	if not free_roam or not save_enabled: return
	if campaign.state.collect(StringName("patrol_"+str(id))):
		wide_state.encounters[id]=true
		wide_state.record(config)
		campaign.persist()
		hud.flash("PATROL CLEARED   /   +20 XP   ·   +1 salvage")

func save_city() -> void:
	city_progress.store(config)
	if save_enabled and write_progress()!=OK: push_warning("Could not write the district save.")

func market_services() -> Node3D:
	var market:Node3D=streamer.active.get(&"market")
	return market.services if is_instance_valid(market) else null

func city_combat_enabled() -> bool:
	return not practice and not quick_mode and (campaign==null or campaign.id!=1)

func update_city(dt:float) -> void:
	if practice: return
	var velocity_at:Vector3=fleet.current.velocity if mounted() else runner.velocity
	streamer.update(runner.position,dt,velocity_at.length())
	wide.update(runner.position,dt,velocity_at)
	if wide.visits_dirty:
		wide.visits_dirty=false
		save_wide()
	var point:=Vector2(runner.position.x,runner.position.z)
	var current:=CITY.area_for(point)
	if current==&"": current=WIDE.area_for(point)
	if current!=&"" and current!=zone:
		zone=current
		if not CITY.AREAS.has(zone): hud.flash(WIDE.DISTRICTS[zone])
		elif city_progress.discover(zone):
			save_city()
			hud.flash(CITY.NAMES[zone]+" discovered")
	var inside:bool=is_interior(runner.position) or (clinic!=null and clinic.room(runner.position))
	var market:Node3D=market_services()
	if market!=null:
		if not quick_mode: market.tick(dt)
		inside=inside or (market.SHOP.has_point(point) and runner.position.y<3.1)
	runner.camera_indoor=inside
	weather.tick(dt,runner.position,int(choices[&"EffectsQuality"]) if mobile_session else lighting_quality,inside,not CITY.AREAS.has(zone),zone==&"market")
	audio.set_world(zone,weather.mode,inside,dt)
	for id in streamer.active:
		var section:Node3D=streamer.active[id]
		if id==&"residential" and section.barrier!=null:
			var unlocked:=free_roam or city_progress.home>=2
			section.barrier.visible=not unlocked
			section.barrier.collision_layer=0 if unlocked else 1
		if zone!=id or not city_combat_enabled(): continue
		var mask:=1 if id==&"market" else 2
		if (city_progress.cleared & mask)==0:
			if section.local_guard==null: create_patrol(section,id)
			step_district_robot(section.local_guard,mask,dt)
		if id==&"residential" and runner.position.y>2.9 and (city_progress.cleared & 4)==0:
			if section.roof_guard==null: create_roof_patrol(section)
			step_district_robot(section.roof_guard,4,dt)

func step_district_robot(robot:Node3D,mask:int,dt:float) -> void:
	if mobile_session and not robot.defeated:
		var awake:=robot.global_position.distance_squared_to(runner.global_position)<34.*34.
		robot.animator.active=awake
		if not awake: return
	robot.step(dt,combat_point(),detection_stealth())
	if robot.defeated:
		city_progress.cleared|=mask
		save_city()

func create_roof_patrol(section:Node3D) -> void:
	var drone:=WATCHER.new()
	drone.route=PackedVector3Array([
		Vector3(-47.9,5.22,21.12),Vector3(-46.15,5.38,24.48),
		Vector3(-48.1,5.33,25.2),Vector3(-51.7,5.08,21.12)])
	drone.position=drone.route[0]
	drone.pursuit_limits=Rect2(-54.20,20.00,9.72,8.40)
	section.add_child(drone)
	bind_robot(drone)
	section.roof_guard=drone

func is_interior(at:Vector3) -> bool:
	if chapter!=null and chapter.contains(at): return true
	if not CITY.AREAS.has(zone) and wide.is_inside(at): return true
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
	# These are engagement areas. The smaller waypoint loops remain inside them.
	robot.pursuit_limits=Rect2(.80,38.4,8.95,13.0) if market else Rect2(-48.,17.5,18.4,14.2)
	robot.position=robot.route[0]
	if market: NAV.install(section,[Rect2(2.15,40.2,7.64,10.15)])
	section.add_child(robot)
	bind_robot(robot)
	section.local_guard=robot

func interact_city(at:Vector3) -> bool:
	if campaign!=null and campaign.id>0:
		var checkpoint: Vector3=CITY_PROGRESS.CHECKPOINTS[zone]+Vector3.UP*.60
		if ((zone==&"market" and campaign.id!=4) or (zone==&"residential" and campaign.id!=5)) and at.distance_to(checkpoint)>=1.28:
			return false
	if free_roam and at.distance_to(CITY_PROGRESS.CHECKPOINTS[zone]+Vector3.UP*.60)>=1.28: return false
	var result:=city_progress.use(zone,at)
	if result==&"": return false
	match result:
		&"checkpoint":
			integrity=maximum_integrity()
			wide_state.checkpoint=&""
			save_wide()
			hud.flash("Checkpoint recorded")
		&"advance":
			hud.flash("FUSE LOG / Coolant first, then data, then uplink." if campaign!=null and campaign.puzzle_active() else city_progress.objective(zone))
		&"reward":
			armory.refill()
			integrity=maximum_integrity()
			inventory.pulse_cells=pulse_reserve()
			hud.flash("A voice answers from inside the shelter. Take the reserve cell to Vale." if campaign!=null and campaign.id==5 else "Supplies replenished · upgrade part secured (%d)" % city_progress.tech)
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
	if blackout.phase==BLACKOUT.Phase.SENTINEL and not practice and story_active(3): spawn_sentinel()

func active_robot(robot:Node3D) -> bool:
	if not is_instance_valid(robot) or robot.defeated or not robot.is_inside_tree() or robot.process_mode==Node.PROCESS_MODE_DISABLED: return false
	if survival!=null: return not survival.ended and robot in survival.robots
	if quick!=null: return quick.contains(robot)
	if road_patrol!=null and robot==road_patrol.unit: return true
	var market:=market_services()
	if market!=null and robot==market.sentry: return zone==&"market"
	if fieldwork!=null and robot==fieldwork.stalker: return robot.origin.distance_squared_to(runner.position)<34.*34.
	if clinic!=null and robot==clinic.stalker: return clinic.unit_active()
	if chapter!=null and robot==chapter.hunter: return true
	if practice: return robot==sentinel or robot==additional_target
	if not CITY.AREAS.has(zone): return robot in wide.bots.values()
	if zone==&"relay": return robot==guard or robot==sentinel
	if not streamer.active.has(zone): return false
	var section:Node3D=streamer.active[zone]
	return section.local_guard==robot or section.roof_guard==robot

func bind_robot(robot:Node3D, harmless:=false) -> void:
	robot.configure_difficulty(difficulty)
	robot.warning.connect(func(): audio.play_at(&"warning",robot.global_position))
	robot.motor.connect(func(at): audio.play_at(robot.motor_cue(),at))
	robot.alarm.connect(func(contact):
		audio.play_at(&"robot_alert",robot.global_position)
		for member in get_tree().get_nodes_in_group(&"city_robot"):
			if member!=robot and active_robot(member) and robot.global_position.distance_to(member.global_position)<9.:
				member.share_contact(contact))
	robot.destroyed.connect(func(): audio.play_at(&"robot_offline",robot.global_position))
	if not harmless:
		robot.strike.connect(func(start:Vector3,target:Vector3,damage:int,contact:bool):
			if contact:
				damage_player(damage,start)
				audio.play_at(robot.motor_cue(),start)
			else:
				enemy_bolts.launch(start,target,damage,robot.attack_reach()+1.4)
				audio.play_at(&"robot_fire",start))

func broadcast_noise(at:Vector3,loudness:float) -> void:
	if runner.cloak_left>0.: loudness*=.38
	for member in get_tree().get_nodes_in_group(&"city_robot"):
		if active_robot(member): member.hear(at,loudness)

func spawn_sentinel(training:=false) -> void:
	if sentinel!=null: return
	sentinel=WATCHER.new()
	sentinel.ground=not enemy_practice or practice_variant!=1
	sentinel.patrol_only=training and not enemy_practice
	sentinel.protected_hull=not blackout.disabled and not training
	sentinel.position=Vector3(0,.04 if sentinel.ground else 1.36,.50) if training else Vector3(2.05,.04,1.0)
	if training:
		sentinel.route=PackedVector3Array([sentinel.position,sentinel.position+Vector3(-1.12,0,-1.1),sentinel.position+Vector3(1.17,0,-2.22)])
		if enemy_practice: sentinel.pursuit_limits=Rect2(-4.25,-6.5,8.5,13.35)
	add_child(sentinel)
	bind_robot(sentinel,training and not enemy_practice)

func current_boss() -> Node3D:
	if enemy_practice: return arena_boss
	return chapter.pulse_target() if chapter!=null else null

func cycle_practice_robot() -> void:
	if not enemy_practice or survival!=null: return
	practice_variant=(practice_variant+1)%TRIALS.size()
	reset_arena()
	hud.announce("ENEMY PRACTICE   /   "+TRIALS[practice_variant].to_upper())

func reset_arena() -> void:
	if not enemy_practice: return
	if survival!=null:
		enemy_bolts.clear()
		survival.reset()
	else: respawn_practice_robot()
	integrity=maximum_integrity()
	armory.practice_refill()
	armory.pending.clear()
	armory.cooldown=0.
	armory.reload_left=0.
	inventory.pulse_cells=INVENTORY.MAX_CELLS
	pulse_cooldown=0.
	if chapter!=null:
		chapter.shield_cooldown=0.
		chapter.shield_left=0.
		chapter.echo_cooldown=0.
		chapter.echo_left=0.
	runner.position=PRACTICE_SPAWN
	runner.velocity=Vector3.ZERO
	runner.command=Vector2.ZERO
	runner.traverse_points.clear()

func respawn_practice_robot() -> void:
	enemy_bolts.clear()
	for previous in [sentinel,additional_target,arena_boss]:
		if is_instance_valid(previous):
			remove_child(previous)
			previous.queue_free()
	sentinel=null
	additional_target=null
	arena_boss=null
	if enemy_practice and practice_variant==3:
		arena_boss=GUARDIAN.new()
		arena_boss.position=Vector3(0,.04,-1.48)
		arena_boss.rotation.y=PI
		add_child(arena_boss)
		arena_boss.assemble(self)
		arena_boss.defeated_core.connect(func(): hud.announce("PRACTICE CLEAR   /   GUARDIAN OFFLINE"))
		return
	spawn_sentinel(true)
	if enemy_practice and practice_variant==2:
		additional_target=WATCHER.new()
		additional_target.position=Vector3(2.75,1.35,-2.8)
		additional_target.pursuit_limits=sentinel.pursuit_limits
		add_child(additional_target)
		bind_robot(additional_target)

func save_trace() -> void:
	signal_trace.record(config)
	if save_enabled and write_progress()!=OK: push_warning("Signal Trace progress could not be saved.")

func switch_objective() -> void:
	if practice: return
	signal_trace.tracked=not signal_trace.tracked
	save_trace()
	hud.flash("Tracking Signal Trace" if signal_trace.tracked else "Tracking local mission")

func aid_point_available() -> bool:
	return free_roam and not campaign.state.collected.has(AID_POINT.KEY)

func take_aid_cache(at:Vector3) -> bool:
	if not aid_point_available() or at.distance_to(AID_POINT.CACHE)>1.47: return false
	if not guard.clear_line(at+Vector3.UP*.22,AID_POINT.CACHE+Vector3.UP*.32): return false
	if signal_trace.cells>=2:
		hud.flash("Field cell pouch is full")
		return true
	signal_trace.cells+=1
	signal_trace.record(config)
	if campaign.state.collect(AID_POINT.KEY): campaign.persist()
	audio.play_at(&"reward",AID_POINT.CACHE)
	hud.flash("RELAY AID POINT  /  Field cell · 20 XP · 1 salvage")
	return true

func use_field_cell() -> void:
	if practice or signal_trace.cells<=0: return
	var pulse_max:=pulse_reserve()
	var integrity_max:=maximum_integrity()
	if integrity>=integrity_max and inventory.pulse_cells>=pulse_max:
		hud.flash("Integrity and pulse cells are full")
		return
	signal_trace.cells-=1
	integrity=mini(integrity_max,integrity+45)
	inventory.pulse_cells=mini(pulse_max,inventory.pulse_cells+1)
	save_trace()
	hud.flash("Emergency field cell used")

func tracking_side_objective() -> bool:
	return signal_trace.tracked and signal_trace.goal()!=Vector3.ZERO

func map_goal() -> Vector3:
	if quick!=null: return quick.objective
	if practice: return Vector3.ZERO
	if campaign!=null and campaign.id>0 and not tracking_side_objective(): return campaign.goal()
	if signal_trace.tracked and signal_trace.stage>0 and signal_trace.goal()!=Vector3.ZERO: return signal_trace.goal()
	if clinic!=null and free_roam and zone==&"relay" and not clinic.evacuated: return CLINIC.PATIENT if clinic.routed else CLINIC.FRONT
	if is_instance_valid(fleet) and fleet.route_goal()!=Vector3.ZERO: return fleet.route_goal()
	if free_roam and CITY.AREAS.has(zone): return Vector3.ZERO
	if not CITY.AREAS.has(zone):
		var hub:=wide_state.hub_at(runner.position)
		if hub==&"": return Vector3.ZERO
		var phase:=int(wide_state.hubs.get(hub,0))
		if phase>=2: return Vector3.ZERO
		return WIDE.HUBS[hub].terminal if phase==0 else WIDE.HUBS[hub].reward
	if zone!=&"relay": return city_progress.destinations(zone)
	if mission.phase!=MISSION.Phase.COMPLETE:
		return [MISSION.DESK,MISSION.CACHE,guard.position,MISSION.OUTSIDE][mission.phase]
	return [BLACKOUT.LOCKER,sentinel.position if sentinel!=null else Vector3.ZERO,BLACKOUT.MODULE,BLACKOUT.EXTRACTION,Vector3.ZERO][blackout.phase]

func choose_weapon(index: int) -> bool:
	var previous_slot:int=armory.slot
	if not armory.switch_to(index):
		hud.flash("Weapon locked · collect ECHO-X1 during Operation Blackout")
		return false
	if previous_slot!=index:
		runner.draw_pose=.22
		audio.play_at(&"reload",runner.global_position)
	config.set_value("Progress","EquippedWeapon",armory.slot)
	if save_enabled: write_progress()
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
	issue_label=preload("res://world/art_label.gd").new()
	add_child(issue_label)
	issue_label.configure("ISSUE RACK",stand+Vector3.UP*.58,Color("#83f4ee"),17,0.,5.7)
	for slot in range(3):
		var at:=ARMORY_BENCH+Vector3(-1.32+slot*.75,.36,.20)
		var preview:Node3D=MODELS.create(slot)
		preview.rotation.y=-PI*.5
		add_child(preview)
		preview.position=at
		block(at-Vector3.UP*.26,Vector3(.66,.39,.57),"steel",true)
	marker("ARMORY",ARMORY_BENCH+Vector3(-.58,1.05,.19),Color("#a4efdf"),19,0.,self,true,8.)

func armory_summary() -> String:
	var stats:=PackedStringArray()
	for slot in range(3):
		stats.append("%d  %s · %d cell · %dm · %d damage%s" % [slot+1,ARMORY.NAMES[slot],ARMORY.CAPACITY[slot],int(ARMORY.RANGE[slot]),ARMORY.damage(slot,armory.amplified,armory.calibrated)," · disrupts" if slot==2 else ""])
	return "\n".join(stats)

func save_exploration() -> void:
	config.set_value("Exploration","RoofDispatch",found_dispatch)
	config.set_value("Exploration","SupplyRecovered",found_supply)
	config.set_value("Exploration","UplinkCheckpoint",checkpoint_reached)
	if save_enabled: write_progress()

func interact_district(at: Vector3) -> bool:
	if at.distance_to(ARMORY_BENCH)<1.63:
		bench_stats=not bench_stats
		if practice or armory.equipped:
			armory.practice_refill()
			if practice: inventory.pulse_cells=INVENTORY.MAX_CELLS
			if enemy_practice:
				reset_arena()
				hud.flash("Range reset · integrity, ammunition and pulse restored")
				return true
			if practice and is_instance_valid(sentinel) and sentinel.defeated: respawn_practice_robot()
			hud.flash("Safehouse · energy cells replenished")
		else: hud.flash("Training display · campaign weapons are issued during Operation Blackout")
		return true
	if practice: return false
	if at.distance_to(DISTRICT.ROOF_RELAY)<1.27 and not found_dispatch:
		found_dispatch=true
		hud.flash("Night shift log · maintenance cache released in the service alley")
	elif at.distance_to(DISTRICT.SUPPLY_CACHE)<1.35 and found_dispatch and not found_supply:
		found_supply=true
		if campaign!=null and campaign.state.collect(&"exchange_supply"): campaign.persist()
		armory.refill()
		inventory.pulse_cells=pulse_reserve()
		hud.flash("Maintenance cache recovered · pulse cells and energy reserves refilled")
	elif at.distance_to(DISTRICT.UPLINK)<1.45 and (not checkpoint_reached or city_progress.checkpoint!=&"relay" or wide_state.checkpoint!=&""):
		checkpoint_reached=true
		city_progress.checkpoint=&"relay"
		wide_state.checkpoint=&""
		save_wide()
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
	if (not checkpoint_reached or city_progress.checkpoint!=&"relay" or wide_state.checkpoint!=&"") and at.distance_to(DISTRICT.UPLINK)<1.45: return "Activate safehouse checkpoint"
	return ""

func recover_player(message: String) -> void:
	if not practice and wide_state.checkpoint!=&"": wide.build_hub(wide_state.checkpoint)
	runner.position=spawn_position()
	if chapter!=null: chapter.recovery()
	runner.traverse_points.clear()
	if not practice and (wide_state.checkpoint==&"" or launch_zone!=&""):
		streamer.ready_at(launch_zone if launch_zone!=&"" else city_progress.checkpoint,runner.position)
	runner.velocity=Vector3.ZERO
	runner.yaw=0.
	runner.command=Vector2.ZERO
	recovery_count+=1
	hud.flash(message)

func record_blackout() -> void:
	config.set_value("Progress","Blackout",blackout.phase)
	config.set_value("Progress","SentinelDisrupted",blackout.disabled)
	if save_enabled and write_progress()!=OK:
		push_warning("Operation Blackout save failed.")

func step_player_combat(dt:float) -> void:
	melee_cooldown=maxf(0.,melee_cooldown-dt)
	if mounted(): return
	if melee_windup>0.:
		melee_windup=maxf(0.,melee_windup-dt)
		if melee_windup==0.: resolve_melee()
	if shooting: fire_buffer=.14
	else: fire_buffer=maxf(0.,fire_buffer-dt)
	var held:bool=(mobile_session and input_resume_left==0. and hud.mobile_pad.held.has(&"shoot")) or (not smoke and mouse_ready() and Input.is_action_pressed("fire"))
	if not armory.equipped or melee_windup>0. or (not held and fire_buffer==0.): return
	if shoot_at(aim_target()) or armory.reload_left>0. or armory.cells[armory.slot]==0:
		fire_buffer=0.

func shot_origin() -> Vector3:
	return runner.global_position+Vector3.UP*(.89 if runner.crouching else 1.22)

func start_melee() -> void:
	if melee_cooldown>0. or (survival!=null and survival.ended): return
	melee_cooldown=.57
	melee_windup=.145
	runner.melee_pose=.38
	runner.ready_left=.36
	runner.break_cloak()
	audio.play_at(&"melee_swing",shot_origin())

func resolve_melee() -> void:
	var origin:=shot_origin()-Vector3.UP*.22
	var direction:=Vector3.FORWARD.rotated(Vector3.UP,runner.yaw)
	var victim:Node3D
	var max_range:=MELEE_REACH
	var boss:=current_boss()
	var candidates:=get_tree().get_nodes_in_group(&"city_robot")
	if is_instance_valid(boss) and not boss.defeated: candidates.append(boss)
	for unit in candidates:
		if unit!=boss and not active_robot(unit): continue
		var point:Vector3=unit.weakpoint() if unit==boss else unit.eye()
		var offset:=point-origin
		var planar:=Vector3(offset.x,0.,offset.z)
		var distance:=offset.length()
		if distance>max_range or planar.normalized().dot(direction)<.25 or not guard.clear_line(origin,point): continue
		victim=unit
		max_range=distance
	if victim==null:
		hud.flash("Melee missed · face a nearby robot")
		return
	var before:int=victim.health
	victim.receive_energy(28,0.,origin)
	armory.report_hit(victim,before)

func shoot_at(target:Vector3) -> bool:
	if survival!=null and survival.ended: return false
	var start:=shot_origin()
	var direction:=start.direction_to(target)
	if direction==Vector3.ZERO: return false
	var tip:=Vector3.INF
	if is_instance_valid(armory.model):
		var socket:Marker3D=armory.model.get_node("Muzzle")
		var candidate:=socket.global_position
		if candidate.distance_to(start)<1.25 and start.distance_to(target)>1.35 and -socket.global_basis.z.dot(direction)>.70 and guard.clear_line(start,candidate):
			tip=candidate
	if not armory.launch(start,direction,tip): return false
	runner.ready_left=.52
	return true

func mobile_look(delta:Vector2) -> void:
	if suspended: return
	if mounted(): fleet.current.look(delta,runner.sensitivity)
	else: runner.look(delta)

func mouse_ready() -> bool:
	return Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name()=="headless"

func cancel_mobile_input() -> void:
	shooting=false
	fire_buffer=0.
	melee_windup=0.
	if hud!=null and hud.mobile_pad!=null:
		hud.mobile_pad.cancel()
		hud.set_vehicle_mode(mounted())
		hud.refresh_mobile(armory.equipped if armory!=null else false,not hud.prompt.text.is_empty())
	if runner!=null:
		runner.touch_move=-1
		runner.touch_look=-1
		runner.touch_vector=Vector2.ZERO
		runner.touch_sprint=false
		if mobile_session: runner.command=Vector2.ZERO

func flush_mobile_settings() -> void:
	if not mobile_dirty: return
	if save_enabled:
		if write_progress()==OK: mobile_dirty=false
		return
	if launch_options.has("path"):
		var settings:=save.read(save_path)
		for key in config.get_section_keys("Mobile"):
			settings.set_value("Mobile",key,config.get_value("Mobile",key))
		if save.write(settings,save_path)==OK: mobile_dirty=false

func set_session_suspended(paused:bool) -> void:
	if runner==null or audio==null or suspended==paused: return
	suspended=paused
	diagnostics.record("suspend" if paused else "resume")
	cancel_mobile_input()
	aiming_toggle=false
	runner.aiming=false
	shooting=false
	pulse_pending=false
	interaction_pending=false
	runner.jump_pending=false
	runner.dodge_pending=false
	runner.set_physics_process(not paused and not mounted() and not hud.panel.visible and not hud.city_map.large)
	audio.set_suspended(paused)
	if paused:
		flush_mobile_settings()
		if mounted(): fleet.save_state()
		elif save_enabled: write_progress()
		input_resume_left=.15

func _notification(what:int) -> void:
	if not mobile_session: return
	match what:
		NOTIFICATION_APPLICATION_PAUSED: app_foreground=false
		NOTIFICATION_APPLICATION_RESUMED: app_foreground=true
		NOTIFICATION_APPLICATION_FOCUS_OUT: app_focused=false
		NOTIFICATION_APPLICATION_FOCUS_IN: app_focused=true
		_: return
	set_session_suspended(not app_foreground or not app_focused)

func apply_mobile() -> void:
	if not mobile_session: return
	Engine.max_fps=int(choices[&"FPS"])
	get_viewport().scaling_3d_scale=choices[&"Resolution"]
	get_viewport().texture_mipmap_bias=-.18
	get_viewport().mesh_lod_threshold=1.15 if int(choices[&"Quality"])==0 else 1.
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED
	for name in ["road","pave","plaster"]:
		var finish:BaseMaterial3D=materials[name]
		finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	materials.road.albedo_color=Color("#909ba5")
	environment.ambient_light_energy=.71
	if materials.has("basin_north"): materials.basin_north.albedo_color=Color("#abb1aa")
	materials.cyan.emission_energy_multiplier=.88
	materials.amber.emission_energy_multiplier=.90
	var shadows:int=int(choices[&"Shadows"])
	sun.shadow_enabled=shadows>0
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if shadows==2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for light in local_lamps: light.shadow_enabled=shadows==2
	var effects:int=int(choices[&"EffectsQuality"])
	var compatible:=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	probe.visible=effects==2 and not compatible
	environment.glow_enabled=effects>0 and not compatible
	for tree in get_tree().get_nodes_in_group(&"mobile_vegetation"):
		TREE_DETAIL.apply_quality(tree,int(choices[&"Vegetation"]))
	update_mobile_camera()

func update_diagnostics() -> void:
	if hud==null or runner==null: return
	var visible_size:=get_viewport().get_visible_rect().size
	var scale:=get_viewport().scaling_3d_scale
	var fps:=Engine.get_frames_per_second()
	var nearby:=0
	for unit in get_tree().get_nodes_in_group(&"city_robot"):
		if active_robot(unit) and runner.global_position.distance_squared_to(unit.global_position)<35.*35.: nearby+=1
	if is_instance_valid(current_boss()) and not current_boss().defeated: nearby+=1
	var touch_count:int=hud.mobile_pad.fingers.size() if hud.mobile_pad!=null else 0
	var mode:String=String(launch_options.get("mode","review"))
	var ride_name:String=String(fleet.current.variant) if mounted() else "on foot"
	var view:=Vector2(DisplayServer.window_get_size()) if DisplayServer.get_name()!="headless" else visible_size
	var aim:=aiming_toggle
	var memory:float=OS.get_static_memory_usage()/1048576.
	var vehicle_state:=ride_name
	if mounted(): vehicle_state+=" / %s" % String(FLEET.DRIVE.VIEWS[fleet.current.view_mode])
	diagnostics.sample={"version":ProjectSettings.get_setting("application/config/version"),"fps":fps,"frame_ms":snappedf(get_process_delta_time()*1000.,.1),"viewport":[int(view.x),int(view.y)],"estimated_render_pixels":[roundi(view.x*scale),roundi(view.y*scale)],"render_scale":scale,"preset":["Low","Balanced","High"][clampi(int(choices[&"Quality"]),0,2)],"tracked_memory_mib":snappedf(memory,.1),"active_chunks":wide.current.size(),"nearby_enemies":nearby,"touch_fingers":touch_count,"aiming":aim,"audio_paused":audio.suspended,"mode":mode,"mission":campaign.id if campaign!=null else 0,"vehicle":vehicle_state}
	var data:Dictionary=diagnostics.sample
	hud.show_diagnostics(diagnostics.enabled,"%d FPS   %.1f ms   %s\n3D ≈ %d × %d   %.0f MiB tracked\nChunks %d   Enemies %d   Fingers %d\n%s · Lv %d · %s\nAudio %s" % [fps,data.frame_ms,data.preset,data.estimated_render_pixels[0],data.estimated_render_pixels[1],memory,data.active_chunks,nearby,touch_count,mode,data.mission,vehicle_state,"paused" if audio.suspended else "active"])

func update_mobile_camera() -> void:
	var camera:=get_viewport().get_camera_3d()
	if camera!=null: camera.far=choices[&"Distance"]

func assisted_aim(camera:Camera3D,middle:Vector2,strength:float) -> Vector3:
	var radius:float=strength*get_viewport().get_visible_rect().size.y*.085
	var best:=Vector3.INF
	var close:=radius
	var candidates:=get_tree().get_nodes_in_group(&"city_robot")
	var boss:=current_boss()
	if is_instance_valid(boss): candidates.append(boss)
	for unit in candidates:
		if unit==boss:
			if unit.defeated or unit.disrupted<=0.: continue
		elif not active_robot(unit): continue
		var point:Vector3=unit.weakpoint() if unit==boss else unit.eye()
		if camera.global_position.distance_to(point)>25. or camera.is_position_behind(point): continue
		var offset:=camera.unproject_position(point).distance_to(middle)
		if offset>=close or not guard.clear_line(camera.global_position,point) or not guard.clear_line(shot_origin(),point): continue
		close=offset
		best=point
	return best

func aim_target() -> Vector3:
	var camera:Camera3D=get_viewport().get_camera_3d()
	var middle:=get_viewport().get_visible_rect().size*.5
	var start:=camera.project_ray_origin(middle)
	var end:=start+camera.project_ray_normal(middle)*38.
	var query:=PhysicsRayQueryParameters3D.create(start,end,5)
	query.collide_with_areas=true
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider.has_meta("energy_target"):
		var target:Node3D=hit.collider.get_meta("energy_target")
		if not target.defeated: return target.weakpoint() if target==current_boss() else target.eye()
	var assist:=float(choices.get(&"AimAssist",.34))
	if runner.aiming and assist>0.:
		var assisted:=assisted_aim(camera,middle,assist)
		if assisted.is_finite(): return assisted
	return end if hit.is_empty() else hit.position

func restore_progress(from: ConfigFile) -> void:
	var fallback:=MISSION.Phase.COMPLETE if from.get_value("Progress","DeadChannelComplete",false) else MISSION.Phase.TERMINAL
	mission.phase=clampi(int(from.get_value("Progress","DeadChannel",fallback)),MISSION.Phase.TERMINAL,MISSION.Phase.COMPLETE) as MISSION.Phase
	inventory.has_relay_cell=mission.phase in [MISSION.Phase.DISRUPT,MISSION.Phase.DELIVER]
	if mission.phase==MISSION.Phase.COMPLETE: inventory.reward()

func record_progress() -> void:
	config.set_value("Progress","DeadChannel",mission.phase)
	if save_enabled:
		var error:=write_progress()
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
	if survival!=null:
		survival.resupply()
		return
	var at:Vector3=runner.global_position+Vector3.UP*.60
	if quick!=null:
		quick.interact(at)
		return
	if practice:
		interact_district(at)
		return
	if not mounted() and take_aid_cache(at): return
	if not mounted() and campaign!=null and campaign.use(at): return
	if memories!=null and memories.use(at): return
	if not mounted() and clinic!=null and clinic.use(at): return
	var market:=market_services()
	if not mounted() and market!=null and market.use(at): return
	if not mounted() and fieldwork!=null and fieldwork.use(at): return
	if fleet.interact(): return
	var recovered:=signal_trace.use(at)
	if not recovered.is_empty():
		save_trace()
		audio.play_at(&"reward",runner.position)
		hud.flash(recovered)
		return
	if not CITY.AREAS.has(zone):
		interact_wide(at)
		return
	if zone!=&"relay":
		interact_city(at)
		return
	if mission.phase==MISSION.Phase.COMPLETE and story_active(3):
		var before:=blackout.phase
		if blackout.use(runner.global_position+Vector3.UP*.60):
			if before==BLACKOUT.Phase.ARMORY:
				unlock_armory()
				pickup.hide()
				issue_label.enabled=false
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
	if (inventory.pulse_cells==0 or free_roam) and runner.global_position.distance_to(MISSION.OUTSIDE)<1.75:
		inventory.pulse_cells=pulse_reserve()
		if free_roam and armory.equipped:
			armory.practice_refill()
			hud.flash("Safehouse resupply · ammunition and Pulse restored")
		else: hud.flash("Uplink reserve restored your pulse cells.")
		audio.play_at(&"reward",runner.global_position)
		return
	if (not story_active(2) or mission.prompt(at).is_empty()) and interact_district(at): return
	if not story_active(2): return
	match mission.use(at):
		&"dispatch":
			record_progress()
			hud.flash("DISPATCH / NEXUS ordered all relief calls dropped. Follow the amber lights to the West Store cell.")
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
	if campaign!=null and campaign.try_training_pulse(): return true
	if pulse_cooldown>0. or inventory.pulse_cells<=0 or (survival!=null and survival.ended): return false
	var receiver:Node3D=sentinel if sentinel!=null and not sentinel.defeated and (practice or blackout.phase==BLACKOUT.Phase.SENTINEL) else guard
	if not CITY.AREAS.has(zone):
		receiver=wide.closest_robot(runner.position)
	elif zone!=&"relay" and streamer.active.has(zone):
		var section:Node3D=streamer.active[zone]
		receiver=section.roof_guard if runner.position.y>2.90 and section.roof_guard!=null else section.local_guard
	if clinic!=null and clinic.unit_active():
		var nearby:Node3D=clinic.pulse_target(runner.global_position+Vector3.UP*1.35)
		if nearby!=null: receiver=nearby
	var market:=market_services()
	var pulse_eye:Vector3=runner.global_position+Vector3.UP*1.35
	var local_units:Array[Node3D]=[]
	if market!=null: local_units.append(market.sentry)
	if fieldwork!=null: local_units.append(fieldwork.stalker)
	if road_patrol!=null: local_units.append(road_patrol.unit)
	if quick!=null: local_units.append_array(quick.units)
	for unit in local_units:
		if not active_robot(unit) or unit.disrupted>0. or pulse_eye.distance_to(unit.eye())>=PULSE.RANGE or not unit.clear_line(pulse_eye,unit.eye()): continue
		if not active_robot(receiver) or receiver.disrupted>0. or not receiver.clear_line(pulse_eye,receiver.eye()) or pulse_eye.distance_to(receiver.eye())>pulse_eye.distance_to(unit.eye()): receiver=unit
	var guardian:Node3D=current_boss()
	if enemy_practice and is_instance_valid(additional_target) and not additional_target.defeated and additional_target.disrupted<=0.:
		var eye_height:Vector3=runner.global_position+Vector3.UP*1.35
		if additional_target.clear_line(eye_height,additional_target.eye()):
			if receiver==guard or receiver.disrupted>0. or not receiver.clear_line(eye_height,receiver.eye()) or eye_height.distance_to(additional_target.eye())<eye_height.distance_to(receiver.eye()):
				receiver=additional_target
	if guardian!=null: receiver=guardian
	if survival!=null: receiver=survival.nearest(combat_point())
	if receiver==null: return false
	if receiver.disrupted>0 or receiver.defeated or (practice and receiver==guard): return false
	var start: Vector3=runner.global_position+Vector3.UP*1.35
	var target: Vector3=guardian.weakpoint() if guardian!=null else receiver.global_position+Vector3.UP*(.84 if receiver.ground else 0.)
	if start.distance_to(target)>PULSE.RANGE or not guard.clear_line(start,target):
		hud.flash("Target out of pulse range or behind cover.")
		return false
	if not inventory.spend_pulse(): return false
	runner.break_cloak()
	receiver.apply_pulse(PULSE.DISRUPTION+(.30*campaign.state.pulse_tier if campaign!=null else 0.))
	pulse_cooldown=1.24
	if not practice and receiver==sentinel and not blackout.disabled:
		blackout.disabled=true
		sentinel.protected_hull=false
		record_blackout()
	emitter.flash(start,target)
	audio.play_at(&"pulse",start)
	var before:=mission.phase
	if not practice and story_active(2) and zone==&"relay" and receiver==guard: mission.pulse_confirmed()
	if before!=mission.phase: record_progress()
	return true

func update_combat_hud() -> void:
	var map_overlay:Control=hud.city_map
	map_overlay.hostiles.clear()
	hud.combat_feedback.tags.clear()
	hud.combat_feedback.visible=not mounted() and not hud.panel.visible and not map_overlay.large
	var boss:=current_boss()
	if is_instance_valid(boss) and not boss.defeated:
		hud.combat_target("GUARDIAN  /  PHASE %d" % (boss.phase+1),boss.health,boss.maximum_health,true)
		mark_combat_bar(boss,boss.weakpoint()+Vector3.UP*1.18,true)
		return
	var closest: Node3D
	var range_limit:=144.
	var at:=combat_point()
	for robot in get_tree().get_nodes_in_group(&"city_robot"):
		if not active_robot(robot): continue
		var distance:float=at.distance_squared_to(robot.eye())
		if distance<24.*24.: map_overlay.hostiles.append(Vector2(robot.position.x,robot.position.z))
		if distance>=144. or not robot.clear_line(at,robot.eye()): continue
		mark_combat_bar(robot,robot.eye()+Vector3.UP*(.80 if robot.ground else .62),robot.state==WATCHER.State.CHARGE)
		if distance<range_limit:
			closest=robot
			range_limit=distance
	if closest!=null:
		hud.combat_target(closest.encounter_name(),closest.health,closest.maximum_health,false)
	else: hud.combat_target("",0,0,false)

func mark_combat_bar(unit:Node3D,above:Vector3,alert:bool) -> void:
	var camera:=get_viewport().get_camera_3d()
	if camera==null or camera.is_position_behind(above) or not guard.clear_line(camera.global_position,unit.global_position+Vector3.UP*.78): return
	var point:=camera.unproject_position(above)
	if get_viewport().get_visible_rect().grow(-30.).has_point(point):
		hud.combat_feedback.tags.append({"at":point,"ratio":float(unit.health)/maxf(1.,unit.maximum_health),"alert":alert})

func encounter_state() -> int:
	if quick!=null:
		for unit in quick.units:
			if not unit.defeated and unit.state in [WATCHER.State.CHARGE,WATCHER.State.PURSUE,WATCHER.State.REPOSITION,WATCHER.State.ALERT]: return unit.state
		return WATCHER.State.PATROL
	if road_patrol!=null and is_instance_valid(road_patrol.unit) and active_robot(road_patrol.unit):
		var posture:int=road_patrol.unit.state
		if posture in [WATCHER.State.CHARGE,WATCHER.State.PURSUE,WATCHER.State.ALERT]: return posture
	var market:=market_services()
	if market!=null and active_robot(market.sentry) and market.sentry.state in [WATCHER.State.CHARGE,WATCHER.State.PURSUE]:
		return market.sentry.state
	if clinic!=null and clinic.unit_active() and zone==&"relay":
		var state:int=clinic.stalker.state
		if state in [WATCHER.State.CHARGE,WATCHER.State.PURSUE]: return state
	if survival!=null:
		if not survival.ended:
			for unit in survival.robots:
				if not unit.defeated and unit.state in [WATCHER.State.CHARGE,WATCHER.State.PURSUE]:
					return unit.state
		return WATCHER.State.PATROL
	if not CITY.AREAS.has(zone):
		var nearby:Node3D=wide.closest_robot(runner.position)
		return nearby.state if nearby!=null else WATCHER.State.PATROL
	if zone!=&"relay":
		var section:Node3D=streamer.active.get(zone)
		if section!=null:
			var active:Node3D=section.roof_guard if runner.position.y>2.90 and section.roof_guard!=null else section.local_guard
			if active!=null and not active.defeated: return active.state
		return WATCHER.State.PATROL
	var local:int=guard.state if not guard.defeated and not practice else WATCHER.State.PATROL
	var blocker:int=sentinel.state if sentinel!=null and not sentinel.defeated else WATCHER.State.PATROL
	for state in [WATCHER.State.CHARGE,WATCHER.State.PURSUE,WATCHER.State.ALERT,WATCHER.State.SEARCH,WATCHER.State.INVESTIGATE,WATCHER.State.SUSPICIOUS,WATCHER.State.DISRUPTED]:
		if state in [local,blocker]: return state
	return WATCHER.State.PATROL

func combat_point() -> Vector3:
	if mounted(): return fleet.current.global_position+Vector3.UP*.71
	return runner.global_position+Vector3.UP*(.64 if runner.crouching else .96)

func detection_stealth() -> float:
	return .995 if runner.cloak_left>0. else .78 if runner.crouching else 0.

func engage_cloak() -> void:
	var earned:int=campaign.state.nova_xp if campaign!=null else scout_xp
	if not runner.activate_cloak(OPERATIVES.cloak_duration(earned)):
		hud.flash("Cloak recharging · %ds" % ceili(runner.cloak_cooldown))
		return
	hud.flash("NOVA CLOAK  /  Reduced detection until you fire or use Pulse")
	audio.play_at(&"pulse",runner.global_position)

func damage_player(damage:int, source:=Vector3.INF) -> void:
	if survival!=null and survival.ended: return
	if mounted():
		fleet.current.take_damage(float(damage)*.58)
		hud.flash("Vehicle hit · chassis %d%%" % roundi(fleet.current.condition))
		audio.play_at(&"vehicle_impact",runner.position)
		return
	if (runner.parkour_enabled or free_roam or practice) and runner.dodge_left>.075: return
	if chapter!=null and chapter.shield_left>0.:
		chapter.shield_left=maxf(0.,chapter.shield_left-.78)
		city_shield_hit()
		return
	integrity=maxi(0,integrity-damage)
	runner.reaction=.24
	route_attack=true
	var direction:=""
	if source.is_finite():
		var attack_from:=source-combat_point()
		var forward:=Vector3.FORWARD.rotated(Vector3.UP,runner.yaw)
		var side:=attack_from.dot(forward.cross(Vector3.UP))
		var depth:=attack_from.dot(forward)
		direction=" · "+(("RIGHT" if side>0. else "LEFT") if absf(side)>absf(depth) else ("FRONT" if depth>0. else "REAR"))
		hud.combat_feedback.show_impact(Vector2(side,-depth))
	hud.flash("INTEGRITY −%d%s" % [damage,direction])
	audio.play_at(&"warning",runner.global_position)
	if integrity==0:
		if quick!=null:
			quick.fail()
			return
		if survival!=null:
			survival.finish(false)
			return
		enemy_bolts.clear.call_deferred()
		recover_player("Recovered at the safehouse" if checkpoint_reached else "Recovered at the Exchange entrance")
		integrity=maximum_integrity()
		inventory.pulse_cells=pulse_reserve()

func city_shield_hit() -> void:
	audio.play_at(&"pulse",runner.position)
	hud.flash("SHIELD / Impact absorbed")

func step_door(door: AnimatableBody3D, dt: float, was_open: bool) -> bool:
	var offset: Vector3=runner.global_position-door.global_position
	var open_now:=runner.global_position.y<2.20 and absf(offset.x)<1.95 and absf(offset.z)<(3.2 if was_open else 2.85)
	if open_now!=was_open: audio.play_at(&"door",door.global_position+Vector3.UP)
	door.position.y=move_toward(door.position.y,-2.95 if open_now else 0.0,dt*4.5)
	return open_now

func playable_at(at: Vector3) -> bool:
	if quick!=null: return CITY.MARKET.grow(1.5).has_point(Vector2(at.x,at.z)) and at.y>=-1.5
	if practice: return DISTRICT.TRAINING.contains(at)
	return CITY.valid(at) or WIDE.valid(at) or (chapter!=null and chapter.contains(at))

func _physics_process(dt: float) -> void:
	if suspended: return
	if diagnostics.enabled:
		diagnostics_left-=dt
		if diagnostics_left<=0.:
			diagnostics_left=.45
			update_diagnostics()
	if mobile_session:
		input_resume_left=maxf(0.,input_resume_left-dt)
		runner.touch_vector=hud.mobile_pad.move
		runner.touch_sprint=hud.mobile_pad.held.has(&"sprint") or (choices.get(&"AutoSprint",0.)>.5 and runner.touch_vector.length()>.92 and not runner.aiming)
	entrance_open=step_door(bulkhead,dt,entrance_open)
	exit_open=step_door(service_door,dt,exit_open)
	supply_gate.position.y=move_toward(supply_gate.position.y,2.3 if found_dispatch else 0.,dt*2.65)
	if not capture_mode and not hud.panel.visible and not hud.city_map.large and (chapter==null or not chapter.paused()):
		if mounted(): runner.break_cloak()
		runner.tick_cloak(dt)
		if fleet!=null: fleet.drive(dt)
		update_city(dt)
		if clinic!=null: clinic.tick(dt)
		if fieldwork!=null: fieldwork.tick(dt)
		if road_patrol!=null: road_patrol.tick(dt)
		if quick!=null: quick.tick(dt)
		if zone==&"relay" and city_combat_enabled(): guard.step(dt,combat_point(),detection_stealth())
		if sentinel!=null and zone==&"relay":
			sentinel.step(dt,Vector3(0,1.,25.) if practice and not enemy_practice else combat_point(),detection_stealth())
			if sentinel.defeated and blackout.phase==BLACKOUT.Phase.SENTINEL and blackout.disabled:
				blackout.phase=BLACKOUT.Phase.NEXUS
				record_blackout()
				hud.flash("Sentinel offline  /  NEXUS access granted")
		pulse_cooldown=maxf(0.,pulse_cooldown-dt)
		runner.aiming=not mounted() and armory.equipped and (aiming_toggle or (not smoke and Input.is_action_pressed("aim")))
		step_player_combat(dt)
		if is_instance_valid(additional_target):
			additional_target.step(dt,combat_point(),detection_stealth())
		if is_instance_valid(arena_boss): arena_boss.step(dt)
		if survival!=null: survival.tick(dt)
		enemy_bolts.step(dt)
		if enemy_practice and chapter!=null: chapter.tick(dt)
		armory.tick(dt)
		audio.set_combat(encounter_state() in [WATCHER.State.PURSUE,WATCHER.State.CHARGE,WATCHER.State.REPOSITION],dt,is_instance_valid(current_boss()) and not current_boss().defeated)
		runner.weapon_pose=armory.recoil if armory.reload_left<=0. else .9
		runner.reloading=armory.reload_left>0.
		runner.weapon_slot=armory.slot
		if survival==null and zone==&"relay" and runner.position.z>4.1 and absf(runner.position.x+.8)<2.4 and integrity<maximum_integrity() and Engine.get_physics_frames()%30==0:
			integrity=mini(maximum_integrity(),integrity+3)
		if pulse_pending and not mounted(): fire()
		if interaction_pending: interact()
		if campaign!=null: campaign.tick(dt)
		if memories!=null: memories.tick(dt)
		if not mounted() and not playable_at(runner.position):
			recover_player("Training perimeter · returned to the range" if practice else "District perimeter · returned to checkpoint")
	pulse_pending=false
	shooting=false
	interaction_pending=false
	hit_marker_left=maxf(0.,hit_marker_left-dt)
	hud_elapsed-=dt
	if hud_elapsed<=0:
		hud_elapsed=.1
		hud.objective.text=("%s  ·  T cycles  ·  F2 resets  ·  Q Pulse  ·  G Shield  ·  V Dodge" % TRIALS[practice_variant] if enemy_practice else "Combat practice · all weapons unlocked. Resupply and reset the target at the safehouse." if practice else blackout.objective() if mission.phase==MISSION.Phase.COMPLETE else mission.objective())
		if survival!=null: hud.objective.text=survival.heading()
		var map_overlay:Control=hud.city_map
		map_overlay.player=runner.position
		map_overlay.heading=runner.yaw
		map_overlay.rotate_minimap=choices.get(&"RotateMap",0.)>.5
		map_overlay.local_footprints=local_footprints
		map_overlay.hostile_area=QUICK.STREET if quick!=null and quick.stage==QUICK.Stage.STREET else ROAD_PATROL.LIMITS if road_patrol!=null and not road_patrol.cleared else Rect2()
		map_overlay.zone=zone
		map_overlay.discovered=3 if quick!=null else city_progress.discovered
		map_overlay.activities=activity_markers()
		map_overlay.tracked=tracked_activity
		map_overlay.tracked_route=PackedVector2Array()
		if tracked_activity==ROAD_PATROL.KEY and runner.position.z<20.7:
			for turn in ROAD_PATROL.APPROACH:
				if runner.position.z<turn.y-.45:
					map_overlay.tracked_route.append(turn)
		map_overlay.loot.clear()
		if quick!=null:
			map_overlay.tracked=QUICK.KEY
			map_overlay.tracked_route=quick.route(runner.position)
			if quick.supplies_ready(): map_overlay.loot.append(Vector2(QUICK.ART.MEDICAL.x,QUICK.ART.MEDICAL.z))
		if aid_point_available() and AID_POINT.CACHE.distance_squared_to(runner.position)<45.*45.:
			map_overlay.loot.append(Vector2(AID_POINT.CACHE.x,AID_POINT.CACHE.z))
		for key in wide.current:
			var cache:Vector3=wide.current[key].reserve_at
			if cache.is_finite() and not wide_state.fields.get(WIDE.field_key(key),false):
				map_overlay.loot.append(Vector2(cache.x,cache.z))
		map_overlay.goal=memories.goal() if memories!=null and memories.goal()!=Vector3.ZERO else map_goal()
		map_overlay.waypoint=wide_state.waypoint
		map_overlay.visits=wide_state.visited
		map_overlay.chunk_side=wide.chunk_size
		map_overlay.unavailable={"Lantern Shelter":not free_roam and city_progress.home<2, "Maintenance Store":not found_dispatch}
		if not practice:
			for key in fleet.traffic:
				var ride:CharacterBody3D=fleet.traffic[key]
				map_overlay.vehicles[key]={"position":ride.position,"available":fleet.licensed(key),"name":ride.tuning.name}
		map_overlay.visible=not practice and not hud.panel.visible
		if map_overlay.visible: map_overlay.queue_redraw()
		if not CITY.AREAS.has(zone):
			var site:=wide_state.hub_at(runner.position)
			if site==&"": hud.objective.text=WIDE.DISTRICTS[zone]+" · Follow signed roads to the next service station."
			else:
				var phase:=int(wide_state.hubs.get(site,0))
				var phrases:=["Read the local dispatch.","Recover the reserve.","Reserve secured."]
				hud.objective.text=WIDE.HUBS[site].name+" · "+phrases[phase]
		elif zone!=&"relay": hud.objective.text=city_progress.objective(zone)
		if not practice and tracking_side_objective():
			hud.objective.text=SIGNAL_TRACE.TEXT[signal_trace.stage]
		if free_roam and CITY.AREAS.has(zone) and not tracking_side_objective():
			hud.objective.text="FREE ROAM  /  "+CITY.NAMES[zone]
			if clinic!=null:
				var clinic_heading:String=clinic.heading(runner.position)
				if not clinic_heading.is_empty(): hud.objective.text=clinic_heading
		if campaign!=null and campaign.id>0 and not tracking_side_objective():
			hud.objective.text="LEVEL %02d  /  %s" % [campaign.id,campaign.heading()]
		if campaign!=null and campaign.id==1: campaign.draw_marker()
		var destination:=map_goal()
		if destination!=Vector3.ZERO and not practice:
			hud.objective.text+="  [%d m]" % roundi(runner.position.distance_to(destination))
		hud.armory_stats.visible=bench_stats and runner.position.distance_to(ARMORY_BENCH)<2.5 and not hud.panel.visible
		hud.armory_stats.text=armory_summary() if hud.armory_stats.visible else ""
		var detection:=encounter_state()
		var sensor_label:Dictionary={
			WATCHER.State.CHARGE:"ATTACK INCOMING", WATCHER.State.PURSUE:"PURSUIT",
			WATCHER.State.ALERT:"ALERT", WATCHER.State.SEARCH:"SEARCHING",
			WATCHER.State.SUSPICIOUS:"SUSPICIOUS", WATCHER.State.INVESTIGATE:"INVESTIGATING",
			WATCHER.State.DISRUPTED:"ROBOT DISABLED"}
		var warning_text:String="  /  "+sensor_label.get(detection,"CLEAR")
		hud.status.text="%d FPS%s" % [Engine.get_frames_per_second(),warning_text]
		hud.crosshair.visible=not mounted() and armory.equipped and not hud.panel.visible and not hud.city_map.large
		hud.crosshair.text="×" if hit_marker_left>0. else "+"
		hud.crosshair.modulate.a=1. if runner.aiming or hit_marker_left>0. else .58
		update_combat_hud()
		hud.update_suit(integrity,inventory.pulse_cells)
		hud.weapon.text=("%s   %d / %d%s" % [ARMORY.NAMES[armory.slot],armory.cells[armory.slot],armory.reserve[armory.slot],"   RECHARGING" if armory.reload_left>0 else ""]) if armory.equipped else "SUIT PULSE"
		if runner.cloak_left>0.: hud.weapon.text+="   ·   CLOAK %.1fs" % runner.cloak_left
		elif runner.cloak_cooldown>0.: hud.weapon.text+="   ·   CLOAK RECHARGING %ds" % ceili(runner.cloak_cooldown)
		if pulse_cooldown>0.: hud.weapon.text+="   ·   PULSE %.1fs" % pulse_cooldown
		if chapter!=null and chapter.echo_left>0.: hud.weapon.text+="   ·   SCAN %.1fs" % chapter.echo_left
		if chapter!=null and chapter.shield_left>0.: hud.weapon.text+="   ·   SHIELD %.1fs" % chapter.shield_left
		if signal_trace.cells>0 and not practice: hud.weapon.text+="   ·   CELL ×%d" % signal_trace.cells
		var at:Vector3=runner.global_position+Vector3.UP*.6
		var text_now:=mission.prompt(at) if not practice and story_active(2) else ""
		if story_active(3) and mission.phase==MISSION.Phase.COMPLETE:
			text_now=blackout.prompt(runner.global_position+Vector3.UP*.60)
		if text_now.is_empty(): text_now=district_prompt(at)
		if not mounted() and aid_point_available() and at.distance_to(AID_POINT.CACHE)<1.47:
			text_now="Recover field cell"
		if text_now.is_empty() and (free_roam or inventory.pulse_cells==0) and runner.global_position.distance_to(MISSION.OUTSIDE)<1.75:
			text_now="Resupply ammunition and Pulse" if free_roam else "Recharge pulse cells"
		if not CITY.AREAS.has(zone):
			text_now=wide_state.prompt(at)
			if text_now.is_empty() and wide.field_near(at)!=&"": text_now="Recover field supplies"
		elif zone!=&"relay":
			var checkpoint: Vector3=CITY_PROGRESS.CHECKPOINTS[zone]+Vector3.UP*.60
			var relevant:=story_active(4) if zone==&"market" else story_active(5)
			text_now=city_progress.prompt(zone,at) if relevant or at.distance_to(checkpoint)<1.28 else ""
		if campaign!=null and campaign.id>0:
			var story_prompt: String=campaign.prompt(at)
			if not story_prompt.is_empty(): text_now=story_prompt
		var discovery:=signal_trace.prompt(at)
		if not practice and not discovery.is_empty(): text_now=discovery
		if not practice:
			var motor_prompt:String=fleet.prompt(runner.position)
			if not motor_prompt.is_empty(): text_now=motor_prompt
		var market:=market_services()
		if market!=null and not mounted():
			var service_text:String=market.prompt(at)
			if not service_text.is_empty(): text_now=service_text
		if fieldwork!=null and not mounted():
			var field_text:String=fieldwork.prompt(at)
			if not field_text.is_empty(): text_now=field_text
		if clinic!=null and not mounted():
			var clinic_text:String=clinic.prompt(at)
			if not clinic_text.is_empty(): text_now=clinic_text
		if memories!=null:
			var side_context:String=memories.context(at)
			if not side_context.is_empty(): text_now=side_context
		hud.set_vehicle_mode(mounted())
		if mounted():
			var ride:CharacterBody3D=fleet.current
			var pin:Vector2=wide_state.waypoint
			if map_overlay.activities.has(tracked_activity):
				var tracked:Vector3=map_overlay.activities[tracked_activity].position
				pin=Vector2(tracked.x,tracked.z)
			var destination_for_ride:Vector3=memories.goal() if memories!=null and memories.driving else fleet.route_goal()
			if destination_for_ride!=Vector3.ZERO and not pin.is_finite():
				pin=Vector2(destination_for_ride.x,destination_for_ride.z)
			var pin_text: String="   ·   PIN %d m" % roundi(Vector2(runner.position.x,runner.position.z).distance_to(pin)) if pin.is_finite() else ""
			hud.update_vehicle(roundi(absf(ride.speed)*3.6),ride.speed<-.15,FLEET.DRIVE.VIEWS[ride.view_mode],
				roundi(ride.condition),roundi(ride.energy),pin_text)
			hud.objective.text="Deliver relief supplies to Glassline's service bay" if fleet.dispatch_phase==1 else "Vehicle practice · explore the north road" if vehicle_practice else hud.objective.text
		if survival!=null:
			text_now="Resupply · integrity, cells and ammunition" if not survival.ended and survival.wave>0 and survival.current_count==0 and not survival.resupplied else ""
		if free_roam and map_overlay.activities.has(tracked_activity):
			var tracked:Dictionary=map_overlay.activities[tracked_activity]
			var distance:=roundi(runner.position.distance_to(tracked.position))
			hud.objective.text=("%s  /  %s" % [tracked.name, "LOGGED" if tracked.done else "%d m" % distance])
			if tracked_activity==ROAD_PATROL.KEY:
				hud.objective.text="ROAD PATROL CLEARED" if tracked.done else "DEFEAT THE SENTINEL  /  %d m" % distance
		if memories!=null and not memories.clue().is_empty(): hud.objective.text=memories.clue()
		if quick!=null:
			hud.objective.text=quick.heading()+"   ·   %d m" % roundi(at.distance_to(quick.objective)) if quick.objective!=Vector3.ZERO else quick.heading()
			text_now=quick.prompt(at)
		hud.prompt.text=("[E]  " if not OS.has_feature("mobile") else "USE  ")+text_now if not text_now.is_empty() else ""
		if mobile_session:
			hud.mobile_pad.show_stances(runner.aiming,runner.crouching)
			hud.refresh_mobile(armory.equipped,not text_now.is_empty() and text_now not in ["Echo trace nearby","Forensic Echo trace"],signal_trace!=null and signal_trace.cells>0)
			update_mobile_camera()
		if text_now in ["Echo trace nearby","Forensic Echo trace"]: hud.prompt.text=("[X]" if not OS.has_feature("mobile") else "SCAN")+"  Read Echo Memory"
	if smoke:
		if vehicle_range_smoke: test_vehicle_range()
		elif vehicle_smoke: test_vehicle()
		elif wide_smoke: test_wide()
		elif west_smoke: test_west_link()
		elif enemy_practice_smoke: test_enemy_practice()
		elif trace_smoke: test_signal_trace()
		elif city_smoke: test_city()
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
				[Vector3(-2.75,1,17),Vector3(-2.75,1,21)],
				[Vector3(0,1,-17),Vector3(0,1,-21)],
				[Vector3(-7,1,9),Vector3(-10,1,9)],
				[Vector3(7.9,1,9),Vector3(10,1,9)],
				[Vector3(14.7,1,-2.5),Vector3(17,1,-2.5)],
				[Vector3(11,1,-1.),Vector3(11,1,1.)],
			]:
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(lane[0],lane[1],1)).is_empty(): blocked+=1
			var crossing:=PhysicsRayQueryParameters3D.create(Vector3(2.85,1,17),Vector3(2.85,1,21),1)
			if blocked!=6 or not space.intersect_ray(crossing).is_empty() or DISTRICT.outside(inside) or not pickup.visible or choose_weapon(1) or armory.equipped:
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
			runner.position=Vector3(-1.30,.05,DISTRICT.SUPPLY_GATE.z)
			runner.velocity=Vector3.ZERO
			district_stage+=1
		7:
			if move_toward_point(Vector2(DISTRICT.SUPPLY_CACHE.x+.60,DISTRICT.SUPPLY_CACHE.z)):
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
			var target:Vector3=sentinel.global_position+Vector3.UP*(.80 if sentinel.ground else .04)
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
			weather.mode=0
			weather.tick(.8,runner.position,1,false)
			var clear_fog:=environment.fog_density
			weather.mode=2
			weather.tick(.8,runner.position,1,false)
			var fog_ok:=clear_fog<.008 and environment.fog_density>clear_fog*2. and environment.fog_density<.026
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

func test_enemy_practice() -> void:
	trace_frames+=1
	if trace_frames<19: return
	var armed:bool=armory.owned==7 and mounted_correctly()
	var start:bool=sentinel.ground and not sentinel.patrol_only
	cycle_practice_robot()
	var flight:bool=not sentinel.ground and sentinel.shell!=null
	cycle_practice_robot()
	var mixed:=is_instance_valid(additional_target)
	cycle_practice_robot()
	var guardian:=is_instance_valid(arena_boss)
	cycle_practice_robot()
	var valid:bool=armed and start and flight and mixed and guardian and sentinel.ground and not save_enabled and blackout.phase==BLACKOUT.Phase.ARMORY
	print("PHASE3F_RANGE completed=",valid," Sentinel=",start," Watcher=",flight," isolated=",not save_enabled)
	get_tree().quit(0 if valid else 22)

func test_signal_trace() -> void:
	trace_frames+=1
	if trace_frames>1350:
		push_error("Signal Trace stalled at %d, %s stages %d" % [trace_step,runner.position,signal_trace.stage])
		get_tree().quit(19)
		return
	match trace_step:
		0:
			runner.position=Vector3(-3.42,.05,8.04)
			interact()
			if signal_trace.stage!=1: return
			streamer.ready_at(&"market",CITY.MARKET_ENTRY)
			runner.position=Vector3(-9.08,.04,35.4)
			trace_step+=1
		1:
			if zone!=&"market": return
			if move_toward_point(Vector2(-9.15,36.15)):
				interact()
				if signal_trace.stage==2:
					streamer.ready_at(&"residential",CITY.RESIDENTIAL_ENTRY)
					runner.position=Vector3(-56.28,.05,18.27)
					runner.velocity=Vector3.ZERO
					trace_step+=1
		2:
			if move_toward_point(Vector2(-56.30,27.99)):
				if runner.position.y<3.3: return
				trace_step+=1
		3:
			if move_toward_point(Vector2(-49.16,27.99)): trace_step+=1
		4:
			if move_toward_point(Vector2(-49.13,26.04)):
				interact()
				if signal_trace.stage==3: trace_step+=1
		5:
			interact()
			var capped:=signal_trace.cells==2
			integrity=21
			inventory.pulse_cells=1
			use_field_cell()
			var persisted:=SIGNAL_TRACE.new()
			var file:=OS.get_temp_dir().path_join("echo-city-trace-"+str(OS.get_process_id())+".cfg")
			var save_ok:=save.write(config,file)==OK
			persisted.restore(save.read(file))
			DirAccess.remove_absolute(file)
			trace_verified=save_ok and capped and integrity==66 and inventory.pulse_cells==2 and persisted.cells==1 and persisted.stage==3
			trace_step+=1
		6:
			if move_toward_point(Vector2(-56.30,27.99)): trace_step+=1
		7:
			if move_toward_point(Vector2(-56.3,18.15)):
				var returned:bool=runner.position.y<.35
				print("PHASE3F_TRACE completed=",trace_verified and returned," roof_round_trip=",returned," one_time_save=",trace_verified," ticks=",trace_frames)
				get_tree().quit(0 if trace_verified and returned else 19)

func test_wide()->void:
	wide_frames+=1
	if wide_frames>33000:
		fail_wide("route timed out")
		return
	if wide_stage>0 and wide_stage<19 and runner.position.y<-.20 and not WIDE.UNDERPASS.has_point(Vector2(runner.position.x,runner.position.z)):
		wide_floor_faults+=1
	match wide_stage:
		0:
			streamer.ready_at(&"market",Vector3(3.25,0,65.))
			runner.position=Vector3(3.25,.05,66.)
			runner.velocity=Vector3.ZERO
			wide_stage+=1
		1:
			if move_toward_point(Vector2(3.25,133.2),true):
				wide_crossed=zone==&"southgrid"
				wide_stage+=1
		2:
			if move_toward_point(Vector2(17.95,141.04),true):
				var guard_at:Node3D=wide.bots.get(&"freight")
				if guard_at!=null and not guard_at.defeated: guard_at.receive_energy(200,0.)
				interact()
				if wide_state.checkpoint==&"freight": wide_stage+=1
		3:
			if move_toward_point(Vector2(27.03,145.5)): wide_stage+=1
		4:
			if move_toward_point(Vector2(27.0,152.5)): wide_stage+=1
		5:
			if move_toward_point(Vector2(24.36,152.85)):
				var region:Node3D=wide.hubs.get(&"freight")
				if region==null or region.storage.collision_layer!=1:
					fail_wide("reserve was not locked")
					return
				interact()
				if int(wide_state.hubs.get(&"freight",0))==1: wide_stage+=1
		6:
			if move_toward_point(Vector2(31.8,156.04)): wide_stage+=1
		7:
			if move_toward_point(Vector2(34.9,156.09)):
				interact()
				interact()
				if int(wide_state.hubs.get(&"freight",0))==2: wide_stage+=1
		8:
			if move_toward_point(Vector2(27.03,156.1)): wide_stage+=1
		9:
			if move_toward_point(Vector2(27.01,163.1)):
				wide_room_verified=true
				wide_stage+=1
		10:
			if move_toward_point(Vector2(3.25,166.),true): wide_stage+=1
		11:
			match wide_tunnel_step:
				0:
					if move_toward_point(Vector2(3.25,343.9),true): wide_tunnel_step+=1
				1:
					if move_toward_point(Vector2(-40.0,344.35),true): wide_tunnel_step+=1
				2:
					wide_tunnel_depth=minf(wide_tunnel_depth,runner.position.y)
					if move_toward_point(Vector2(-40.0,385.0),true): wide_tunnel_step+=1
				3:
					if move_toward_point(Vector2(-22.94,379.25)): wide_tunnel_step+=1
				4:
					if move_toward_point(Vector2(-22.94,353.80),true):
						wide_pump_walk=true
						wide_tunnel_step+=1
				5:
					if move_toward_point(Vector2(3.25,355.04),true): wide_tunnel_step+=1
				6:
					if move_toward_point(Vector2(3.25,389.),true):
						wide_enemy_saved=wide_state.encounters.get(&"freight",false) and not wide.bots.has(&"freight")
						print("EXPANSE_PROGRESS bridge_south loads=",wide.loads," released=",wide.releases," ticks=",wide_frames)
						wide_stage+=1
		12:
			if move_toward_point(Vector2(3.25,480.3),true):
				wide_stage+=1
		13:
			if move_toward_point(Vector2(3.25,525.0),true): wide_stage+=1
		14:
			match wide_annex_step:
				0:
					if move_toward_point(Vector2(-25.15,535.06),true):
						interact()
						if wide_state.checkpoint==&"glassline":
							wide_checkpoint_verified=true
							wide_annex_step+=1
				1:
					if move_toward_point(Vector2(-38.02,540.74)): wide_annex_step+=1
				2:
					if move_toward_point(Vector2(-38.02,560.01),true):
						wide_annex_walk=true
						wide_stage=15 if wide_profile else 18
		15:
			if move_toward_point(Vector2(3.25,558.1),true): wide_stage+=1
		16:
			if move_toward_point(Vector2(3.25,848.00),true):
				print("EXPANSE_PROGRESS outskirts loads=",wide.loads," released=",wide.releases," ticks=",wide_frames)
				wide_stage+=1
		17:
			if move_toward_point(Vector2(195.25,848.00),true): wide_stage+=1
		18:
			if wide_profile and wide_profile_leg<4:
				var route:=[Vector2(195.25,380.),Vector2(195.25,848.),Vector2(3.25,848.),Vector2(3.25,482.)]
				if move_toward_point(route[wide_profile_leg],true):
					print("EXPANSE_PROGRESS lap=",wide_profile_leg+1," loads=",wide.loads," released=",wide.releases," resident=",wide.current.size()," nodes=",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," tracked_bytes=",OS.get_static_memory_usage()," ticks=",wide_frames)
					wide_profile_leg+=1
				return
			set_waypoint(Vector2(3.25,480.0))
			runner.position=Vector3(-788,-5,1300)
			runner.velocity=Vector3.ZERO
			wide_stage+=1
		19:
			if runner.position.distance_to(WIDE.HUBS.glassline.checkpoint)>.17 or recovery_count!=1:
				fail_wide("checkpoint recovery failed")
				return
			var generated:=WIDE.parcels(Vector2i(4,9),wide.chunk_size)
			var deterministic:bool=not generated.is_empty() and generated==WIDE.parcels(Vector2i(4,9),wide.chunk_size) and generated!=WIDE.parcels(Vector2i(4,10),wide.chunk_size)
			var disk:=OS.get_temp_dir().path_join("echo3g-world-"+str(OS.get_process_id())+".cfg")
			var stored:=WIDE_STATE.new()
			var disk_ok:=save.write(config,disk)==OK
			stored.restore(save.read(disk))
			DirAccess.remove_absolute(disk)
			var persisted:bool=disk_ok and stored.checkpoint==&"glassline" and int(stored.hubs.get(&"freight",0))==2 and stored.waypoint==Vector2(3.25,480.) and stored.visited.size()>4 and stored.encounters.get(&"freight",false)
			hud.city_map.set_mode(true)
			var origin:Vector2=hud.city_map.unproject(Vector2(110,114))
			hud.city_map.magnify(2.,Vector2(110,114))
			var map_ok:bool=hud.city_map.zoom>1. and hud.city_map.unproject(Vector2(110,114)).distance_to(origin)<.1
			var success:bool=map_ok and wide_crossed and wide_room_verified and wide_checkpoint_verified and wide_pump_walk and wide_annex_walk and deterministic and persisted and wide_floor_faults==0 and wide_tunnel_depth< -2.2 and wide_enemy_saved and wide.releases>10 and wide.peak_active<=wide.ACTIVE_LIMIT
			print("PHASE3G_EXPANSE completed=",success," ticks=",wide_frames," visits=",stored.visited.size()," loads=",wide.loads," releases=",wide.releases," peak=",wide.peak_active," floor_faults=",wide_floor_faults," culvert_depth=",wide_tunnel_depth," enemy_saved=",wide_enemy_saved," facilities=",wide_room_verified and wide_pump_walk and wide_annex_walk," build_peak_ms=",wide.build_peak_ms," update_peak_ms=",wide.update_peak_ms," latency_peak_ms=",wide.load_latency_peak_ms," persisted=",persisted," deterministic=",deterministic," map=",map_ok)
			get_tree().quit(0 if success else 17)

func test_west_link()->void:
	wide_frames+=1
	if wide_stage==0:
		streamer.ready_at(&"residential",Vector3(-34.0,.05,35.))
		runner.position=Vector3(-34.0,.05,36.0)
		runner.velocity=Vector3.ZERO
		wide_stage=1
	else:
		wide_floor_faults+=int(runner.position.y<-.18)
		if move_toward_point(Vector2(-34.0,78.1),true):
			var front_ok:=zone==&"southgrid"
			wide_stage=2 if front_ok else 1
		if wide_stage==2:
			var good:=wide_floor_faults==0 and recovery_count==0
			print("PHASE3G_WEST completed=",good," floor_faults=",wide_floor_faults," ticks=",wide_frames)
			get_tree().quit(0 if good else 18)
	if wide_frames>1300: fail_wide("Lantern path")

func fail_wide(reason:String)->void:
	push_error("Expanse: %s; step=%d position=%s visits=%d" % [reason,wide_stage,runner.position,wide_state.visited.size()])
	get_tree().quit(17)

func test_vehicle()->void:
	vehicle_ticks+=1
	if vehicle_ticks>9900:
		fail_vehicle("route stalled")
		return
	var bike:CharacterBody3D=fleet.traffic[&"bike"]
	var suv:CharacterBody3D=fleet.traffic[&"suv"]
	match vehicle_step:
		0:
			if vehicle_ticks<10: return
			bike.position=Vector3(3.25,.04,116.)
			runner.position=Vector3(2.01,.05,116.)
			interact()
			if fleet.current!=bike or fleet.blend_target!=bike.view or runner.collision_layer!=0:
				fail_vehicle("cannot enter motorcycle")
				return
			fleet.test_axes=Vector2(0,-1)
			vehicle_step+=1
		1:
			if bike.speed>=11.:
				vehicle_init_yaw=bike.rotation.y
				fleet.test_axes=Vector2(.67,-.8)
				vehicle_measure=vehicle_ticks
				vehicle_step+=1
		2:
			if vehicle_ticks-vehicle_measure>21:
				if absf(angle_difference(bike.rotation.y,vehicle_init_yaw))<.12:
					fail_vehicle("steering failed")
					return
				fleet.test_axes=Vector2.ZERO
				fleet.test_brake=true
				vehicle_step+=1
		3:
			if absf(bike.speed)<.30:
				fleet.test_brake=false
				fleet.test_axes=Vector2(0,1)
				vehicle_step+=1
		4:
			if bike.speed< -3.:
				fleet.test_axes=Vector2.ZERO
				fleet.test_brake=true
				vehicle_step+=1
		5:
			if absf(bike.speed)>.20: return
			fleet.test_brake=false
			bike.position=Vector3(3.25,.03,160.)
			bike.rotation.y=PI
			bike.velocity=Vector3.ZERO
			test_vehicle_obstacles=Node3D.new()
			add_child(test_vehicle_obstacles)
			for offset in [Vector3(1.0,.93,0),Vector3(-1.0,.93,0),Vector3(0,.93,-1.85)]:
				block(bike.position+offset,Vector3(.50,1.86,1.15) if offset.z==0. else Vector3(1.45,1.86,.46),"steel",true,test_vehicle_obstacles)
			vehicle_measure=vehicle_ticks
			vehicle_step+=1
		6:
			if vehicle_ticks-vehicle_measure<6: return
			if fleet.exit():
				fail_vehicle("unsafe exit through obstruction")
				return
			test_vehicle_obstacles.queue_free()
			vehicle_measure=vehicle_ticks
			vehicle_step+=1
		7:
			if vehicle_ticks-vehicle_measure<5: return
			if not fleet.exit() or fleet.blend_target!=runner.view or runner.collision_layer!=2:
				fail_vehicle("cannot dismount safely")
				return
			fleet.enter(bike)
			test_vehicle_obstacles=Node3D.new()
			add_child(test_vehicle_obstacles)
			block(bike.position+Vector3(0,.96,8.2),Vector3(4.0,1.92,.66),"steel",true,test_vehicle_obstacles)
			fleet.test_axes=Vector2(0,-1)
			vehicle_step+=1
		8:
			if bike.condition>=100.: return
			if bike.position.z>168.3:
				fail_vehicle("physics drove through collider")
				return
			test_vehicle_obstacles.queue_free()
			bike.position=Vector3(-80,-7,415.0)
			vehicle_step+=1
		9:
			if not FLEET.WIDE.valid(bike.position) or absf(bike.speed)>1.:
				fail_vehicle("invalid vehicle recovery")
				return
			bike.position=Vector3(3.25,.04,65.)
			bike.rotation.y=PI
			bike.velocity=Vector3.ZERO
			fleet.test_axes=Vector2(0,-1)
			vehicle_step+=1
		10:
			vehicle_top_speed=maxf(vehicle_top_speed,bike.speed)
			if bike.speed>27. and (fleet.rider.phase!=FLEET.POSE.Phase.FAST or fleet.rider.contact_error(bike,&"Seat")>.035):
				fail_vehicle("high-speed riding lost its seated pose")
				return
			if bike.position.z>74. and bike.position.z<81. and zone==&"southgrid": vehicle_transit=true
			if bike.position.z>395. and bike.position.z<454.: vehicle_bridge_speed=maxf(vehicle_bridge_speed,bike.speed)
			if bike.position.y<-.14: vehicle_floors+=1
			if bike.position.z>(930. if vehicle_profile else 521.):
				fleet.test_axes=Vector2.ZERO
				fleet.test_brake=true
				vehicle_step+=1
		11:
			if absf(bike.speed)>.20: return
			fleet.test_brake=false
			if not fleet.exit():
				fail_vehicle("bridge route exit failed")
				return
			suv.position=Vector3(195.25,.04,920. if vehicle_profile else 525.)
			suv.rotation.y=0.
			runner.position=suv.position+Vector3(1.66,.03,0)
			interact()
			if fleet.current!=suv or runner.suit.get_parent()!=suv.sprung:
				fail_vehicle("SUV entry failed")
				return
			fleet.test_axes=Vector2(0,-1)
			vehicle_step+=1
		12:
			vehicle_suv_speed=maxf(vehicle_suv_speed,suv.speed)
			if suv.position.y<-.14: vehicle_floors+=1
			if suv.position.z<375.:
				fleet.test_axes=Vector2.ZERO
				fleet.test_brake=true
				vehicle_step+=1
		13:
			if absf(suv.speed)>.20: return
			fleet.test_brake=false
			if not fleet.exit():
				fail_vehicle("SUV exit failed")
				return
			runner.position=FLEET.DISPATCH
			suv.position=FLEET.DISPATCH+Vector3(3.2,0,2.)
			fleet.interact()
			suv.position=FLEET.DELIVERY+Vector3(2.,0,2.3)
			runner.position=FLEET.DELIVERY+Vector3(-2.,0,1.80)
			fleet.interact()
			fleet.save_state()
			var path:=OS.get_temp_dir().path_join("echo3h-vehicle-"+str(OS.get_process_id())+".cfg")
			var saved:=save.write(config,path)==OK
			var copy:ConfigFile=save.read(path)
			DirAccess.remove_absolute(path)
			var stored:Dictionary=copy.get_value("Vehicles","Fleet",{})
			var drive_state:Dictionary=stored.get(&"bike",{})
			var progression:bool=int(copy.get_value("Vehicles","Delivery",0))==2 and int(copy.get_value("Vehicles","RepairParts",0))==2 and copy.get_value("Vehicles","CargoVehicle","")==&"suv"
			var good:bool=saved and progression and bool(drive_state.get("livery",false)) and float(drive_state.get("energy",100.))<100. and vehicle_top_speed>=28.9 and vehicle_bridge_speed>=28.9 and vehicle_suv_speed>=24.9 and vehicle_floors==0 and vehicle_transit and wide.forward_requests>0 and wide.peak_active<=wide.ACTIVE_LIMIT
			print("PHASE3H_VEHICLE completed=",good," ticks=",vehicle_ticks," bike_kph=",vehicle_top_speed*3.6," bridge_kph=",vehicle_bridge_speed*3.6," suv_kph=",vehicle_suv_speed*3.6," floor_faults=",vehicle_floors," district_seam=",vehicle_transit," prefetch=",wide.forward_requests," peak_chunks=",wide.peak_active," releases=",wide.releases," bike_queries=",bike.collision_checks," suv_queries=",suv.collision_checks," controller_peak_us=",maxi(bike.physics_peak_us,suv.physics_peak_us)," stream_peak_ms=",wide.update_peak_ms," delivery=",progression)
			get_tree().quit(0 if good else 29)

func test_vehicle_range()->void:
	vehicle_ticks+=1
	if vehicle_ticks<15: return
	var bike:CharacterBody3D=fleet.traffic[&"bike"]
	var suv:CharacterBody3D=fleet.traffic[&"suv"]
	if vehicle_step==0:
		if save_enabled or not fleet.practice or runner.position.distance_to(bike.position)>4.1 or runner.position.distance_to(suv.position)>4.1:
			fail_vehicle("practice initialization")
			return
		runner.position=bike.position+Vector3(-1.3,0,.2)
		interact()
		if fleet.current!=bike:
			fail_vehicle("practice motorcycle entry")
			return
		vehicle_step=1
	elif vehicle_step==1:
		if not fleet.exit():
			fail_vehicle("practice motorcycle exit")
			return
		runner.position=suv.position+Vector3(1.4,0,.1)
		interact()
		var good:bool=fleet.current==suv and not config.has_section("Vehicles")
		print("PHASE3H_RANGE completed=",good," save_isolated=",not config.has_section("Vehicles"))
		get_tree().quit(0 if good else 31)

func fail_vehicle(message:String)->void:
	push_error("Vehicle test "+message+" step="+str(vehicle_step)+" at="+str(runner.position))
	get_tree().quit(29)

func capture_review() -> void:
	if DisplayServer.get_name()=="headless":
		get_tree().quit(5)
		return
	if capture_expanse:
		wide.build_hub(&"freight")
		wide.build_hub(&"glassline")
		var screens:Dictionary={
			"freight":[Vector3(24.,.05,139.),PI+.10],
			"floodline":[Vector3(3.6,.05,387.),PI],
			"glassline":[Vector3(-32.,.05,535.),PI+.26],
		}
		var count:=0
		for name:String in screens:
			var start:Vector3=screens[name][0]
			runner.position=start
			runner.yaw=screens[name][1]
			runner.pitch=-.10
			for frame in range(55):
				wide.update(start,1./60.)
				await RenderingServer.frame_post_draw
			var path:=OS.get_temp_dir().path_join("echo-city-phase3g-"+name+".png")
			if get_viewport().get_texture().get_image().save_png(path)==OK: count+=1
		print("EXPANSE_CAPTURE files=",count)
		get_tree().quit(0 if count==3 else 5)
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
