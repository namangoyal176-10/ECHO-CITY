extends RefCounted

const LIMBS := {
	&"LeftGrip": [&"LeftArm", &"LeftForeArm", &"LeftHand"],
	&"RightGrip": [&"RightArm", &"RightForeArm", &"RightHand"],
	&"LeftFoot": [&"LeftUpLeg", &"LeftLeg", &"LeftFoot"],
	&"RightFoot": [&"RightUpLeg", &"RightLeg", &"RightFoot"],
}

enum Phase { ON_FOOT, APPROACH, MOUNT, IDLE, START, RIDE, FAST, LEFT, RIGHT, BRAKE, STOP, DISMOUNT }

var phase := Phase.ON_FOOT
var skeleton: Skeleton3D
var mount_time := 0.0
var dismount_time := 0.0
var previous_speed := 0.0
var stop_time := 0.0
var animated_bones := PackedInt32Array()
var response := 0.0
var hips := -1
var spine := -1
var chest := -1
var head := -1
var bones := {}
var ground_pose := {}
var entry := Vector3.ZERO
var entry_yaw := PI

func bind(raven: CharacterBody3D) -> void:
	skeleton = raven.suit.find_children("*", "Skeleton3D", true, false).front()
	hips = skeleton.find_bone("Hips")
	spine = skeleton.find_bone("Spine02")
	chest = skeleton.find_bone("Spine")
	head = skeleton.find_bone("Head")
	animated_bones = PackedInt32Array([spine, chest, head])
	for contact: StringName in LIMBS:
		var chain := PackedInt32Array()
		for bone: StringName in LIMBS[contact]:
			chain.append(skeleton.find_bone(bone))
		bones[contact] = chain
		animated_bones.append_array(chain)

func mount(raven: CharacterBody3D, vehicle: CharacterBody3D) -> void:
	ground_pose.clear()
	for index in range(skeleton.get_bone_count()):
		ground_pose[index] = skeleton.get_bone_pose_rotation(index)
	raven.animator.stop(true)
	skeleton.reset_bone_poses()
	raven.support_hand.active = false
	raven.trigger_hand.active = false
	raven.suit.reparent(vehicle.sprung, true)
	entry = raven.suit.position.limit_length(2.5)
	entry_yaw = raven.suit.rotation.y
	raven.suit.rotation = Vector3(0, entry_yaw, 0)
	mount_time = 0.
	response = 0.
	previous_speed = 0.
	stop_time = 0.
	phase = Phase.MOUNT
	tick(raven, vehicle, 0.)

func dismount(raven: CharacterBody3D) -> void:
	raven.suit.reparent(raven, true)
	raven.suit.rotation = Vector3(0., raven.yaw + PI, 0.)
	raven.suit.scale = Vector3.ONE
	raven.support_hand.active = true
	raven.trigger_hand.active = true
	raven.trigger_hand.influence = 0.
	raven.support_hand.influence = 0.
	raven.animator.play("stance/idle")
	raven.animator.advance(0.)
	phase = Phase.DISMOUNT
	dismount_time = .24
	entry = raven.suit.position
	raven.suit.position = entry

func on_foot(raven: CharacterBody3D, dt: float, near_vehicle: bool) -> void:
	if phase == Phase.DISMOUNT:
		dismount_time = maxf(0., dismount_time - dt)
		raven.suit.position = entry * smoothstep(0., .24, dismount_time)
		if dismount_time > 0.: return
	phase = Phase.APPROACH if near_vehicle else Phase.ON_FOOT

func tick(raven: CharacterBody3D, vehicle: CharacterBody3D, dt: float) -> void:
	mount_time += dt
	var speed := absf(float(vehicle.speed))
	var bike: bool = vehicle.variant == &"bike"
	var slowed := speed < previous_speed - .08
	stop_time = .22 if speed < .18 and previous_speed >= .18 else maxf(0., stop_time - dt)
	phase = Phase.IDLE
	if mount_time < .34: phase = Phase.MOUNT
	elif speed < .18: phase = Phase.STOP if stop_time > 0. else Phase.IDLE
	elif vehicle.braking and slowed: phase = Phase.BRAKE
	elif absf(vehicle.visual_steer) > .12: phase = Phase.LEFT if vehicle.visual_steer < 0. else Phase.RIGHT
	elif speed > 18.: phase = Phase.FAST
	elif speed < 3.6 and vehicle.throttle_ratio > .2: phase = Phase.START
	else: phase = Phase.RIDE
	previous_speed = speed
	var requested := clampf(speed / 24., 0., 1.) * .17
	if phase == Phase.START: requested += .07
	if phase == Phase.BRAKE: requested -= .14
	if phase == Phase.STOP: requested -= .065
	response = lerpf(response, requested, 1. - exp(-dt * 8.))
	var blend := smoothstep(0., .34, mount_time)
	var suit: Node3D = raven.suit
	suit.rotation.y = lerp_angle(entry_yaw, PI, blend)

	# Skeleton global poses are in skeleton space, and the imported rig is in centimetres.
	for index in animated_bones: skeleton.reset_bone_pose(index)
	bend(spine, Vector3.RIGHT, (.60 + response) if bike else .055 + response * .34)
	bend(chest, Vector3.FORWARD, float(vehicle.visual_steer) * (.10 if bike else .035))
	bend(head, Vector3.RIGHT, (-.52 - response * .70) if bike else -.055 - response*.22)
	if not bike: bend(head,Vector3.UP,-float(vehicle.visual_steer)*.10)
	var seat: Marker3D = vehicle.contacts[&"Seat"]
	suit.position += vehicle.sprung.to_local(seat.global_position) - vehicle.sprung.to_local(joint(hips))
	suit.position = entry.lerp(suit.position, blend)
	suit.position.y += sin(blend * PI) * .18

	for contact: StringName in bones:
		solve(bones[contact], vehicle.contacts[contact], vehicle.poles[contact])
	if blend < 1.:
		for index: int in ground_pose:
			var seated := skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
			if index in animated_bones: seated = skeleton.get_bone_pose_rotation(index)
			skeleton.set_bone_pose_rotation(index, ground_pose[index].slerp(seated, blend))
	elif not ground_pose.is_empty():
		for index: int in ground_pose:
			if index not in animated_bones: skeleton.reset_bone_pose(index)
		ground_pose.clear()

func bend(index: int, axis: Vector3, angle: float) -> void:
	var pose := skeleton.get_bone_global_pose(index)
	pose.basis = Basis(axis, angle) * pose.basis
	skeleton.set_bone_global_pose(index, pose)

func joint(index: int) -> Vector3:
	return skeleton.to_global(skeleton.get_bone_global_pose(index).origin)

func solve(chain: PackedInt32Array, contact: Marker3D, pole: Marker3D) -> void:
	var a := skeleton.get_bone_global_pose(chain[0]).origin
	var b := skeleton.get_bone_global_pose(chain[1]).origin
	var c := skeleton.get_bone_global_pose(chain[2]).origin
	var delta := skeleton.to_local(contact.global_position) - a
	var aim := delta.normalized()
	var upper := a.distance_to(b)
	var lower := b.distance_to(c)
	var reach := clampf(delta.length(), absf(upper - lower) + .2, upper + lower - .2)
	var projection := (upper * upper + reach * reach - lower * lower) / (2. * reach)
	var bend_toward := skeleton.to_local(pole.global_position) - a
	var normal := (bend_toward - aim * aim.dot(bend_toward)).normalized()
	var middle := a + aim * projection + normal * sqrt(maxf(0., upper * upper - projection * projection))
	align(chain[0], b - a, middle - a)
	b = skeleton.get_bone_global_pose(chain[1]).origin
	c = skeleton.get_bone_global_pose(chain[2]).origin
	align(chain[1], c - b, a + aim * reach - b)

	# Restore authored hand/foot roll relative to the contact basis.
	var tip := skeleton.get_bone_global_pose(chain[2])
	var frame := skeleton.global_basis.orthonormalized().inverse() * contact.global_basis.orthonormalized()
	tip.basis = frame * Basis(Vector3.UP, PI) * skeleton.get_bone_global_rest(chain[2]).basis
	skeleton.set_bone_global_pose(chain[2], tip)

func align(index: int, direction: Vector3, target: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(index)
	pose.basis = Basis(Quaternion(direction.normalized(), target.normalized())) * pose.basis
	skeleton.set_bone_global_pose(index, pose)

func contact_error(vehicle: CharacterBody3D, label: StringName) -> float:
	var index := hips if label == &"Seat" else int(bones[label][2])
	return joint(index).distance_to(vehicle.contacts[label].global_position)
