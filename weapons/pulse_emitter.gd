extends MeshInstance3D

var visible_for := 0.0

func _ready() -> void:
	var trail := CylinderMesh.new()
	trail.top_radius=.021
	trail.bottom_radius=.014
	trail.height=1.0
	mesh=trail
	visible=false

func flash(start: Vector3, target: Vector3) -> void:
	var line := target-start
	if line.length_squared()<.0001: return
	position=start+line*.5
	quaternion=Quaternion(Vector3.UP,line.normalized())
	scale.y=line.length()
	visible_for=.10
	visible=true

func _process(delta: float) -> void:
	if visible:
		visible_for-=delta
		visible=visible_for>0
