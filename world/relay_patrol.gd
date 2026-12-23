extends Node3D

const ROBOT=preload("res://enemies/watcher.gd")
const APPROACH:=[Vector2(0.,16.15),Vector2(3.28,16.75),Vector2(3.25,21.)]
const POSITION:=Vector3(3.75,.045,24.15)
const LIMITS:=Rect2(.35,18.90,4.85,10.25)
const KEY:=&"relay_patrol"
var city:Node3D
var unit:Node3D
var cleared:=false
var announced:=false
var beacon:Label3D

func install(world:Node3D) -> void:
	city=world
	cleared=city.campaign.state.collected.has(KEY)
	if cleared: return
	beacon=Label3D.new()
	beacon.position=Vector3(3.28,2.47,16.75)
	beacon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	beacon.pixel_size=.005
	beacon.font_size=35
	beacon.outline_size=8
	beacon.modulate=Color("#ffd6a1")
	beacon.text="◆  RELAY ROAD PATROL"
	beacon.visibility_range_end=44.
	beacon.no_depth_test=false
	add_child(beacon)

func marker() -> Dictionary:
	var at:Vector3=unit.position if is_instance_valid(unit) and not cleared else POSITION
	return {"position":at,"name":"Relay Road Patrol","done":cleared}

func tick(dt:float) -> void:
	if cleared: return
	beacon.visible=city.tracked_activity==KEY
	var at:Vector3=city.runner.position
	var distance:=at.distance_squared_to(POSITION)
	if distance>36.*36.:
		if is_instance_valid(unit):
			remove_child(unit)
			unit.queue_free()
			unit=null
		return
	if not is_instance_valid(unit): spawn()
	if not announced and at.z>15.5 and distance<15.*15.:
		announced=true
		var help:="ECHO-X1 ready · AIM, FIRE or PULSE · MELEE up close" if city.mobile_session else "1 equips ECHO-X1 · RMB aim · LMB fire · Q disrupt · F melee"
		city.hud.flash(help)
		city.hud.announce("RELAY ROAD PATROL / DEFEAT THE SENTINEL")
	unit.step(dt,city.combat_point(),city.detection_stealth())

func spawn() -> void:
	unit=ROBOT.new()
	unit.ground=true
	unit.base_health=74
	unit.callsign="SENTINEL / ROAD PATROL"
	unit.pursuit_limits=LIMITS
	unit.position=POSITION
	unit.route=PackedVector3Array([POSITION,Vector3(2.62,.045,23.4),Vector3(3.42,.045,25.4)])
	add_child(unit)
	city.bind_robot(unit)
	unit.destroyed.connect(func():
		cleared=true
		beacon.hide()
		if city.campaign.state.collect(KEY):
			city.campaign.persist()
			city.integrity=mini(city.maximum_integrity(),city.integrity+18)
			city.hud.announce("ROAD SECURED  /  +20 XP  ·  +1 SALVAGE")
			city.audio.play_at(&"reward",POSITION))
