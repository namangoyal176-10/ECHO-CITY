extends Node3D

signal defeated_core

const OPTICS=preload("res://enemies/optics.gd")
const DIFFICULTY=preload("res://enemies/combat_difficulty.gd")
const SHELL=preload("res://assets/art6/essentials/Enemy_Trilobite.glb")
const MAX_HEALTH:=450
const CLOSED_CORE := [Color("#ffa14f"),Color("#ff896b"),Color("#ffb1e7")]
enum Attack { SWEEP, RUPTURE, RINGS }

var city:Node3D
var health:=MAX_HEALTH
var maximum_health:=MAX_HEALTH
var difficulty:=1
var defeated:=false
var ground:=true
var disrupted:=0.
var phase:=0
var attack:=Attack.SWEEP
var warning_left:=0.
var next_attack:=1.7
var locked_at:=Vector3.ZERO
var axis:=Vector3.FORWARD
var attacks:=0
var impact_left:=0.
var shell:Node3D
var animator:AnimationPlayer
var core:MeshInstance3D
var warning_shapes:Array[MeshInstance3D]=[]
var weak_material:StandardMaterial3D
var warning_material:StandardMaterial3D
var warning_lane:BoxMesh
var warning_rupture:CylinderMesh
var warning_ring:CylinderMesh
var target:Area3D
var contact:StaticBody3D

func assemble(world:Node3D) -> void:
	city=world
	configure_difficulty(city.difficulty)
	shell=SHELL.instantiate()
	shell.scale=Vector3(1.03,.93,.78)
	add_child(shell)
	animator=shell.find_children("*","AnimationPlayer",true,false).front()
	animator.get_animation("Idle").loop_mode=Animation.LOOP_LINEAR
	animator.play("Idle")
	for mesh:MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		for index in range(mesh.mesh.get_surface_count()):
			var source:=mesh.get_active_material(index) as BaseMaterial3D
			if source==null or source.emission_enabled: continue
			var finish:=source.duplicate() as BaseMaterial3D
			finish.albedo_color=Color("#71838e")
			finish.metallic=.77
			finish.roughness=.40
			mesh.set_surface_override_material(index,finish)
	target=Area3D.new()
	target.collision_layer=4
	target.collision_mask=0
	target.set_meta(&"energy_target",self)
	target.position=Vector3(0,1.28,-.60)
	add_child(target)
	var hit:=CollisionShape3D.new()
	var volume:=SphereShape3D.new()
	volume.radius=.64
	hit.shape=volume
	target.add_child(hit)
	contact=StaticBody3D.new()
	contact.collision_layer=32
	contact.collision_mask=0
	var chassis:=CollisionShape3D.new()
	var hull:=CapsuleShape3D.new()
	hull.height=2.15
	hull.radius=.88
	chassis.shape=hull
	chassis.position.y=1.08
	contact.add_child(chassis)
	add_child(contact)
	weak_material=new_finish(Color("#ff995a"),false)
	weak_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	core=OPTICS.mount(&"guardian",weak_material)
	target.add_child(core)
	warning_material=new_finish(Color("#ff59478f"),true)
	for side in [-1.,1.]:
		var relay:=OPTICS.mount(&"titan",weak_material)
		shell.add_child(relay)
		relay.position=Vector3(side*.63,1.65,-.65)
		relay.rotation.y=side*.47

	warning_lane=BoxMesh.new()
	warning_lane.size=Vector3(2.4,.03,18.)
	warning_rupture=warning_disc(3.25)
	warning_ring=warning_disc(2.10)
	for index in range(3):
		var projection:=MeshInstance3D.new()
		projection.top_level=true
		projection.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		projection.material_override=warning_material
		add_child(projection)
		projection.hide()
		warning_shapes.append(projection)

func new_finish(color:Color,transparent:bool) -> StandardMaterial3D:
	var finish:=StandardMaterial3D.new()
	finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.albedo_color=color
	finish.emission_enabled=true
	finish.emission=color
	if transparent: finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	return finish

func configure_difficulty(index:int) -> void:
	var fraction:=float(health)/maximum_health
	difficulty=index
	maximum_health=roundi(MAX_HEALTH*DIFFICULTY.HEALTH[index])
	health=roundi(maximum_health*fraction)

func weakpoint() -> Vector3:
	return target.global_position

func apply_pulse(duration:float) -> void:
	if defeated: return
	disrupted=maxf(disrupted,maxf(3.4,duration))
	warning_left=0.
	next_attack=maxf(next_attack,1.1)
	clear_warning()
	city.hud.flash("GUARDIAN CORE EXPOSED / Fire into the cyan ring.")

func receive_energy(amount:int,_disable:float,_source:=Vector3.INF) -> void:
	if defeated or disrupted<=0.: return
	health=maxi(0,health-amount)
	var next_phase:=2 if health<=maximum_health/3. else 1 if health<=maximum_health*2./3. else 0
	if next_phase!=phase and health>0:
		phase=next_phase
		disrupted=0.
		next_attack=1.05
		city.hud.flash("GUARDIAN / "+["Sweep protocols","Rupture protocol online","Containment ring protocol"][phase])
	if health==0:
		defeated=true
		contact.set_deferred("collision_layer",0)
		warning_left=0.
		clear_warning()
		target.set_deferred("collision_layer",0)
		if DisplayServer.get_name()!="headless":
			var flare:=create_tween()
			flare.tween_property(core,"scale",Vector3.ONE*1.45,.16).set_trans(Tween.TRANS_QUAD)
			flare.tween_property(core,"scale",Vector3.ONE*.03,.33).set_trans(Tween.TRANS_QUAD)
			flare.tween_callback(core.hide)
		else: core.hide()
		animator.play("TurnOff",.16)
		weak_material.emission_energy_multiplier=.12
		city.audio.play_at(&"guardian_impact",global_position)
		city.audio.play_at(&"robot_offline",global_position)
		city.hud.announce("GUARDIAN OFFLINE   /   CONTAINMENT SECURED")
		defeated_core.emit()

func step(dt:float) -> void:
	if defeated: return
	if not animator.is_playing(): animator.play("Idle",.16)
	disrupted=maxf(0.,disrupted-dt)
	var visible_color:=Color("#79f9ff") if disrupted>0. else CLOSED_CORE[phase] as Color
	impact_left=maxf(0.,impact_left-dt)
	var tilt := -.15 if impact_left>0. else [-.07,-.13,-.10][attack] as float if warning_left>0. else .055 if disrupted>0. else 0.
	var roll:=.08*sin(warning_left*9.) if warning_left>0. and attack==Attack.RINGS else 0.
	shell.rotation.z=lerpf(shell.rotation.z,roll,1.-exp(-dt*9.))
	shell.rotation.x=lerpf(shell.rotation.x,tilt,1.-exp(-dt*9.))
	core.scale=Vector3.ONE*(1.+.037*sin(float(Time.get_ticks_msec()%1000)*TAU*.001)) if disrupted>0. else Vector3.ONE
	weak_material.albedo_color=visible_color
	weak_material.emission=visible_color
	if disrupted>0.: return
	if warning_left>0.:
		warning_left=maxf(0.,warning_left-dt)
		if warning_left==0.: resolve_attack()
		else:
			var flash := .5+.5*sin(warning_left*15.)
			warning_material.albedo_color=Color(1.,.25+flash*.23,.12,.43+flash*.24)
		return
	next_attack-=dt
	if next_attack<=0.: start_warning()
	else:
		var delta:Vector3=city.runner.position-global_position
		if Vector2(delta.x,delta.z).length()>.25:
			rotation.y=lerp_angle(rotation.y,atan2(-delta.x,-delta.z),clampf(dt*4.,0.,1.))

func start_warning() -> void:
	var destination:Vector3=city.runner.position
	if destination.distance_to(position)>21.:
		next_attack=.4
		return
	attack=Attack.SWEEP if phase==0 else Attack.RUPTURE if phase==1 else (Attack.SWEEP if attacks%2==0 else Attack.RINGS)
	locked_at=Vector3(destination.x,position.y+.035,destination.z)
	var ground_delta:Vector3=locked_at-position
	ground_delta.y=0.
	axis=ground_delta.normalized() if ground_delta.length()>.1 else Vector3.FORWARD
	warning_left=[1.30,1.0,.86][phase]*DIFFICULTY.WINDUP[difficulty]
	city.hud.flash("GUARDIAN WARNING / "+["Leave the marked beam lane.","Clear the impact circle.","Move out of the three rupture circles."][attack])
	city.audio.play_at(&"guardian_warning",position+Vector3.UP*1.4)
	match attack:
		Attack.SWEEP:
			var shape:=warning_shapes[0]
			shape.mesh=warning_lane
			shape.position=position+axis*9.+Vector3.UP*.035
			shape.rotation.y=atan2(axis.x,axis.z)
			shape.show()
		Attack.RUPTURE: circle(0,locked_at,warning_rupture)
		Attack.RINGS:
			for index in range(3): circle(index,locked_at+axis*float(index-1)*2.9,warning_ring)

func warning_disc(radius:float) -> CylinderMesh:
	var disc:=CylinderMesh.new()
	disc.top_radius=radius
	disc.bottom_radius=radius
	disc.height=.025
	disc.radial_segments=32
	return disc

func circle(index:int,at:Vector3,disc:CylinderMesh) -> void:
	var shape:=warning_shapes[index]
	shape.mesh=disc
	shape.position=at
	shape.rotation.y=0.
	shape.show()

func threatens(at:Vector3) -> bool:
	var flat:=Vector3(at.x,position.y+.035,at.z)
	var offset:=flat-position
	match attack:
		Attack.SWEEP: return offset.dot(axis)>0. and offset.dot(axis)<18. and absf(axis.cross(offset).y)<1.24
		Attack.RUPTURE: return flat.distance_to(locked_at)<3.25
		Attack.RINGS:
			for index in range(3):
				if flat.distance_to(locked_at+axis*float(index-1)*2.9)<2.10: return true
	return false

func resolve_attack() -> void:
	attacks+=1
	impact_left=.26
	clear_warning()
	if animator.has_animation("Attack"): animator.play("Attack",.10)
	city.audio.play_at(&"guardian_impact",locked_at)
	if threatens(city.runner.position):
		var cover:=false
		if attack==Attack.SWEEP:
			var beam:=PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.84,city.combat_point(),1)
			cover=not get_world_3d().direct_space_state.intersect_ray(beam).is_empty()
		if not cover: city.damage_player(roundi([23,29,36][phase]*DIFFICULTY.DAMAGE[difficulty]),global_position)
	next_attack=[1.75,1.40,1.1][phase]*DIFFICULTY.RECOVERY[difficulty]

func clear_warning() -> void:
	for shape in warning_shapes: shape.hide()

func reset_attempt() -> void:
	if defeated: return
	health=maximum_health
	phase=0
	disrupted=0.
	warning_left=0.
	next_attack=1.9
	clear_warning()
