extends Camera3D

const DURATION:=2.65
const STREET:=Vector3(2.75,2.88,12.45)
const SHELTER:=Vector3(-.38,1.15,5.45)
var gameplay:Camera3D
var elapsed:=0.

func start(camera:Camera3D) -> void:
	gameplay=camera
	fov=64.
	near=.15
	position=STREET
	look_at(SHELTER)
	make_current()

func _process(dt:float) -> void:
	elapsed+=dt
	var t:=smoothstep(0.,DURATION,elapsed)
	position=STREET.lerp(Vector3(.8,2.43,10.80),t)
	look_at(SHELTER.lerp(Vector3(-.52,1.32,6.02),t))
	if elapsed>=DURATION: close()

func _input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		if elapsed>.28 and event.relative.length()>16.: close()
	elif event.is_pressed(): close()

func close() -> void:
	if is_current() and is_instance_valid(gameplay): gameplay.make_current()
	set_process(false)
	set_process_input(false)
	queue_free()
