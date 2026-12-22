extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const SCREEN=preload("res://ui/city_map.gd")
const WORLD=preload("res://exchange.tscn")
const PAD=preload("res://mobile/touch_pad.gd")
const SAVE=preload("res://save/phase_one_save.gd")
const MOTORS=preload("res://vehicles/fleet.gd")
var path:=OS.get_temp_dir().path_join("echo9b-%d.cfg" % OS.get_process_id())
var city:Node3D
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func expect(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		push_error("Phase 9B: "+label)

func steps(count:int) -> void:
	for frame in count: await physics_frame

func panel_geometry() -> void:
	var chart:=SCREEN.new()
	var pad:=PAD.new()
	root.add_child(chart)
	root.add_child(pad)
	for extent in [Vector2(1280,720),Vector2(1600,720),Vector2(1920,840),Vector2(1024,768),Vector2(960,540)]:
		var safe:=PAD.safe_view(extent,extent,Rect2(Vector2(42.,12.),extent-Vector2(66.,32.)))
		for mode in [&"foot",&"drive",&"map"]:
			pad.mode=mode
			pad.armed=true
			pad.context=true
			pad.layout(safe)
			chart.set_mode(mode==&"map")
			chart.place_mobile(safe,pad.rail_end)
			expect(safe.encloses(chart.get_rect()),"map stays in safe area")
			for item in pad.buttons.values():
				expect(not item.rect.intersects(chart.get_rect()),"map and controls occupy separate space")
	chart.queue_free()
	pad.queue_free()

func open(mode:String,level:=0) -> void:
	if is_instance_valid(city):
		city.queue_free()
		await process_frame
	city=WORLD.instantiate()
	city.launch_options={"mode":mode,"path":path,"level":level,"touch_test":true}
	root.add_child(city)
	await steps(8)

func press(action:StringName,index:int,pressed:bool) -> void:
	var pad:Control=city.hud.mobile_pad
	expect(pad.buttons.has(action),"visible touch action "+action)
	if not pad.buttons.has(action): return
	var touch:=InputEventScreenTouch.new()
	touch.index=index
	touch.position=pad.buttons[action].rect.get_center()
	touch.pressed=pressed
	city._input(touch)

func tap(action:StringName,index:=7) -> void:
	press(action,index,true)
	press(action,index,false)
	await steps(8)

func drive(kind:StringName) -> void:
	var ride:CharacterBody3D=city.fleet.traffic[kind]
	expect(city.fleet.licensed(kind),"mode immediately permits "+kind)
	city.runner.position=ride.position+Vector3(0,0,1.30)
	city.runner.velocity=Vector3.ZERO
	await steps(16)
	await tap(&"interact")
	expect(city.fleet.current==ride,"USE mounts "+kind)
	if city.fleet.current!=ride: return
	var yaw:=ride.rotation.y
	press(&"move_up",2,true)
	press(&"move_left",3,true)
	await steps(33)
	expect(ride.speed>1. and absf(angle_difference(yaw,ride.rotation.y))>.03,"touch throttles and steers "+kind)
	press(&"move_up",2,false)
	press(&"move_left",3,false)
	press(&"handbrake",4,true)
	await steps(42)
	press(&"handbrake",4,false)
	expect(absf(ride.speed)<1.,"handbrake stops "+kind)
	await tap(&"vehicle_camera")
	expect(ride.view_mode==1,"Close exterior view")
	await tap(&"vehicle_camera")
	expect(ride.view_mode==0,"cycles back to Chase")
	await tap(&"interact")
	expect(not city.mounted(),"EXIT dismounts "+kind)

func run() -> void:
	var shell:Node=SHELL.instantiate()
	expect(shell.startup_route(PackedStringArray(["--fullscreen","--rendering-driver","vulkan"]),true)=="menu","Android ignores launcher flags")
	expect(shell.startup_route(PackedStringArray(["--smoke"]),true)=="menu","Android ignores desktop regression flags")
	expect(shell.startup_route(PackedStringArray(["--smoke"]),false)=="review","desktop test routing preserved")
	expect(shell.startup_route(PackedStringArray(["--vehicle-practice"]),false)=="vehicle","desktop direct practice preserved")
	root.add_child(shell)
	expect(is_instance_valid(shell.menu) and shell.world==null,"actual shell cold launch shows menu")
	var profile:=ConfigFile.new()
	profile.set_value("Campaign","Completed",2)
	profile.set_value("Campaign","XP",250)
	profile.set_value("Exploration","UplinkCheckpoint",true)
	expect(SAVE.new().write(profile,path)==OK,"save fixture")
	shell.profile=path
	shell.menu.refresh("home")
	shell.menu.show_page("continue")
	await steps(12)
	expect(shell.world!=null and shell.world.save_path==path and shell.world.campaign.id==3 and shell.world.campaign.state.xp==250,"Continue loads existing profile and next mission")
	shell.queue_free()
	await process_frame
	panel_geometry()
	await open("story",2)
	expect(not city.fleet.licensed(&"bike") and not city.fleet.licensed(&"suv"),"campaign unlocks remain active")
	await open("vehicle")
	await drive(&"bike")
	await drive(&"suv")
	await open("free")
	await drive(&"bike")
	await drive(&"suv")
	var before:int=city.armory.cells[0]
	await tap(&"shoot")
	expect(city.armory.cells[0]<before,"quick fire tap survives release before physics tick")
	await tap(&"aim")
	expect(city.aiming_toggle,"AIM toggles")
	await tap(&"swap")
	expect(city.armory.slot==1,"SWAP changes equipped weapon")
	city.armory.cells[1]=1
	await tap(&"reload")
	expect(city.armory.reload_left>0.,"LOAD starts weapon reload")
	expect(not city.diagnostics.enabled,"diagnostics default off")
	city.request_action(&"diagnostics")
	city.set_session_suspended(true)
	city.set_session_suspended(false)
	city.update_diagnostics()
	var report:Dictionary=JSON.parse_string(city.diagnostics.report())
	expect(report.events.size()==2 and report.sample.has("active_chunks") and report.sample.has("estimated_render_pixels"),"diagnostics exports useful session values")
	expect(not city.diagnostics.report().contains(path),"diagnostics excludes save path")
	for candidate in [path,city.save_path]:
		for extension in ["",".bak"]:
			if FileAccess.file_exists(candidate+extension): DirAccess.remove_absolute(candidate+extension)
	print("PHASE9B_ANDROID completed=%s faults=%d" % ["true" if failures==0 else "false",failures])
	quit(int(failures>0))
