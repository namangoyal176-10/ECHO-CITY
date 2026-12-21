extends SubViewportContainer

const RAVEN = preload("res://assets/marine.glb")
const FINISH = preload("res://characters/raven_finish.gd")

func present(model: Node3D, size := 1., center := Vector3.ZERO, armor := Vector3i(-1,0,0)) -> void:
	custom_minimum_size.y = 225.
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage := SubViewport.new()
	stage.own_world_3d = true
	stage.scaling_3d_scale = .72 if OS.has_feature("mobile") else 1.
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED if DisplayServer.get_name()=="headless" else SubViewport.UPDATE_WHEN_VISIBLE
	add_child(stage)
	var pivot := Node3D.new()
	stage.add_child(pivot)
	pivot.rotation.y = -.42
	pivot.add_child(model)
	model.scale *= size
	model.position -= center*size
	if armor.x>=0: FINISH.apply(model,armor)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(2.8,1.15,3.65)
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
