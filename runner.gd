extends CharacterBody3D

const SUIT = preload("res://assets/marine.glb")

var command := Vector2.ZERO
var automated := false
var yaw := 0.0
var pitch := -0.12
var sprint := false
var suit: Node3D
var animator: AnimationPlayer
var pivot: Node3D
var boom: SpringArm3D
var view: Camera3D
var touch_move := -1
var touch_look := -1
var touch_center := Vector2.ZERO
var touch_vector := Vector2.ZERO

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.23
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.84
	capsule.radius = 0.32
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = capsule.height * 0.5
	add_child(shape)
	suit = SUIT.instantiate()
	suit.rotation.y = PI
	add_child(suit)
	animator = suit.find_children("*", "AnimationPlayer", true, false).front()
	for clip in ["walk", "run"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# Hold a standing frame using the same rig when horizontal motion stops.
	animator.play("walk")
	animator.seek(0.16, true)
	animator.pause()
	pivot = Node3D.new()
	pivot.position.y = 1.52
	add_child(pivot)
	boom = SpringArm3D.new()
	boom.spring_length = 4.05
	boom.margin = 0.18
	boom.collision_mask = 1
	var sphere := SphereShape3D.new()
	sphere.radius = 0.20
	boom.shape = sphere
	pivot.add_child(boom)
	boom.add_excluded_object(get_rid())
	view = Camera3D.new()
	view.fov = 66.0
	view.near = 0.06
	boom.add_child(view)
	view.current = true

func _input(event: InputEvent) -> void:
	if automated:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event is InputEventScreenTouch:
		if event.pressed and event.position.y > get_viewport().get_visible_rect().size.y * 0.34:
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.42 and touch_move < 0:
				touch_move = event.index
				touch_center = event.position
			elif touch_look < 0:
				touch_look = event.index
		elif not event.pressed:
			if event.index == touch_move:
				touch_move = -1
				touch_vector = Vector2.ZERO
			if event.index == touch_look:
				touch_look = -1
	elif event is InputEventScreenDrag:
		if event.index == touch_look:
			look(event.relative * 0.85)
		elif event.index == touch_move:
			touch_vector = ((event.position - touch_center) / 85.0).limit_length()

func look(delta: Vector2) -> void:
	yaw = wrapf(yaw - delta.x * 0.0032, -PI, PI)
	pitch = clampf(pitch - delta.y * 0.0032, -1.05, 0.70)

func _physics_process(dt: float) -> void:
	if not automated:
		var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		command = (keyboard + touch_vector).limit_length()
		sprint = Input.is_action_pressed("sprint") or touch_vector.length() > 0.92
	var direction := Vector3(command.x, 0.0, command.y).rotated(Vector3.UP, yaw)
	var speed := 5.7 if sprint else 3.0
	var rate := (24.0 if direction.length_squared() > 0.01 else 31.0) * dt
	velocity.x = move_toward(velocity.x, direction.x * speed, rate)
	velocity.z = move_toward(velocity.z, direction.z * speed, rate)
	velocity.y -= 19.0 * dt
	move_and_slide()
	var horizontal := Vector2(velocity.x, velocity.z).length()
	if direction.length_squared() > 0.01 and horizontal > 0.10:
		# Grab3D's character faces +Z in local space.
		var heading := atan2(direction.x, direction.z)
		suit.rotation.y = lerp_angle(suit.rotation.y, heading, 1.0 - exp(-13.0 * dt))
		var clip := "run" if sprint else "walk"
		if animator.current_animation != clip or not animator.is_playing():
			animator.play(clip, 0.17)
		animator.speed_scale = clampf(horizontal / speed, 0.82, 1.17)
	elif animator.is_playing():
		animator.pause()
	pivot.rotation = Vector3(pitch, yaw, 0.0)
	var indoor := absf(position.x) < 3.7 and position.z < -5.0 and position.z > -15.0
	boom.spring_length = lerpf(boom.spring_length, 2.75 if indoor else 4.05, 1.0 - exp(-8.0 * dt))
