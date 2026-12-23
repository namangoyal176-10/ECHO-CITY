extends SceneTree

const WORLD=preload("res://exchange.tscn")
const SHELL=preload("res://campaign/game_shell.tscn")
const SAVE=preload("res://save/phase_one_save.gd")
const OPERATIVES=preload("res://characters/operatives.gd")
const AID=preload("res://world/relay_checkpoint_art.gd")
const OPTICS=preload("res://enemies/optics.gd")
const MODELS=preload("res://weapons/weapon_models.gd")
var profile:=OS.get_temp_dir().path_join("echo9d-%d.cfg" % OS.get_process_id())
var city:Node3D
var failures:=0
var peak_contacts:=0.

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	if ok: return
	failures+=1
	push_error("Phase 9D: "+label)

func frames(count:int) -> void:
	for tick in count: await physics_frame

func open_world(mode:String) -> void:
	if is_instance_valid(city):
		city.queue_free()
		await process_frame
	city=WORLD.instantiate()
	city.launch_options={"mode":mode,"path":profile,"level":4 if mode=="story" else 0,"touch_test":true}
	root.add_child(city)
	city.runner.automated=true
	city.fleet.automated=true
	await frames(18)

func test_vehicle(kind:StringName) -> void:
	var ride:CharacterBody3D=city.fleet.traffic[kind]
	city.runner.position=ride.position+Vector3(-1.25,.04,0.)
	city.runner.velocity=Vector3.ZERO
	city.interact()
	await frames(32)
	check(city.fleet.current==ride,"legal mount for "+kind)
	if city.fleet.current!=ride: return
	for point in [&"LeftGrip",&"RightGrip",&"LeftFoot",&"RightFoot"]:
		var error:float=city.fleet.rider.contact_error(ride,point)
		peak_contacts=maxf(peak_contacts,error)
		check(error<.045,"%s %s reaches the contact (%.4fm)" % [kind,point,error])
	check(city.fleet.exit(),"legal dismount for "+kind)
	await frames(20)
	check(city.runner.suit.get_parent()==city.runner,"rig restored after dismount")

func run() -> void:
	var fixture:=ConfigFile.new()
	fixture.set_value("Campaign","Completed",2)
	fixture.set_value("Operatives","Selected","nova")
	check(OPERATIVES.selected(fixture,2)==OPERATIVES.RAVEN,"Nova cannot bypass unlock")
	var shell:Node=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=profile
	fixture.set_value("Campaign","Completed",4)
	fixture.set_value("Appearance","WeaponFinish",1)
	check(SAVE.new().write(fixture,profile)==OK,"write isolated legacy-shaped profile")
	shell.menu.refresh("suit")
	shell.menu.select_operative(0)
	shell.menu.select_operative(1)
	var retained:=SAVE.new().read(profile)
	check(OPERATIVES.selected(retained,4)==OPERATIVES.NOVA and MODELS.finish(retained,4)==1,"roster and weapon appearance persist")
	shell.queue_free()
	await process_frame

	await open_world("free")
	check(city.runner.operative==OPERATIVES.NOVA and city.runner.suit.scene_file_path==OPERATIVES.SCOUT.resource_path,"free roam equips Nova's distinct rig")
	check(city.hud.mobile_pad.buttons.get(&"shield",{}).get("caption","")=="CLOAK","mobile exposes dedicated cloak control")
	city.request_action(&"shield")
	await frames(12)
	check(city.runner.cloak_left>2.8 and city.detection_stealth()>.9,"cloak enters real enemy sensing path")
	check(city.runner.body_mesh.material_override==city.runner.cloak_finish,"cloak changes the skinned model material")
	check(city.shoot_at(city.runner.position+Vector3.FORWARD*8.),"real weapon fire while cloaked")
	check(city.runner.cloak_left==0. and city.runner.body_mesh.material_override==null,"shooting cancels cloak")
	city.request_action(&"shield")
	check(city.runner.cloak_left==0.,"immediate reactivation blocked")
	check(city.runner.animator.has_animation("stance/aim_walk") and city.runner.animator.has_animation("stance/reload_walk"),"mobile combat gait clips are present")
	city.runner.position=Vector3(-1.81,.04,24.15)
	await frames(4)
	check(city.take_aid_cache(city.runner.position+Vector3.UP*.60),"real aid crate reachable with line of sight")
	check(city.signal_trace.cells==1 and city.campaign.state.nova_xp==20,"aid delivers a real field cell and Nova XP")
	check(not city.take_aid_cache(city.runner.position+Vector3.UP*.60),"cache cannot award twice")
	var roaming:String=city.save_path
	check(int(SAVE.new().read(roaming).get_value("Campaign","NovaXP",0))==20,"Nova XP persists in the roaming profile")
	check(int(SAVE.new().read(profile).get_value("Campaign","Completed",0))==4,"campaign progress preserved")
	check(OPERATIVES.cloak_duration(120)>OPERATIVES.CLOAK_DURATION,"earned levels improve cloak")
	await test_vehicle(&"bike")
	await test_vehicle(&"suv")
	await open_world("story")
	check(city.runner.operative==OPERATIVES.RAVEN and city.runner.suit.scene_file_path==OPERATIVES.RAVEN_MK2.resource_path,"story preserves Raven and uses Mk II model")
	check(city.runner.finish_ready and city.runner.animator.has_animation("stance/fire"),"Mk II PBR and adapted stance tracks are active")
	retained.set_value("Operatives","LegacyRaven",true)
	var heritage:=OPERATIVES.model(retained,OPERATIVES.RAVEN)
	check(heritage==OPERATIVES.LEGACY,"Heritage wardrobe selects the original rig")
	var legacy:Node3D=heritage.instantiate()
	root.add_child(legacy)
	var finish=preload("res://characters/raven_finish.gd")
	check(finish.apply(legacy,Vector3i(0,0,0)),"Heritage keeps its original PBR appearance")
	legacy.queue_free()
	var shared_material:=StandardMaterial3D.new()
	var meshes:Dictionary={}
	for kind in OPTICS.PROFILES:
		var part:=OPTICS.mount(kind,shared_material)
		meshes[part.mesh]=true
		check(part.mesh.get_surface_count()==2 and part.get_active_material(1)==shared_material,"robot optics use independently tunable signals")
		part.free()
	check(meshes.size()==5,"five chassis profiles have distinct sensor meshes")
	city.queue_free()
	await process_frame
	DirAccess.remove_absolute(profile)
	DirAccess.remove_absolute(roaming)
	print("PHASE9D_OPERATIVES completed=%s faults=%d maximum_contact_error_m=%.5f" % [str(failures==0),failures,peak_contacts])
	quit(int(failures>0))
