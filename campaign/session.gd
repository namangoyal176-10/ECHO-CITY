extends RefCounted

const PROGRESS = preload("res://campaign/progress.gd")
const CITY = preload("res://world/city_layout.gd")
const RELAY = preload("res://missions/dead_channel.gd")
const BLACKOUT = preload("res://missions/operation_blackout.gd")
const SAFEHOUSE := Vector3(0.,.60,5.20)
const TRAINING_START := Vector3(0.,.05,11.4)
const SURVIVOR := Vector3(-44.4,-2.62,8.35)
const TRANSMITTER := Vector3(-48.,-2.00,7.91)
const BREAKERS := [Vector3(17.,.66,41.3),Vector3(18.,.66,41.3),Vector3(19.,.66,41.3)]
const SEQUENCE := [1,2,0]
const WALK := 1
const LOOK := 2
const JUMP := 4
const SPRINT := 8
const MAP := 16
const PULSE := 32
const ALL_CHECKS := WALK | LOOK | JUMP | SPRINT | MAP | PULSE
const CALIBRATOR := Vector3(.65,1.02,5.45)

var state := PROGRESS.new()
var id := 0
var replay := false
var done := false
var start_here := false
var tutorial_distance := 0.
var sprint_time := 0.
var initial_look := Vector2.ZERO
var training_marker: Label3D
var world: Node3D
var operation:Node3D
const CHAPTER=preload("res://campaign/chapter_one.gd")

func install(city: Node3D, options: Dictionary) -> void:
	world = city
	state.load_from(city.config, city.save_path==PROGRESS.SAVE.PATH)
	replay = bool(options.get("replay",false))
	start_here = bool(options.get("start",false)) or replay
	id = int(options.get("level",0))
	if id > 0 and not state.available(id): id = 0
	operation=CHAPTER.new()
	operation.prepare(world,self)
	if id == 4 and not replay and int(city.config.get_value("City","Market",0)) >= 2: state.routing=3
	if replay:
		match id:
			1: state.tutorial_checks = 0
			2: city.config.set_value("Progress","DeadChannel",0)
			3:
				city.config.set_value("Progress","Blackout",0)
				city.config.set_value("Progress","SentinelDisrupted",false)
			4:
				city.config.set_value("City","Market",0)
				state.routing=0
			5:
				city.config.set_value("City","Shelter",0)
				state.rescue=0

func spawn_override() -> Vector3:
	if id>=6: return operation.spawn()
	if id == 1 and state.tutorial_checks & WALK == 0: return TRAINING_START
	if id == 1: return Vector3(0.,.05,7.4)
	if not start_here: return Vector3.INF
	match id:
		2,3: return Vector3(0.,.05,6.1)
		4: return CITY.MARKET_CHECKPOINT
		5: return CITY.HOME_CHECKPOINT
	return Vector3.INF

func persist() -> void:
	if world.save_enabled and not replay:
		state.store()
		world.write_progress()

func tick(dt: float) -> void:
	if not done: operation.tick(dt)
	if id == 0 or done: return
	if id == 1 and not world.mounted():
		var actual: Vector3 = world.runner.get_real_velocity()
		var pace := Vector2(actual.x,actual.z).length()
		tutorial_distance += pace*dt
		if tutorial_distance > 1.9: mark_check(WALK)
		var yaw: float = world.runner.yaw
		if absf(angle_difference(initial_look.x,yaw)) > .19 or absf(initial_look.y-world.runner.pitch) > .16: mark_check(LOOK)
		if world.runner.velocity.y > 3.: mark_check(JUMP)
		if world.runner.sprint and pace>4.35:
			sprint_time+=dt
			if sprint_time>.28: mark_check(SPRINT)
	if id == 2 and world.mission.phase == RELAY.Phase.COMPLETE: finish()
	if id == 3 and world.blackout.phase == BLACKOUT.Phase.COMPLETE: finish()
	if id == 4 and world.city_progress.market == 3 and state.routing == 3: finish()

func finish() -> void:
	if done or id < 1: return
	if not replay and not state.award(id): return
	done = true
	if not replay and id==7: world.fleet.mission_service()
	persist()
	world.mission_finished.emit(id,replay)

func goal() -> Vector3:
	if id>=6: return operation.goal()
	match id:
		1: return SAFEHOUSE
		2:
			return [RELAY.DESK,RELAY.CACHE,world.guard.position,RELAY.OUTSIDE,Vector3.ZERO][world.mission.phase]
		3:
			return [BLACKOUT.LOCKER,world.sentinel.position if world.sentinel!=null else BLACKOUT.LOCKER,
				BLACKOUT.MODULE,BLACKOUT.EXTRACTION,Vector3.ZERO][world.blackout.phase]
		4:
			return CITY.MARKET_PANEL if puzzle_active() else world.city_progress.destinations(&"market")
		5:
			if world.city_progress.home < 3: return world.city_progress.destinations(&"residential")
			return SURVIVOR if state.rescue == 0 else TRANSMITTER
	return Vector3.ZERO

func heading() -> String:
	if id>=6: return operation.heading()
	match id:
		1: return training_instruction(OS.has_feature("mobile"))
		2: return world.mission.objective()
		3: return world.blackout.objective()
		4:
			if puzzle_active(): return "Route depot power · COOLANT → DATA → UPLINK   [%d / 3]" % state.routing
			if world.city_progress.market == 1: return "Follow the fuse log to the three breakers at the depot console."
			return world.city_progress.objective(&"market")
		5:
			if world.city_progress.home < 3: return world.city_progress.objective(&"residential")
			return "Meet Imani Vale inside the shelter." if state.rescue == 0 else "Install the reserve cell in the shelter transmitter."
	return ""

func puzzle_active() -> bool:
	return id == 4 and world.city_progress.market == 1 and state.routing < 3

func switch_at(at: Vector3) -> int:
	var closest := .84
	var result := -1
	for index in range(BREAKERS.size()):
		var distance: float = at.distance_to(BREAKERS[index])
		if distance < closest:
			result = index
			closest = distance
	return result

func prompt(at: Vector3) -> String:
	if id>=6: return operation.prompt(at)
	if id == 1 and at.distance_to(SAFEHOUSE) < 1.35:
		return "Answer Vale's transmission" if state.tutorial_checks==ALL_CHECKS else "Check the tutorial instructions"
	if puzzle_active():
		var index := switch_at(at)
		if index >= 0: return "Toggle "+["UPLINK","COOLANT","DATA"][index]
		if at.distance_to(CITY.MARKET_PANEL) < 1.3: return "Read breaker routing clue"
	if id == 5 and world.city_progress.home == 3:
		if state.rescue == 0 and at.distance_to(SURVIVOR+Vector3.UP*.6) < 1.4: return "Talk to Imani Vale"
		if state.rescue == 1 and at.distance_to(TRANSMITTER) < 1.3: return "Install reserve cell and transmit"
	return ""

func use(at: Vector3) -> bool:
	if id>=6: return operation.interact(at)
	if prompt(at).is_empty(): return false
	match id:
		1:
			if state.tutorial_checks!=ALL_CHECKS:
				world.hud.flash(training_instruction(OS.has_feature("mobile")))
				return true
			world.checkpoint_reached = true
			world.save_exploration()
			finish()
		4:
			var index := switch_at(at)
			if index < 0:
				world.hud.flash("FUSE LOG / Stabilize COOLANT, bring DATA online, then open the UPLINK.")
			elif index != SEQUENCE[state.routing]:
				state.routing = 0
				world.hud.flash("Breaker tripped. Reset to COOLANT → DATA → UPLINK.")
				persist()
			else:
				state.routing += 1
				if state.routing == 3:
					world.city_progress.use(&"market",CITY.MARKET_PANEL)
					world.save_city()
					world.hud.flash("Archive power restored. Take the ramp to the upper walkway.")
				else:
					world.hud.flash("%s online. %d of 3 breakers routed." % [["UPLINK","COOLANT","DATA"][index],state.routing])
				persist()
		5:
			if state.rescue == 0:
				state.rescue = 1
				world.hud.flash("IMANI VALE / Eleven people made it down. Put that reserve cell in the transmitter so rescue can find us.")
				persist()
			else:
				state.rescue = 2
				world.hud.flash("RESCUE CONTROL / Beacon received. Keep everyone below the street.")
				finish()
	world.audio.play_at(&"reward",at)
	return true

func setup_training() -> void:
	initial_look=Vector2(world.runner.yaw,world.runner.pitch)
	world.block(CALIBRATOR-Vector3.UP*.55,Vector3(.21,.94,.20),"steel")
	world.block(CALIBRATOR,Vector3(.23,.17,.21),"cyan")
	training_marker=Label3D.new()
	training_marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	training_marker.font_size=34
	training_marker.pixel_size=.006
	training_marker.outline_size=7
	training_marker.modulate=Color("#91ffdf")
	training_marker.position=SAFEHOUSE+Vector3.UP*1.35
	world.add_child(training_marker)
	draw_marker()

func draw_marker() -> void:
	if not is_instance_valid(training_marker): return
	training_marker.text="◆  RELAY SAFEHOUSE  ·  %d m" % roundi(world.runner.position.distance_to(SAFEHOUSE))

func mark_check(step: int) -> void:
	if id!=1 or done or (state.tutorial_checks & step)!=0: return
	state.tutorial_checks|=step
	persist()

func note_map() -> void:
	mark_check(MAP)

func try_training_pulse() -> bool:
	if id!=1 or (state.tutorial_checks & PULSE)!=0 or world.runner.position.distance_to(CALIBRATOR)>4.15: return false
	var from: Vector3=world.runner.global_position+Vector3.UP*1.35
	if not world.guard.clear_line(from,CALIBRATOR): return false
	mark_check(PULSE)
	world.emitter.flash(from,CALIBRATOR)
	world.audio.play_at(&"pulse",from)
	world.hud.flash("VALE / Pulse calibration received.")
	return true

func training_instruction(mobile: bool) -> String:
	var controls: Array = [
		[WALK,"WASD · Move along the street","Left stick · Move along the street"],
		[LOOK,"Mouse · Look around","Drag right side · Look around"],
		[JUMP,"Space · Jump","JUMP · Jump"],
		[SPRINT,"Shift + move · Sprint","Push the move stick fully · Sprint"],
		[MAP,"M · Open the map. Click to place a pin.","MAP · Open the map. Tap to place a pin."],
		[PULSE,"Q near the cyan safehouse · Calibrate Suit Pulse","PULSE near the cyan safehouse · Calibrate Suit Pulse"],
	]
	for step in controls:
		if state.tutorial_checks & int(step[0])==0: return "%s   /   %s" % [step[2] if mobile else step[1],"SET to skip" if mobile else "F2 to skip"]
	return "USE · Answer Vale at the safehouse" if mobile else "E · Answer Vale at the safehouse"

func decorate(section: Node3D, zone: StringName) -> void:
	if zone == &"market" and id == 4:
		for index in range(BREAKERS.size()):
			var at: Vector3 = BREAKERS[index]
			world.kit("Prop_AccessPoint",at-Vector3.UP*.23,Vector3(.31,.74,.30),0.,section)
			world.marker(["UPLINK","COOLANT","DATA"][index],at+Vector3.UP*.62,Color("#a6f3df"),18,0.,section)
	if zone == &"residential" and id == 5:
		var vale: Node3D = load("res://assets/marine.glb").instantiate()
		section.add_child(vale)
		vale.position = SURVIVOR
		vale.scale = Vector3.ONE*.86
		vale.rotation.y = .6
		var player: AnimationPlayer = vale.find_children("*","AnimationPlayer",true,false).front()
		player.play("walk")
		player.seek(.14,true)
		player.pause()
		world.marker("IMANI VALE",SURVIVOR+Vector3.UP*1.83,Color("#ffd49b"),19,0.,section)
		world.kit("Prop_Computer",TRANSMITTER,Vector3(.52,1.02,.44),0.,section)
		world.marker("RESCUE TRANSMITTER",TRANSMITTER+Vector3.UP*.82,Color("#7cf1e0"),18,0.,section)
