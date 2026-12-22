extends Node3D

const DRONE=preload("res://assets/art6/essentials/Enemy_EyeDrone.glb")
const FIRST_GATE:=176.
const LAST_GATE:=337.
const LOCK_TIME:=1.15
const STRIKE_SPEED:=8.5

var city:Node3D
var drone:Node3D
var clock:=4.
var escaped:=false
var strikes:=0
var tracking:=false

func install(world:Node3D) -> void:
	city=world
	escaped=bool(city.config.get_value("Vehicles","ReliefLostPursuit",false))

func tick(dt:float, carrier:CharacterBody3D) -> void:
	var loaded:bool=carrier!=null and city.fleet.dispatch_phase==1 and carrier.variant==city.fleet.cargo_vehicle
	if not loaded or escaped:
		stop()
		return
	var at:=carrier.global_position
	if tracking and at.z>=LAST_GATE:
		escaped=true
		city.config.set_value("Vehicles","ReliefLostPursuit",true)
		city.write_progress()
		city.hud.flash("Watcher lost at Floodline · continue to the Glassline depot")
		stop()
		return
	if at.z<FIRST_GATE or absf(at.x-3.25)>22.:
		stop()
		return
	if at.z>=LAST_GATE: return
	if not tracking:
		begin(at)
	var origin:Vector3=drone.global_position
	var follow:=at+Vector3(0.,3.10,-6.0)
	var step:=origin.move_toward(follow,dt*clampf(absf(carrier.speed)+3.,8.,30.))
	if clear(origin,step,carrier): drone.global_position=step
	else: drone.global_position=origin.move_toward(origin+Vector3.UP,dt*2.)
	var aim:=at+Vector3.UP*.65
	if drone.global_position.distance_to(aim)>.85: drone.look_at(aim)
	var prior:=clock
	clock-=dt
	if prior>LOCK_TIME and clock<=LOCK_TIME:
		city.hud.flash("WATCHER LOCK  /  Accelerate or break line of sight")
		city.audio.play_at(&"warning",drone.global_position)
	if clock>0.: return
	clock=4.2
	if absf(carrier.speed)>=STRIKE_SPEED or drone.global_position.distance_to(aim)>12.: return
	if clear(drone.global_position,aim,carrier):
		strikes+=1
		carrier.take_damage(6.)
		city.emitter.flash(drone.global_position,aim)
		city.audio.play_at(&"vehicle_impact",at)
		city.hud.flash("Relief carrier hit · build speed before the next lock")

func begin(at:Vector3) -> void:
	tracking=true
	clock=4.
	if drone==null:
		drone=DRONE.instantiate()
		drone.scale=Vector3.ONE*1.04
		add_child(drone)
		var motion:=drone.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
		motion.play("Idle")
	drone.position=at+Vector3(0.,3.45,-11.0)
	drone.show()
	city.hud.flash("A Watcher has the relief carrier · keep to Transit Spine")

func stop() -> void:
	if not tracking: return
	tracking=false
	drone.hide()

func clear(from:Vector3,to:Vector3,carrier:CharacterBody3D) -> bool:
	var ray:=PhysicsRayQueryParameters3D.create(from,to,1,[carrier.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
