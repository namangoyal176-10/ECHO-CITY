extends CharacterBody3D

const COCKPIT_ARMS = preload("res://characters/cockpit_arms.gd")
const POSES = preload("res://animations/raven_pose_library.gd")
const WEAPONS=preload("res://weapons/energy_armory.gd")
const LOCOMOTION := ["walk","run","stance/sprint","stance/aim_walk","stance/aim_back","stance/reload_walk"]
const SUPPORT_GRIPS = preload("res://weapons/weapon_models.gd").SUPPORT_GRIPS
const OPERATIVES=preload("res://characters/operatives.gd")
var model_scene:PackedScene=OPERATIVES.RAVEN_MK2
var operative:=OPERATIVES.RAVEN
var cloak_left:=0.
var activation_left:=0.
var cloak_cooldown:=0.
var body_mesh:MeshInstance3D
var cloak_finish:BaseMaterial3D
var scout_outfit:=false

var command := Vector2.ZERO
var automated := false
var yaw := 0.0
var pitch := -0.12
var sprint := false
var walk_only := false
var aiming:=false
var camera_indoor:=false
var armed:=false
var dodge_left:=0.
var dodge_recovery:=0.
var landing_pose:=0.
var reaction:=0.
var weapon_pose:=0.
var ready_left:=0.
var melee_pose:=0.
var draw_pose:=0.
var trigger_hand:TwoBoneIK3D
var trigger_target:Node3D
var trigger_pole:Node3D
var reloading:=false
var last_yaw:=0.
var dodge_heading:=Vector3.ZERO
var weapon_socket:Node3D
var hand:BoneAttachment3D
var pickup_pose:=0.
var weapon_slot:=0
var support_hand:TwoBoneIK3D
var support_target:Node3D
var support_pole:Node3D
var finish_ready := false
var parkour_enabled:=false
var slide_enabled:=false
var slide_left:=0.
var slide_heading:=Vector3.ZERO
var dodge_pending:=false
var traverse_points:Array[Vector3]=[]
var traverse_clip:=""
const FINISH=preload("res://characters/raven_finish.gd")
var appearance:=Vector3i.ZERO
var jump_pending := false
var touch_crouch := false
var mobile_control:=false
var touch_sprint:=false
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
	collision_mask = 1 | 32
	floor_snap_length = 0.23
	capsule = CapsuleShape3D.new()
	capsule.height = 1.84
	capsule.radius = 0.32
	body_shape = CollisionShape3D.new()
	body_shape.shape = capsule
	body_shape.position.y = capsule.height * 0.5
	add_child(body_shape)
	suit = model_scene.instantiate()
	suit.rotation.y = PI
	add_child(suit)
	animator = suit.find_children("*", "AnimationPlayer", true, false).front()
	for clip in ["walk", "run"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	apply_finish()
	if operative==OPERATIVES.NOVA: prepare_cloak()
	var skeleton:Skeleton3D=suit.find_children("*","Skeleton3D",true,false).front()
	POSES.install(animator,skeleton,model_scene==OPERATIVES.RAVEN_MK2)
	hand=BoneAttachment3D.new()
	hand.bone_name="RightHand"
	skeleton.add_child(hand)
	weapon_socket=Node3D.new()
	hand.add_child(weapon_socket)
	weapon_socket.top_level=true
	skeleton.skeleton_updated.connect(update_weapon_mount)
	install_hands(skeleton)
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
	view.cull_mask&=~COCKPIT_ARMS.INTERIOR_ARMS
	boom.add_child(view)
	view.current = true

func install_hands(skeleton:Skeleton3D) -> void:
	trigger_target=Node3D.new()
	trigger_pole=Node3D.new()
	add_child(trigger_target)
	add_child(trigger_pole)
	trigger_hand=hand_ik(skeleton,"Right",trigger_target,trigger_pole)
	support_target=Node3D.new()
	support_pole=Node3D.new()
	add_child(support_target)
	add_child(support_pole)
	support_hand=hand_ik(skeleton,"Left",support_target,support_pole)

func hand_ik(skeleton:Skeleton3D,side:String,target:Node3D,pole:Node3D) -> TwoBoneIK3D:
	var ik:=TwoBoneIK3D.new()
	ik.influence=0.
	ik.mutable_bone_axes=false
	skeleton.add_child(ik)
	ik.setting_count=1
	ik.set_root_bone_name(0,side+"Arm")
	ik.set_middle_bone_name(0,side+"ForeArm")
	ik.set_end_bone_name(0,side+"Hand")
	ik.set_target_node(0,ik.get_path_to(target))
	ik.set_pole_node(0,ik.get_path_to(pole))
	return ik

func update_weapon_mount() -> void:
	if not is_inside_tree() or not hand.is_inside_tree(): return
	var heading:=suit.global_basis.orthonormalized().z
	if aiming or ready_left>0.: heading=Vector3.FORWARD.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)
	var hold:=Basis.looking_at(heading)
	if reloading:
		hold=hold.rotated(hold.x,-.31 if weapon_slot==1 else -.53)
		hold=hold.rotated(hold.z,.45 if weapon_slot==2 else .23)
	elif not aiming:
		hold=hold.rotated(hold.x,-.15)
	hold=hold.rotated(hold.x,weapon_pose*.12)
	weapon_socket.global_transform=Transform3D(hold,hand.global_position+hold*Vector3(.008,-.026,-.021))

func apply_finish() -> void:
	finish_ready=FINISH.apply(suit,appearance)

func prepare_cloak() -> void:
	if scout_outfit: OPERATIVES.apply_scout_finish(suit)
	for mesh:MeshInstance3D in suit.find_children("*","MeshInstance3D",true,false):
		if mesh.skin==null: continue
		var surface:=mesh.get_active_material(0) as BaseMaterial3D
		if surface==null: continue
		body_mesh=mesh
		cloak_finish=surface.duplicate() as BaseMaterial3D
		cloak_finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		cloak_finish.albedo_color=Color(.42,.83,.93,.42)
		return

func activate_cloak(duration:float) -> bool:
	if operative!=OPERATIVES.NOVA or cloak_cooldown>0.: return false
	cloak_left=duration
	activation_left=.48
	cloak_cooldown=OPERATIVES.CLOAK_COOLDOWN
	if body_mesh!=null: body_mesh.material_override=cloak_finish
	return true

func break_cloak() -> void:
	if cloak_left<=0.: return
	cloak_left=0.
	if body_mesh!=null: body_mesh.material_override=null

func tick_cloak(dt:float) -> void:
	cloak_cooldown=maxf(0.,cloak_cooldown-dt)
	activation_left=maxf(0.,activation_left-dt)
	if cloak_left>0.:
		if cloak_left<=dt: break_cloak()
		else: cloak_left-=dt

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
	if not mobile_control and event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name()=="headless"):
		look(event.relative)
	elif not mobile_control and event is InputEventScreenTouch:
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
	elif not mobile_control and event is InputEventScreenDrag:
		if event.index == touch_look:
			look(event.relative * 0.85)
		elif event.index == touch_move:
			touch_vector = ((event.position - touch_center) / 85.0).limit_length()

func look(delta: Vector2) -> void:
	yaw = wrapf(yaw - delta.x * 0.0032 * sensitivity, -PI, PI)
	pitch = clampf(pitch - delta.y * 0.0032 * sensitivity, -1.05, 0.70)

func begin_traverse(destination:Vector3,vault:bool) -> bool:
	if not parkour_enabled or not traverse_points.is_empty() or not is_on_floor(): return false
	var apex:=maxf(position.y,destination.y)+(.94 if vault else .25)
	traverse_points=[Vector3(position.x,apex,position.z),Vector3(destination.x,apex,destination.z),destination]
	traverse_clip="stance/vault" if vault else "stance/climb"
	var heading:=destination-position
	suit.rotation.y=atan2(heading.x,heading.z)
	if animator.has_animation(traverse_clip): animator.play(traverse_clip,.12)
	return true

func try_parkour() -> bool:
	if not parkour_enabled or command.length_squared()<.40: return false
	var forward:=Vector3(command.x,0.,command.y).rotated(Vector3.UP,yaw).normalized()
	var space:=get_world_3d().direct_space_state
	var base:=global_position
	var front:=base+Vector3.UP*.42
	var barrier:=space.intersect_ray(PhysicsRayQueryParameters3D.create(front,front+forward*.88,1,[get_rid()]))
	if barrier.is_empty() or absf(barrier.normal.y)>.40: return false
	# Sample beyond the near face. Tall walls and unsupported landings stay impassable.
	var edge:Vector3=barrier.position
	var landing:=edge+forward*.53
	var upper:=Vector3(landing.x,base.y+1.62,landing.z)
	var top:=space.intersect_ray(PhysicsRayQueryParameters3D.create(upper,upper-Vector3.UP*1.49,1,[get_rid()]))
	if top.is_empty() or top.normal.y<.78: return false
	var destination:Vector3=top.position+Vector3.UP*.045
	var vault:=false
	if destination.y-base.y<.95 and sprint:
		var beyond:=Vector3(edge.x,base.y+1.26,edge.z)+forward*1.33
		var landing_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(beyond,beyond-Vector3.UP*1.53,1,[get_rid()]))
		if not landing_hit.is_empty() and absf(landing_hit.position.y-base.y)<.24 and landing_hit.normal.y>.78:
			destination=landing_hit.position+Vector3.UP*.045
			vault=true
	var clearance:=PhysicsShapeQueryParameters3D.new()
	clearance.shape=capsule
	clearance.transform=Transform3D(Basis.IDENTITY,destination+Vector3.UP*(capsule.height*.5+.035))
	clearance.collision_mask=1
	clearance.exclude=[get_rid()]
	if not space.intersect_shape(clearance,1).is_empty(): return false
	return begin_traverse(destination,vault)

func advance_traverse(dt:float) -> void:
	var target:=traverse_points[0]
	var step:=(target-position).limit_length(dt*5.)
	var contact:=move_and_collide(step)
	if contact!=null or position.distance_to(target)<.014: traverse_points.pop_front()
	velocity=Vector3.ZERO
	pivot.rotation=Vector3(pitch,yaw,0.)

func _physics_process(dt: float) -> void:
	if not traverse_points.is_empty():
		advance_traverse(dt)
		return
	if not automated:
		var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		command = (keyboard + touch_vector).limit_length()
		sprint = Input.is_action_pressed("sprint") or touch_sprint or (not mobile_control and touch_vector.length() > 0.92)
		walk_only=Input.is_action_pressed("walk")
	ready_left=maxf(0.,ready_left-dt)
	melee_pose=maxf(0.,melee_pose-dt)
	draw_pose=maxf(0.,draw_pose-dt)
	var wants_crouch := touch_crouch or (not automated and Input.is_action_pressed("crouch"))
	slide_left=maxf(0.,slide_left-dt)
	if slide_enabled and wants_crouch and not crouching and sprint and is_on_floor():
		var planar:=Vector3(velocity.x,0.,velocity.z)
		if planar.length()>4.2:
			slide_heading=planar.normalized()
			slide_left=.64
	wants_crouch=wants_crouch or slide_left>0.
	if wants_crouch or (crouching and can_stand()):
		crouching=wants_crouch
	capsule.height=1.20 if crouching else 1.84
	body_shape.position.y=capsule.height*.5
	var was_on_floor:=is_on_floor()
	if was_on_floor:
		velocity.y=0.0
		if not crouching and (jump_pending or (not automated and Input.is_action_just_pressed("jump"))):
			if try_parkour():
				jump_pending=false
				return
			velocity.y=6.25
	jump_pending=false
	var direction := Vector3(command.x, 0.0, command.y).rotated(Vector3.UP, yaw)
	var fast:=sprint and not crouching and not walk_only and command.length()>.80
	var speed := 1.65 if crouching else 6.65 if fast else 4.05 if command.length()>.66 and not walk_only else 2.35
	if aiming: speed=minf(speed,2.65)
	elif operative==OPERATIVES.NOVA and not crouching: speed*=OPERATIVES.NOVA_SPEED
	dodge_recovery=maxf(0.,dodge_recovery-dt)
	if (dodge_pending or (not automated and Input.is_action_just_pressed("dodge"))) and is_on_floor() and dodge_recovery==0.:
		dodge_heading=direction.normalized() if direction.length_squared()>.05 else Vector3.FORWARD.rotated(Vector3.UP,yaw)
		dodge_left=.22
		dodge_recovery=.75
		slide_left=0.
	dodge_pending=false
	if slide_left>0.:
		direction=slide_heading
		speed=lerpf(3.2,9.5,slide_left/.64)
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
	if aiming or ready_left>0. or (armed and horizontal<.26):
		suit.rotation.y=lerp_angle(suit.rotation.y,yaw+PI,1.0-exp(-16.0*dt))
	elif direction.length_squared()>.01 and horizontal>.10:
		var heading := atan2(direction.x,direction.z)
		suit.rotation.y=lerp_angle(suit.rotation.y,heading,1.0-exp(-14.0*dt))
	suit.scale.y=lerpf(suit.scale.y,.70 if crouching else 1.0,1.0-exp(-13.0*dt))
	var clip := "stance/idle"
	if not is_on_floor(): clip="stance/airborne"
	elif crouching: clip="stance/crouch" if horizontal<.16 else "walk"
	elif horizontal>.16: clip="stance/sprint" if fast and horizontal>4.9 else "run" if horizontal>3.5 else "walk"
	elif absf(angle_difference(last_yaw,yaw))>.022: clip="stance/turn"
	last_yaw=yaw
	if slide_left>0.: clip="stance/slide"
	elif dodge_left>0: clip="stance/dodge"
	elif reaction>0: clip="stance/hit"
	elif landing_pose>0 and is_on_floor(): clip="stance/land"
	elif melee_pose>0. and is_on_floor():
		clip="stance/melee"
	elif (pickup_pose>0. or draw_pose>0.) and is_on_floor():
		clip="stance/pickup"
	elif activation_left>0. and horizontal<.28 and is_on_floor():
		clip="stance/cloak"
	elif armed and not crouching and is_on_floor() and horizontal>=.26:
		if reloading: clip="stance/reload_walk"
		elif aiming or ready_left>0.: clip="stance/aim_back" if command.y>.2 else "stance/aim_walk"
	elif armed and horizontal<.26 and is_on_floor():
		clip="stance/reload" if reloading else "stance/fire" if weapon_pose>.32 else "stance/aim" if aiming else "stance/hold"
	if animator.current_animation!=clip:
		var previous:=String(animator.current_animation)
		var gait_phase:=-1.
		if previous in LOCOMOTION and clip in LOCOMOTION:
			gait_phase=fposmod(animator.current_animation_position,animator.current_animation_length)/animator.current_animation_length
		animator.play(clip,.09 if clip in ["stance/fire","stance/land","stance/hit"] else .18)
		if gait_phase>=0. and clip!="stance/reload_walk": animator.seek(gait_phase*animator.current_animation_length)
	var cycle_rate := 1.0
	match clip:
		"walk","stance/aim_walk","stance/aim_back": cycle_rate=clampf(horizontal/(1.6 if crouching else 2.6),.48,1.4)
		"run": cycle_rate=clampf(horizontal/4.7,.65,1.4)
		"stance/sprint": cycle_rate=clampf(horizontal/5.9,.90,1.32)
		"stance/reload","stance/reload_walk": cycle_rate=animator.current_animation_length/WEAPONS.RELOAD[weapon_slot]
	animator.speed_scale=lerpf(animator.speed_scale,cycle_rate,1.-exp(-17.*dt))
	if is_on_floor() and horizontal>.25:
		footstep_timer-=dt
		if footstep_timer<=0.0:
			footstep.emit()
			footstep_timer=clampf(.70-horizontal*.072,.24,.66)
	else:
		footstep_timer=0.0
	pivot.position.y=lerpf(pivot.position.y,1.04 if crouching else 1.52,1.0-exp(-10.0*dt))
	pivot.rotation=Vector3(pitch,yaw,0.)
	var indoor := camera_indoor or (absf(position.x)<3.7 and position.z< -5.0 and position.z> -15.0)
	boom.spring_length=lerpf(boom.spring_length,2.10 if aiming else 2.72 if indoor else 4.05,1.0-exp(-8.0*dt))
	var shoulder:=0.
	if aiming:
		shoulder=.39*clampf(boom.get_hit_length()/maxf(.01,boom.spring_length),0.,1.)
		var side:=pivot.global_basis.x.normalized()
		var ray:=PhysicsRayQueryParameters3D.create(pivot.global_position,pivot.global_position+side*(shoulder+.20),1)
		var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty(): shoulder=minf(shoulder,maxf(0.,pivot.global_position.distance_to(hit.position)-.20))
	boom.position.x=lerpf(boom.position.x,shoulder,1.0-exp(-11.*dt))
	view.fov=lerpf(view.fov,51. if aiming else 66.,1.0-exp(-11.*dt))
	pickup_pose=maxf(0.,pickup_pose-dt)
	update_weapon_mount()
	support_target.global_position=weapon_socket.to_global(SUPPORT_GRIPS[weapon_slot])
	support_pole.global_position=suit.to_global(Vector3(.75,.82,.28))
	var ready:=aiming or ready_left>0.
	var usable:=armed and not reloading and melee_pose<=0. and pickup_pose<=0. and draw_pose<=0. and dodge_left<=0. and slide_left<=0. and reaction<=0.
	var aiming_frame:=Basis(Vector3.UP,yaw)
	var carry_height:=1.16 if operative==OPERATIVES.NOVA else 1.26
	var hand_height:=.88 if crouching else carry_height
	var recoil_offset:=weapon_pose*.055 if ready and not reloading else 0.
	trigger_target.global_position=global_position+aiming_frame*Vector3(.23,hand_height-(.20 if not ready else 0.),(-.31 if ready else -.24)+recoil_offset)
	trigger_pole.global_position=global_position+aiming_frame*Vector3(.70,hand_height-.32,.10)
	trigger_hand.influence=move_toward(trigger_hand.influence,1. if usable and (ready or horizontal<2.8) else 0.,dt*10.)
	support_hand.influence=move_toward(support_hand.influence,1. if usable and ready and weapon_slot!=1 else 0.,dt*9.)
	suit.rotation.z=lerpf(suit.rotation.z,-.16 if dodge_left>0 else 0.,1.-exp(-14.*dt))
