extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const WIDE=preload("res://world/expanse_layout.gd")
const ROAD=preload("res://world/relay_patrol.gd")
const BOARD=preload("res://campaign/dispatch_board.gd")
const SAVE=preload("res://save/phase_one_save.gd")
const PROGRESS=preload("res://campaign/progress.gd")
const ARMORY=preload("res://weapons/energy_armory.gd")
const SCREEN=preload("res://ui/city_map.gd")
const PAD=preload("res://mobile/touch_pad.gd")
var profile:=OS.get_temp_dir().path_join("echo9c-%d.cfg" % OS.get_process_id())
var city:Node3D
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	if ok: return
	failures+=1
	push_error("Phase 9C: "+label)

func steps(count:int) -> void:
	for frame in count: await physics_frame

func button_named(at:Node,message:String) -> Button:
	if at is Button and at.text==message: return at
	for child in at.get_children():
		var found:=button_named(child,message)
		if found!=null: return found
	return null

func walk(point:Vector2) -> void:
	for tick in 240:
		if city.move_toward_point(point): return
		await physics_frame
	check(false,"walk reaches %s (at %s)" % [point,city.runner.position])

func map_and_controls() -> void:
	var chart:=SCREEN.new()
	root.add_child(chart)
	chart.rotate_minimap=true
	chart.heading=.82
	var point:=Vector2(9.,11.)
	check(chart.unproject(chart.project_point(point)).distance_to(point)<.01,"rotated map projection reversible")
	chart.set_mode(true)
	var cursor:=Vector2(275.,238.)
	var original:=chart.unproject(cursor)
	chart.magnify(1.5,cursor)
	check(chart.unproject(cursor).distance_to(original)<.01,"zoom anchors the intended map location")
	chart.visits={"0,4":true}
	chart.update_parcels()
	check(chart.visited_parcels.has("0,4"),"map uses discovered world parcels")
	chart.queue_free()
	var pad:=PAD.new()
	pad.armed=true
	pad.recovery=true
	pad.layout(Rect2(0,0,960,540))
	var item:Rect2=pad.buttons[&"field_cell"].rect
	check(not item.intersects(pad.buttons[&"shoot"].rect),"health control distinct from fire")
	var received:Array[StringName]=[]
	pad.action_pressed.connect(func(action:StringName): received.append(action))
	var touch:=InputEventScreenTouch.new()
	touch.index=6
	touch.position=item.get_center()
	touch.pressed=true
	check(pad.input_event(touch) and &"field_cell" in received,"health button dispatches its action")
	pad.mode=&"drive"
	pad.layout(Rect2(0,0,960,540))
	check(not pad.buttons.has(&"field_cell"),"health control hidden while driving")
	pad.free()

func upgrades() -> void:
	var fixture:=ConfigFile.new()
	fixture.set_value("Campaign","Completed",3)
	fixture.set_value("Campaign","XP",425)
	fixture.set_value("Campaign","Salvage",5)
	var progress:=PROGRESS.new()
	progress.load_from(fixture)
	check(progress.player_level()==3 and progress.pulse_tier==0,"legacy progress loads with default upgrades")
	check(progress.upgrade_pulse() and progress.calibrate_weapon(1),"earned salvage purchases actual upgrades")
	check(not progress.calibrate_weapon(1) and not progress.upgrade_pulse() and progress.salvage==0,"no duplicate or unfunded purchases")
	check(SAVE.new().write(fixture,profile)==OK,"write upgraded version of legacy fixture")
	var again:=PROGRESS.new()
	again.load_from(SAVE.new().read(profile))
	check(again.pulse_tier==1 and again.calibrated_weapons==2 and again.completed==3,"save roundtrip preserves upgrades and chapter progress")
	check(ARMORY.damage(1,false,again.calibrated_weapons)>ARMORY.DAMAGE[1] and ARMORY.damage(0,false,again.calibrated_weapons)==ARMORY.DAMAGE[0],"weapon calibration affects selected weapon only")

func run() -> void:
	map_and_controls()
	var shell:Node=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=profile
	shell.menu.refresh("home")
	check(shell.world==null and button_named(shell.menu,"Start Game")!=null,"fresh cold launch opens playable lobby")
	shell.menu.show_page("missions")
	check(button_named(shell.menu,"Start Mission")!=null,"fresh player sees campaign start on dispatch board")
	var track:=button_named(shell.menu,"Track in Free Roam")
	check(track!=null,"dispatch board exposes Free Roam tracking button")
	if track==null:
		quit(1)
		return
	track.pressed.emit()
	await steps(18)
	city=shell.world
	check(city!=null and city.free_roam and city.tracked_activity==ROAD.KEY,"tracking opens actual Free Roam at the introductory contract")
	if city==null or city.road_patrol==null:
		quit(1)
		return
	check(city.road_patrol.unit!=null and city.road_patrol.unit.attack_count==0,"live patrol exists without firing into safehouse")
	check(not city.guard.pursuit_limits.has_point(Vector2(city.runner.position.x,city.runner.position.z)),"legacy guard also excludes Free Roam spawn")
	check(city.hud.city_map.activities.has(ROAD.KEY) and city.hud.city_map.hostile_area==ROAD.LIMITS,"map shows the live contract boundary")
	for job:Dictionary in BOARD.JOBS:
		check(city.activity_markers().has(job.id),"board contract maps to a playable activity: "+str(job.id))
	city.runner.automated=true
	await walk(Vector2(0.,16.15))
	await walk(Vector2(3.28,16.75))
	await walk(Vector2(3.25,21.))
	var unit:Node3D=city.road_patrol.unit
	await steps(170)
	check(unit.attack_count>0,"Sentinel discovers and attacks the approaching player")
	check(city.fire(),"Raven can disrupt the actual patrol with Pulse")
	check(unit.disrupted>0.,"Pulse applies to the Sentinel")
	check(city.choose_weapon(1),"Free Roam issues INFERNO")
	for shot in 4:
		if unit.defeated: break
		city.shoot_at(unit.eye())
		await steps(34)
	check(unit.defeated and city.road_patrol.cleared,"real projectile hits defeat the Sentinel")
	var roam:String=city.save_path
	var progress:=PROGRESS.new()
	progress.load_from(SAVE.new().read(roam))
	check(progress.collected.has(ROAD.KEY) and progress.xp==20 and progress.salvage==1,"exact one-shot patrol reward recorded")
	check(not FileAccess.file_exists(profile),"Free Roam never writes fresh campaign file")
	shell.open_home()
	shell.dispatch(ROAD.KEY)
	await steps(15)
	check(shell.world.road_patrol.cleared and shell.world.road_patrol.unit==null,"completed patrol stays cleared on relaunch")
	city=shell.world
	var hub:Vector3=WIDE.HUBS[&"freight"].door
	city.runner.position=hub+Vector3(0,.1,-9.)
	await steps(54)
	check(city.wide.bots.has(&"freight"),"Freight Titan spawns when a profile resumes inside the former minimum radius")
	shell.queue_free()
	await process_frame
	upgrades()
	DirAccess.remove_absolute(profile)
	DirAccess.remove_absolute(roam)
	print("PHASE9C_DISCOVERY completed=%s faults=%d" % [str(failures==0),failures])
	quit(int(failures>0))
