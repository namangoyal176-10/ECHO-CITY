extends SceneTree

const WORLD=preload("res://exchange.tscn")
const TOUCH=preload("res://mobile/touch_pad.gd")
const SAVE=preload("res://save/phase_one_save.gd")
var errors:=0
var city:Node3D
var pad:Control
var path:=OS.get_temp_dir().path_join("echo9-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, message:String) -> void:
	if ok: return
	errors+=1
	push_error("Phase 9: "+message)

func frames(count:int) -> void:
	for frame in count: await physics_frame

func touch(index:int,at:Vector2,pressed:bool,canceled:=false) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.position=at
	event.pressed=pressed
	event.canceled=canceled
	city._input(event)

func drag(index:int,at:Vector2,delta:Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.index=index
	event.position=at
	event.relative=delta
	city._input(event)

func button(action:StringName) -> Vector2:
	return pad.buttons[action].rect.get_center()

func test_layout() -> void:
	var probe:=TOUCH.new()
	root.add_child(probe)
	probe.armed=true
	probe.context=true
	probe.parkour=true
	probe.shield=true
	probe.scan=true
	probe.scale_buttons=1.25
	probe.offset=1.
	for screen in [Vector2(1280,720),Vector2(1024,768),Vector2(1600,720),Vector2(960,540)]:
		var safe:=TOUCH.safe_view(screen,screen,Rect2(Vector2(68,14),screen-Vector2(96,32)))
		for mode in [&"foot",&"drive",&"map"]:
			probe.mode=mode
			probe.layout(safe)
			var occupied:Array[Rect2]=[]
			for action in probe.buttons:
				var box:Rect2=probe.buttons[action].rect
				check(safe.encloses(box),"button is inside safe area")
				for other in occupied: check(not box.intersects(other),"buttons do not overlap")
				occupied.append(box)
	probe.queue_free()

func test_saves() -> void:
	var save:=SAVE.new()
	var old:=ConfigFile.new()
	old.set_value("Campaign","Completed",4)
	check(save.write(old,path)==OK,"first atomic write")
	old.set_value("Campaign","Completed",5)
	check(save.write(old,path)==OK,"replacement atomic write")
	old.set_value("Campaign","Completed",6)
	check(old.save(path+".tmp")==OK,"interrupted pending fixture")
	check(int(save.read(path).get_value("Campaign","Completed",0))==5,"pending file cannot supersede committed save")
	check(DirAccess.rename_absolute(path,path+".held")==OK,"simulate loss of primary")
	check(int(save.read(path).get_value("Campaign","Completed",0))==4,"recovery reads previous committed backup")
	check(DirAccess.rename_absolute(path+".held",path)==OK,"fixture restored")

func run() -> void:
	test_layout()
	test_saves()
	city=WORLD.instantiate()
	city.launch_options={"mode":"free","path":path,"touch_test":true}
	root.add_child(city)
	await frames(10)
	pad=city.hud.mobile_pad
	check(Engine.max_fps==30 and city.choices[&"Vegetation"]==0,"conservative mobile defaults")
	var center:=Vector2(124,560)
	var look_center:=Vector2(780,370)
	touch(0,center,true)
	drag(0,center+Vector2(20,-44),Vector2(20,-44))
	var yaw:float=city.runner.yaw
	touch(1,look_center,true)
	drag(1,look_center+Vector2(65,12),Vector2(65,12))
	touch(2,button(&"shoot"),true)
	await frames(8)
	check(pad.held.has(&"movement") and pad.held.has(&"look") and pad.held.has(&"shoot"),"movement, look and fire keep independent fingers")
	check(city.runner.yaw!=yaw and city.runner.touch_vector.length()>.20,"camera and movement reach player")
	check(city.armory.cells[0]<8,"held touch fire runs actual weapon")
	touch(3,button(&"aim"),true)
	check(city.aiming_toggle,"touch aim toggles")
	touch(1,look_center,false,true)
	check(not pad.held.has(&"look") and pad.held.has(&"shoot"),"canceled look leaves fire held")
	city.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(city.suspended and city.audio.suspended and pad.held.is_empty(),"backgrounding pauses audio and clears held fingers")
	var at:Vector3=city.runner.position
	await frames(15)
	check(city.runner.position==at and not city.runner.is_physics_processing(),"backgrounded player stays still")
	city.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	city.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(city.suspended,"focus cannot resume a paused application")
	city.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(12)
	check(not city.suspended and not city.audio.suspended and city.runner.is_physics_processing(),"resume reactivates simulation and audio state")

	var ride:CharacterBody3D=city.fleet.traffic[&"suv"]
	city.runner.position=ride.position+Vector3(1.2,0,0)
	city.fleet.enter(ride)
	city.hud.set_vehicle_mode(true)
	city.hud.refresh_mobile(true,true)
	check(pad.mode==&"drive" and not pad.buttons.has(&"shoot"),"driving hides foot combat actions")
	touch(4,button(&"move_up"),true)
	touch(5,button(&"move_right"),true)
	touch(6,button(&"handbrake"),true)
	check(pad.drive_axes()==Vector2(1,-1) and pad.held.has(&"handbrake"),"steer, accelerate and handbrake are independent")
	touch(5,button(&"move_right"),false)
	touch(6,button(&"handbrake"),false)
	await frames(38)
	check(ride.speed>0.,"touch acceleration drives the SUV")
	city.fleet.cycle_vehicle_camera()
	city.fleet.cycle_vehicle_camera()
	check(ride.view_mode==0,"mobile camera cycles exterior views")
	city.set_option(&"Quality",2.)
	check(int(city.choices[&"Vegetation"])==2 and city.sun.shadow_enabled,"High preset enables vegetation and shadows")
	city.set_option(&"Quality",0.)
	check(int(city.choices[&"Vegetation"])==0 and not city.sun.shadow_enabled,"Low preset restores conservative graphics")
	city.set_option(&"FPS",60.)
	city.set_option(&"Resolution",.65)
	city.flush_mobile_settings()
	check(Engine.max_fps==60 and is_equal_approx(city.get_viewport().scaling_3d_scale,.65),"frame cap and render scale apply")
	var restored:=SAVE.new().read(city.save_path)
	check(int(restored.get_value("Mobile","FPS",0))==60,"mobile setting persists")
	for file in [path,city.save_path]:
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(file+suffix)
	print("PHASE9_MOBILE completed=%s faults=%d" % ["true" if errors==0 else "false",errors])
	quit(int(errors>0))
