extends SceneTree

const SHELL = preload("res://campaign/game_shell.tscn")
const SAVE = preload("res://save/phase_one_save.gd")
const FINISH = preload("res://characters/raven_finish.gd")
const MODELS = preload("res://weapons/weapon_models.gd")
const VEGETATION = preload("res://world/expanse_vegetation.gd")
const ART = preload("res://environments/relay_art_pass.gd")
const DRONE = preload("res://assets/art6/essentials/Enemy_EyeDrone.glb")
const SENTINEL = preload("res://assets/art6/essentials/Enemy_QuadShell.glb")
const GUARDIAN = preload("res://assets/art6/essentials/Enemy_Trilobite.glb")

var faults := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	if ok: return
	faults+=1
	push_error("Phase 6 art: "+message)

func present(page: String, menu: Node) -> void:
	menu.show_page(page)
	var previews: Array[Node] = menu.frame.find_children("*","SubViewport",true,false)
	expect(previews.size()==1 and previews.front().own_world_3d,page+" isolated preview")
	if not previews.is_empty():
		expect(previews.front().get_camera_3d()!=null,page+" camera")

func run() -> void:
	var path := OS.get_temp_dir().path_join("echo-appearance-%d.cfg" % OS.get_process_id())
	var legacy := ConfigFile.new()
	legacy.set_value("Progress","EquippedWeapon",2)
	legacy.set_value("Vehicles","Delivery",2)
	expect(FINISH.selection(legacy,0)==Vector3i.ZERO,"old profile falls back to Obsidian")
	legacy.set_value("Appearance","Helmet",1)
	expect(FINISH.selection(legacy,5).z==0 and FINISH.selection(legacy,6).z==1,"lock gates")
	legacy.set_value("Appearance","Visor",999)
	expect(FINISH.selection(legacy,10).y==0,"invalid values fall back")
	expect(SAVE.new().write(legacy,path)==OK,"write isolated profile")
	var shell := SHELL.instantiate()
	root.add_child(shell)
	shell.profile=path
	shell.menu.refresh("home")
	var matte := preload("res://assets/art6/menu_matte.webp")
	expect(matte.get_width()>900,"menu matte loaded")
	for page in ["armory","garage","suit"]: present(page,shell.menu)
	var pickers: Array[Node]=shell.menu.frame.find_children("*","OptionButton",true,false)
	expect(pickers.size()==3 and pickers[0].is_item_disabled(1),"lock shown in customization menu")
	shell.menu.write_option("Appearance","Outfit",2)
	var loaded: ConfigFile=SAVE.new().read(path)
	expect(FINISH.selection(loaded,8).x==2 and loaded.get_value("Progress","EquippedWeapon")==2 and loaded.get_value("Vehicles","Delivery")==2,"round trip with legacy fields")
	for scene: PackedScene in [DRONE,SENTINEL,GUARDIAN]:
		var robot := scene.instantiate()
		var anim: AnimationPlayer = robot.find_children("*","AnimationPlayer",true,false).front()
		expect(anim.has_animation("Idle") and anim.has_animation("Attack"),"robot rig and attack clip")
		for mesh: MeshInstance3D in robot.find_children("*","MeshInstance3D",true,false):
			var material := mesh.mesh.surface_get_material(0) as BaseMaterial3D
			expect(material!=null and material.albedo_texture!=null and material.normal_enabled,"textured robot mesh")
		robot.free()

	var vegetation := VEGETATION.new()
	vegetation.prepare()
	expect(vegetation.foliage.size()==4 and vegetation.foliage[1].get_surface_count()==2,"shared near and far foliage")
	expect(vegetation.foliage[3].surface_get_material(0) is ShaderMaterial,"wind on alpha-cutout foliage")
	var road := ART.road_finish(Color.WHITE)
	expect(road.orm_texture!=null and road.normal_texture!=null,"asphalt has ORM and normal textures")

	shell.launch("combat",0,true,false)
	var game: Node = shell.world
	game.runner.automated=true
	await physics_frame
	expect(FINISH.apply(game.runner.suit,Vector3i(3,2,1)),"Raven textures include roughness, normal and emission")
	var anim: AnimationPlayer=game.runner.animator
	for clip in ["walk","run","stance/sprint","stance/airborne","stance/land","stance/slide","stance/dodge","stance/aim","stance/reload","stance/fire"]:
		expect(anim.has_animation(clip),"Raven "+clip)
	var socket: Node3D = game.runner.weapon_socket
	expect(socket.get_parent() is BoneAttachment3D and game.runner.support_hand is TwoBoneIK3D,"two-hand skeletal attachment")
	for slot in MODELS.IMPORTS.size():
		expect(game.choose_weapon(slot),"equip "+str(slot))
		var model: Node3D=game.armory.model
		var muzzle: Marker3D=model.get_node("Muzzle")
		expect(model.get_parent()==socket and muzzle.position==MODELS.MUZZLES[slot],"muzzle follows the active hand socket")
		var body: Node3D=model.get_child(0)
		expect(not body.find_children("*","MeshInstance3D",true,false).is_empty(),"weapon has an imported mesh")
	DirAccess.remove_absolute(path)
	print("PHASE6_ART completed=%s faults=%d weapons=3 robots=3 previews=3" % [str(faults==0),faults])
	quit(0 if faults==0 else 1)
