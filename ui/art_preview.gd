extends SubViewportContainer

const POSES=preload("res://animations/raven_pose_library.gd")
const OPERATIVES=preload("res://characters/operatives.gd")
var turntable:Node3D
var rotating:=false

const FINISH = preload("res://characters/raven_finish.gd")

func present(model: Node3D, size := 1., center := Vector3.ZERO, armor := Vector3i(-1,0,0), inspect:=false) -> void:
	custom_minimum_size.y=326. if inspect else 225.
	stretch = true
	mouse_filter=Control.MOUSE_FILTER_STOP if inspect else Control.MOUSE_FILTER_IGNORE
	var stage := SubViewport.new()
	stage.own_world_3d = true
	stage.scaling_3d_scale = .72 if OS.has_feature("mobile") else 1.
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED if DisplayServer.get_name()=="headless" else SubViewport.UPDATE_WHEN_VISIBLE
	add_child(stage)
	var pivot := Node3D.new()
	stage.add_child(pivot)
	pivot.rotation.y = -.42
	if inspect: turntable=pivot
	pivot.add_child(model)
	model.scale *= size
	model.position -= center*size
	if armor.x>=0: FINISH.apply(model,armor)
	if inspect:
		var players:=model.find_children("*","AnimationPlayer",true,false)
		if not players.is_empty():
			var player:AnimationPlayer=players.front()
			var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false).front()
			POSES.install(player,rig,model.scene_file_path==OPERATIVES.RAVEN_MK2.resource_path)
			player.play("stance/idle")
		var deck:=MeshInstance3D.new()
		var podium:=CylinderMesh.new()
		podium.top_radius=.64
		podium.bottom_radius=.69
		podium.height=.08
		podium.radial_segments=32
		podium.rings=1
		var floor_finish:=StandardMaterial3D.new()
		floor_finish.albedo_color=Color("#214253")
		floor_finish.roughness=.72
		podium.material=floor_finish
		deck.mesh=podium
		deck.position.y=-center.y*size-.043
		stage.add_child(deck)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(1.22,.47,3.63) if inspect else Vector3(2.8,1.15,3.65)
	camera.look_at(Vector3.ZERO)
	camera.fov = 35.
	camera.make_current()
	var key := DirectionalLight3D.new()
	stage.add_child(key)
	key.rotation_degrees = Vector3(-40,-22,0)
	key.light_color = Color("#d5ecff")
	key.light_energy = 1.35
	var fill := DirectionalLight3D.new()
	stage.add_child(fill)
	fill.rotation_degrees = Vector3(-10,138,0)
	fill.light_color = Color("#65edff")
	fill.light_energy = .78


func _gui_input(event:InputEvent) -> void:
	if turntable==null: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		rotating=event.pressed
		accept_event()
	elif event is InputEventMouseMotion and rotating:
		turntable.rotation.y+=event.relative.x*.012
		accept_event()
	elif event is InputEventScreenDrag:
		turntable.rotation.y+=event.relative.x*.012
		accept_event()
