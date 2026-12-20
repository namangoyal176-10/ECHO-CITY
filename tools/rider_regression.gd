extends SceneTree

const WORLD = preload("res://exchange.tscn")
const POSE = preload("res://vehicles/rider_pose.gd")
const ROUTE = preload("res://world/expanse_layout.gd")
var highest_contact_error := 0.
var failed := false

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	if ok: return
	failed = true
	push_error("Phase 3I: "+message)

func frames(count: int) -> void:
	for i in range(count): await physics_frame

func contacts(fleet, ride, stage: String) -> void:
	for label: StringName in ride.contacts:
		var error: float = fleet.rider.contact_error(ride,label)
		highest_contact_error = maxf(highest_contact_error,error)
		expect(error < .035, "%s %s %s contact error %.4f m" % [ride.variant,stage,label,error])

func run() -> void:
	var city = WORLD.instantiate()
	root.add_child(city)
	await frames(8)
	var fleet = city.fleet
	var runner = city.runner
	fleet.automated = true
	runner.automated = true
	expect(fleet.practice and not city.save_enabled, "rider test must use isolated vehicle practice")
	for id: StringName in [&"bike",&"suv"]:
		var ride: CharacterBody3D = fleet.traffic[id]
		var bike := id==&"bike"
		var count := 2 if bike else 4
		ride.position = Vector3(3.25,.04,110. if bike else 153.)
		ride.rotation.y = PI
		runner.position = ride.position + Vector3(1.65,.02,0.)
		await frames(2)
		expect(fleet.rider.phase==POSE.Phase.APPROACH, "on-foot approach state")
		expect(fleet.interact() and fleet.current==ride, "interact to mount "+str(id))
		expect(fleet.rider.phase==POSE.Phase.MOUNT and fleet.blend_view.current and fleet.blend_target==ride.view, "mount state and view")
		expect(not runner.animator.is_playing() and runner.suit.get_parent()==ride.sprung, "mounted pose owns skeleton")
		await frames(25)
		expect(fleet.rider.phase==POSE.Phase.IDLE, "seated idle")
		contacts(fleet,ride,"idle")
		var blocker:=Node3D.new()
		city.add_child(blocker)
		city.block(ride.pivot.global_position+ride.pivot.global_basis.z*1.65,Vector3(2.7,2.2,.6),"steel",true,blocker)
		await frames(4)
		expect(ride.arm.get_hit_length()<ride.arm.spring_length-.5, "chase camera shortens against a wall")
		blocker.queue_free()
		await frames(4)
		expect(ride.wheels.size()==count,"wheel count")
		if not bike:
			var head: int = fleet.rider.skeleton.find_bone("head_end")
			var helmet: Vector3 = ride.sprung.to_local(fleet.rider.joint(head))
			expect(helmet.y < 1.89 and helmet.y > 1.53 and helmet.x < -.15, "helmet inside driver-side roof envelope")

		var camera_distance: float=ride.arm.spring_length
		var before := wheel_angles(ride)
		fleet.test_axes=Vector2(0.,-1.)
		await frames(9)
		expect(fleet.rider.phase==POSE.Phase.START, "accelerating pose")
		await frames(20)
		expect(fleet.rider.phase==POSE.Phase.RIDE, "normal riding pose")
		expect(ride.arm.spring_length>camera_distance+.12 and ride.view.current, "speed-based chase distance")
		expect(ride.arm.shape is SphereShape3D and ride.arm.collision_mask==1, "collision-aware chase camera")
		before=wheel_angles(ride)
		await frames(3)
		check_spin(before,ride,1., "forward displacement")

		fleet.test_axes=Vector2(-.72,-1.)
		await frames(8)
		expect(fleet.rider.phase==POSE.Phase.LEFT and ride.sprung.rotation.z>(.04 if bike else .022), "left pose and visual lean")
		contacts(fleet,ride,"left steer")
		for i in range(ride.wheels.size()):
			var steering: float=ride.wheels[i].get_parent_node_3d().rotation.y
			expect(steering>.10 if ride.wheel_front[i] else is_zero_approx(steering), "steer only front tire pivots")
		fleet.test_axes=Vector2(.8,-1.)
		await frames(16)
		expect(fleet.rider.phase==POSE.Phase.RIGHT and ride.sprung.rotation.z<(-.04 if bike else -.022),"right pose and visual lean")
		contacts(fleet,ride,"right steer")

		fleet.test_axes=Vector2.ZERO
		fleet.test_brake=true
		await frames(3)
		expect(fleet.rider.phase==POSE.Phase.BRAKE, "braking pose")
		await frames(62)
		expect(absf(ride.speed)<.05 and absf(ride.sprung.rotation.z)<.01,"stop and return to upright")
		before=wheel_angles(ride)
		await frames(12)
		check_spin(before,ride,0., "stationary")
		fleet.test_brake=false
		fleet.test_axes=Vector2(0.,1.)
		await frames(13)
		before=wheel_angles(ride)
		await frames(7)
		check_spin(before,ride,-1.,"reverse displacement")
		fleet.test_axes=Vector2.ZERO
		fleet.test_brake=true
		await frames(35)
		expect(fleet.exit(),"safe dismount "+str(id))
		expect(fleet.rider.phase==POSE.Phase.DISMOUNT and fleet.blend_view.current and fleet.blend_target==runner.view and runner.collision_layer==2, "dismount and controls restored")
		await frames(21)
		expect(runner.view.current, "walking camera regains control after blending")
		expect(runner.suit.get_parent()==runner and runner.suit.position.is_zero_approx() and runner.animator.is_playing(), "on-foot animation restored")
		fleet.test_brake=false

	var labels := 0
	for sign: Node in city.find_children("*","Label3D",true,false):
		if not String(sign.text).begins_with("FLOODLINE"): continue
		var south: bool = sign.global_position.z < (350. if "CULVERT" in sign.text else ROUTE.RIVER_SOUTH)
		var alignment: float = sign.global_basis.z.dot(Vector3.FORWARD if south else Vector3.BACK)
		expect(not sign.double_sided and alignment>.99,"Floodline sign faces its approach")
		labels+=1
	expect(labels==6, "both approaches at each bridge and culvert have signs")
	for z:float in [347.4,362.,380.4]:
		var from:=Vector3(-40.,-.15,z)
		var floor_hit:Dictionary=city.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from-Vector3.UP*3.2,1))
		expect(not floor_hit.is_empty(),"continuous culvert floor sample at z="+str(z))
	print("PHASE3I_RIDER completed=",not failed," max_contact_error_m=",highest_contact_error," signs=",labels)
	quit(1 if failed else 0)

func wheel_angles(ride: CharacterBody3D) -> PackedFloat32Array:
	var angles := PackedFloat32Array()
	for wheel: Node3D in ride.wheels: angles.append(wheel.rotation.x)
	return angles

func check_spin(before: PackedFloat32Array, ride: CharacterBody3D, sign_expected: float, stage: String) -> void:
	for i in range(before.size()):
		var spin: float = angle_difference(before[i],ride.wheels[i].rotation.x)
		var valid := absf(spin)<.004 if sign_expected==0. else spin*sign_expected>.012
		expect(valid,"%s %s wheel %d spin %f" % [ride.variant,stage,i,spin])
