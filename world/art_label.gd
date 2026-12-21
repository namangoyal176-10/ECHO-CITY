extends Label3D

var enabled := true
var reach := 10.
var until_update := 0.

func configure(value: String, center: Vector3, tint: Color, size: int, yaw: float, distance: float) -> void:
	text=value
	position=center
	modulate=tint
	font_size=size
	pixel_size=.008
	outline_size=4
	double_sided=false
	no_depth_test=false
	rotation.y=yaw
	reach=distance

func _process(dt: float) -> void:
	until_update-=dt
	if until_update>0.: return
	until_update=.12
	var camera:=get_viewport().get_camera_3d()
	visible=enabled and camera!=null and camera.global_position.distance_squared_to(global_position)<reach*reach
