extends SceneTree

const SHELL=preload("res://campaign/game_shell.tscn")
const CATALOG=preload("res://campaign/catalog.gd")
const LAYERS=preload("res://characters/cockpit_arms.gd")

var failures:=0

func _initialize() -> void:
	run.call_deferred()

func expect(ok:bool, detail:String) -> void:
	if ok: return
	failures+=1
	push_error("Phase 8 polish: "+detail)

func frames(amount:int) -> void:
	for _tick in amount: await physics_frame

func intersects(part:MeshInstance3D, from:Vector3, to:Vector3) -> bool:
	var a:=part.to_local(from)
	var b:=part.to_local(to)
	var faces:=part.mesh.get_faces()
	for index in range(0,faces.size(),3):
		if Geometry3D.segment_intersects_triangle(a,b,faces[index],faces[index+1],faces[index+2])!=null:
			return true
	return false

func run() -> void:
	var briefings:=PackedStringArray()
	for id in range(1,CATALOG.PLAYABLE+1):
		var entry:=CATALOG.level(id)
		expect(entry.playable and entry.comms.begins_with("VALE"),"each playable mission has a radio introduction")
		briefings.append(entry.comms)
	expect(briefings.size()==10 and briefings.has(CATALOG.level(10).comms),"Guardian introduction available")
	var shell:=SHELL.instantiate()
	root.add_child(shell)
	shell.profile=OS.get_temp_dir().path_join("echo-polish-%d.cfg" % OS.get_process_id())
	shell.launch("story",1,true,false)
	var city:Node=shell.world
	city.runner.automated=true
	await frames(5)
	expect(city.hud.radio.visible and city.hud.radio.text==CATALOG.level(1).comms,"mission start displays the authored line")
	expect(city.hud.integrity_caption.text.contains("100") and city.hud.pulse_caption.text.contains("3"),"HUD receives actual values")
	var skin:MeshInstance3D=city.runner.suit.find_children("*","MeshInstance3D",true,false).front()
	var material:=skin.get_active_material(0) as BaseMaterial3D
	expect(city.runner.finish_ready and material.normal_enabled and
		material.albedo_texture.resource_path.ends_with("raven_mk2_rig_basecolor.jpg") and
		material.roughness_texture.resource_path.ends_with("raven_mk2_rig_metallic-rig_roughness.jpg"),
		"Mk II base color, normal and roughness atlases are applied")
	var soil:StandardMaterial3D=city.materials.basin_north
	expect(soil.normal_enabled and soil.uv1_world_triplanar and soil.albedo_texture.resource_path.ends_with("ashwood_soil.jpg"),"Ashwood terrain uses shared soil material")
	city.weather.mode=0
	city.weather.tick(1.,city.runner.position,1,false)
	var outdoor:float=city.environment.fog_density
	city.weather.tick(1.,city.runner.position,1,true)
	expect(outdoor<.013 and city.environment.fog_density<outdoor,"clear weather and indoor fog are tuned independently")

	shell.launch("vehicle",0,true,false)
	city=shell.world
	city.runner.automated=true
	city.fleet.automated=true
	var suv:CharacterBody3D=city.fleet.traffic[&"suv"]
	var material_body:MeshInstance3D=city.runner.suit.find_children("*","MeshInstance3D",true,false).front()
	var layers_before:=material_body.layers
	city.runner.position=suv.position+Vector3(-1.6,.05,0)
	city.interact()
	await frames(26)
	expect(city.fleet.current==suv and suv.view.current,"Bastion enters Chase using normal interaction")
	city.request_action(&"vehicle_camera")
	city.request_action(&"vehicle_camera")
	await frames(30)
	var arms:MeshInstance3D=city.fleet.driver_view.arms
	expect(arms!=null,"cockpit builds a skinned arm pass")
	if arms==null:
		quit(52)
		return
	expect(arms.skin==material_body.skin and arms.mesh.get_faces().size()<material_body.mesh.get_faces().size()*.28,"arm pass uses the same rig and a small triangle subset")
	expect(material_body.is_visible_in_tree() and (suv.view.cull_mask&material_body.layers)!=0 and
		(suv.cockpit.cull_mask&material_body.layers)==0,"cockpit alone excludes the exterior suit")
	expect((suv.view.cull_mask&arms.layers)==0 and (suv.cockpit.cull_mask&arms.layers)!=0 and arms.is_visible_in_tree(),"hands are enabled in Cockpit only")
	expect(suv.cockpit.current and suv.cockpit.near>=.055 and suv.cockpit.fov>=73.,"mounted eye camera is active with safe optics")
	expect(city.hud.speed_panel.visible and not city.hud.weapon.visible,"driving HUD reserves its own readout")
	expect(suv.cockpit.get_parent()==suv.cockpit_anchor and suv.cockpit_anchor is Marker3D,"dedicated driver-eye marker")
	expect((suv.cockpit.cull_mask&suv.cabin.glass.layers)==0 and (suv.view.cull_mask&suv.cabin.glass.layers)!=0,
		"windshield glazing is exterior-only")
	var chassis:MeshInstance3D=suv.model.get_node("Chassis")
	for screen_x:float in [-.15,0.,.15]:
		var from:Vector3=suv.cockpit.global_position
		var to:Vector3=from+suv.cockpit.global_basis*Vector3(screen_x,0.,-.96)*1.18
		expect(intersects(suv.cabin.glass,from,to) and not intersects(chassis,from,to),"forward road corridor through widened glass "+str(screen_x))
	city.fleet.test_axes=Vector2(.76,-.74)
	await frames(30)
	expect(city.fleet.rider.contact_error(suv,&"LeftGrip")<.035 and city.fleet.rider.contact_error(suv,&"RightGrip")<.035,"skinned drivers stay at their steering grips")
	city.request_action(&"vehicle_camera")
	expect(suv.view.current and not arms.visible and material_body.layers==layers_before,"Chase restores exterior material layers")
	city.fleet.test_axes=Vector2.ZERO
	city.fleet.test_brake=true
	await frames(40)
	expect(city.fleet.exit(),"can dismount after cockpit review")
	await frames(22)
	expect(city.runner.view.current and city.runner.suit.get_parent()==city.runner and not arms.visible,"on-foot restores original rig visibility")
	DirAccess.remove_absolute(shell.profile)
	print("PHASE8_POLISH completed=",failures==0," faults=",failures)
	quit(0 if failures==0 else 52)
