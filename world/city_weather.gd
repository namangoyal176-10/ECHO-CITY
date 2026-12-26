extends Node3D

const LABELS:=["Clear","Rain","Fog"]
var mode:=0
var mist:Environment
var sun:DirectionalLight3D
var road:BaseMaterial3D
var particles:GPUParticles3D
var elapsed:=0.
var bolt:=0.

func bind(env:Environment, key:DirectionalLight3D, asphalt:BaseMaterial3D) -> void:
	mist=env
	sun=key
	road=asphalt
	if DisplayServer.get_name()=="headless": return
	particles=GPUParticles3D.new()
	particles.amount=180
	particles.emitting=false
	particles.lifetime=.75
	particles.local_coords=false
	particles.visibility_aabb=AABB(Vector3(-12,-9,-12),Vector3(24,14,24))
	var movement:=ParticleProcessMaterial.new()
	movement.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	movement.emission_box_extents=Vector3(9.,.35,9.)
	movement.direction=Vector3(.16,-1.,.13)
	movement.spread=6.
	movement.initial_velocity_min=12.
	movement.initial_velocity_max=15.
	movement.gravity=Vector3(1,-5,1)
	particles.process_material=movement
	var dash:=QuadMesh.new()
	dash.size=Vector2(.011,.23)
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color=Color("#7daac2a4")
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	dash.material=material
	particles.draw_pass_1=dash
	add_child(particles)

func tick(dt:float, at:Vector3, quality:int, indoors:bool, outdoor_distance:=false,market:=false) -> void:
	elapsed+=dt
	bolt=maxf(0.,bolt-dt)
	var storm:=mode==1
	if storm and quality==2 and elapsed>=24.:
		elapsed=0.
		bolt=.16
	if particles!=null:
		position=at+Vector3.UP*5.3
		particles.emitting=storm and quality>0 and not indoors
	var fog:=.0038 if indoors else .024 if mode==2 else .012 if storm else .0048 if market else .0057 if outdoor_distance else .0067
	mist.fog_density=lerpf(mist.fog_density,fog,minf(1.,dt*2.))
	road.roughness=lerpf(road.roughness,.43 if storm else .84,minf(1.,dt*2.))
	sun.light_energy=lerpf(sun.light_energy,(.89 if storm else 1.16 if market else 1.08)+bolt*2.1,minf(1.,dt*8.))
	sun.light_color=sun.light_color.lerp(Color("#e7e5ff") if market else Color("#c4dafa"),minf(1.,dt*1.5))
