extends CharacterBody3D

const POSES = preload("res://animations/raven_pose_library.gd")
const SUIT = preload("res://assets/marine.glb")

var command := Vector2.ZERO
var automated := false
var yaw := 0.0
var pitch := -0.12
var sprint := false
var walk_only := false
var aiming:=false
var armed:=false
var dodge_left:=0.
var dodge_recovery:=0.
var landing_pose:=0.
var reaction:=0.
var weapon_pose:=0.
var reloading:=false
var last_yaw:=0.
var dodge_heading:=Vector3.ZERO
var weapon_socket:Node3D
var finish_ready := false
var jump_pending := false
var touch_crouch := false
var crouching := false
var sensitivity := 1.0
var capsule: CapsuleShape3D
var body_shape: CollisionShape3D
var footstep_timer := 0.0
signal footstep
signal landed
var suit: Node3D
var animator: AnimationPlayer
var pivot: Node3D
var boom: SpringArm3D
var view: Camera3D
var touch_move := -1
var hud_touch: CanvasLayer
var touch_look := -1
var touch_center := Vector2.ZERO
var touch_vector := Vector2.ZERO

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.23
	capsule = CapsuleShape3D.new()
	capsule.height = 1.84
	capsule.radius = 0.32
	body_shape = CollisionShape3D.new()
	body_shape.shape = capsule
	body_shape.position.y = capsule.height * 0.5
	add_child(body_shape)
	suit = SUIT.instantiate()
	suit.rotation.y = PI
	add_child(suit)
	animator = suit.find_children("*", "AnimationPlayer", true, false).front()
	for clip in ["walk", "run"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	apply_finish()
	POSES.install(animator)
	var skeleton:Skeleton3D=suit.find_children("*","Skeleton3D",true,false).front()
	var hand:=BoneAttachment3D.new()
	hand.bone_name="RightHand"
	skeleton.add_child(hand)
	weapon_socket=Node3D.new()
	hand.add_child(weapon_socket)
	var bone_scale:=skeleton.global_basis.get_scale().abs()
	weapon_socket.scale=Vector3.ONE/bone_scale.max(Vector3.ONE*.001)
	animator.play("stance/idle")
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

func apply_finish() -> void:
	for surface in suit.find_children("*","MeshInstance3D",true,false):
		var original: Material = surface.get_active_material(0)
		if not original is StandardMaterial3D: continue
		var armor: StandardMaterial3D = original.duplicate()
		armor.albedo_texture=load("res://assets/raven/obsidian_albedo.jpg")
		armor.emission_enabled=true
		armor.emission=Color.WHITE
		armor.emission_texture=load("res://assets/raven/visor_emission.png")
		armor.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		armor.emission_energy_multiplier=1.35
		surface.set_surface_override_material(0,armor)
		finish_ready=armor.albedo_texture!=null and armor.emission_texture!=null and armor.normal_enabled and armor.roughness_texture!=null

func request_jump() -> void:
	jump_pending=true

func can_stand() -> bool:
	var clearance := CapsuleShape3D.new()
	clearance.height=1.84
	clearance.radius=.30
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape=clearance
	test.transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*.95)
	test.collision_mask=1
	test.exclude=[get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(test,1).is_empty()

func _input(event: InputEvent) -> void:
	if automated:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event is InputEventScreenTouch:
		if event.pressed and hud_touch!=null and hud_touch.blocks_touch(event.position): return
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
	yaw = wrapf(yaw - delta.x * 0.0032 * sensitivity, -PI, PI)
	pitch = clampf(pitch - delta.y * 0.0032 * sensitivity, -1.05, 0.70)

func _physics_process(dt: float) -> void:
	if not automated:
		var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		command = (keyboard + touch_vector).limit_length()
		sprint = Input.is_action_pressed("sprint") or touch_vector.length() > 0.92
		walk_only=Input.is_action_pressed("walk")
	var wants_crouch := touch_crouch or (not automated and Input.is_action_pressed("crouch"))
	if wants_crouch or (crouching and can_stand()):
		crouching=wants_crouch
	capsule.height=1.20 if crouching else 1.84
	body_shape.position.y=capsule.height*.5
	var was_on_floor:=is_on_floor()
	if was_on_floor:
		velocity.y=0.0
		if not crouching and (jump_pending or (not automated and Input.is_action_just_pressed("jump"))):
			velocity.y=6.25
	jump_pending=false
	var direction := Vector3(command.x, 0.0, command.y).rotated(Vector3.UP, yaw)
	var fast:=sprint and not crouching and not walk_only and command.length()>.80
	var speed := 1.65 if crouching else 6.65 if fast else 4.05 if command.length()>.66 and not walk_only else 2.35
	if aiming: speed=minf(speed,2.65)
	dodge_recovery=maxf(0.,dodge_recovery-dt)
	if not automated and Input.is_action_just_pressed("dodge") and is_on_floor() and dodge_recovery==0.:
		dodge_heading=direction.normalized() if direction.length_squared()>.05 else Vector3.FORWARD.rotated(Vector3.UP,yaw)
		dodge_left=.22
		dodge_recovery=.75
	if dodge_left>0:
		dodge_left=maxf(0.,dodge_left-dt)
		direction=dodge_heading
		speed=8.4
	var rate := (25.0 if direction.length_squared() > 0.01 else 32.0) * dt
	velocity.x = move_toward(velocity.x, direction.x * speed, rate)
	velocity.z = move_toward(velocity.z, direction.z * speed, rate)
	velocity.y -= 19.0 * dt
	move_and_slide()
	landing_pose=maxf(0.,landing_pose-dt)
	reaction=maxf(0.,reaction-dt)
	if not was_on_floor and is_on_floor():
		landed.emit()
		landing_pose=.19
	var horizontal := Vector2(velocity.x, velocity.z).length()
	if direction.length_squared()>.01 and horizontal>.10:
		var heading := atan2(direction.x,direction.z)
		suit.rotation.y=lerp_angle(suit.rotation.y,yaw+PI if aiming else heading,1.0-exp(-14.0*dt))
	suit.scale.y=lerpf(suit.scale.y,.70 if crouching else 1.0,1.0-exp(-13.0*dt))
	var clip := "stance/idle"
	if not is_on_floor(): clip="stance/airborne"
	elif crouching: clip="stance/crouch" if horizontal<.16 else "walk"
	elif horizontal>.16: clip="stance/sprint" if fast and horizontal>4.9 else "run" if horizontal>3.5 else "walk"
	elif absf(angle_difference(last_yaw,yaw))>.022: clip="stance/turn"
	last_yaw=yaw
	if dodge_left>0: clip="stance/dodge"
	elif reaction>0: clip="stance/hit"
	elif landing_pose>0 and is_on_floor(): clip="stance/land"
	elif armed and horizontal<.26 and is_on_floor():
		clip="stance/reload" if reloading else "stance/fire" if weapon_pose>.32 else "stance/aim" if aiming else "stance/hold"
	if animator.current_animation!=clip:
		animator.play(clip,.16)
	animator.speed_scale=clampf(horizontal/(4.7 if clip=="run" else 2.6),.46,1.42) if not clip.begins_with("stance") else 1.14 if clip=="stance/sprint" else 1.0
	if is_on_floor() and horizontal>.25:
		footstep_timer-=dt
		if footstep_timer<=0.0:
			footstep.emit()
			footstep_timer=clampf(.70-horizontal*.072,.24,.66)
	else:
		footstep_timer=0.0
	pivot.position.y=lerpf(pivot.position.y,1.04 if crouching else 1.52,1.0-exp(-10.0*dt))
	pivot.rotation=Vector3(pitch,yaw,0.)
	var indoor := absf(position.x)<3.7 and position.z< -5.0 and position.z> -15.0
	boom.spring_length=lerpf(boom.spring_length,2.10 if aiming else 2.72 if indoor else 4.05,1.0-exp(-8.0*dt))
	var shoulder:=.39*clampf(boom.get_hit_length()/maxf(.01,boom.spring_length),0.,1.)
	boom.position.x=lerpf(boom.position.x,shoulder if aiming else 0.,1.0-exp(-11.*dt))
	view.fov=lerpf(view.fov,51. if aiming else 66.,1.0-exp(-11.*dt))
	weapon_socket.rotation.x=-weapon_pose*.24
	weapon_socket.rotation.z=weapon_pose*.18
	suit.rotation.z=lerpf(suit.rotation.z,-.16 if dodge_left>0 else 0.,1.-exp(-14.*dt))
