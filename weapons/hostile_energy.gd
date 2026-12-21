extends Node3D

const LIMIT := 16
const SPEED := 15.5
const WORLD_AND_PLAYER := 3

var city: Node3D
var active: Array[Dictionary] = []
var lights: Array[MeshInstance3D] = []
var fired := 0
var impacts := 0
var blocked := 0

func install(world: Node3D) -> void:
	city=world
	if DisplayServer.get_name()=="headless": return
	var mesh:=SphereMesh.new()
	mesh.radius=.092
	mesh.height=.184
	mesh.radial_segments=8
	mesh.rings=4
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("#ffab68")
	paint.emission_enabled=true
	paint.emission=Color("#ff6845")
	paint.emission_energy_multiplier=1.6
	mesh.material=paint
	for index in LIMIT:
		var visual:=MeshInstance3D.new()
		visual.mesh=mesh
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.hide()
		add_child(visual)
		lights.append(visual)

func launch(at: Vector3, target: Vector3, damage: int, reach: float) -> bool:
	if active.size()>=LIMIT or at.distance_squared_to(target)<.01: return false
	var visual: MeshInstance3D
	for candidate in lights:
		if not candidate.visible:
			visual=candidate
			visual.global_position=at
			visual.show()
			break
	active.append({"at":at,"from":at,"heading":at.direction_to(target),"left":reach,"damage":damage,"visual":visual})
	fired+=1
	return true

func clear() -> void:
	for bolt in active:
		if bolt.visual!=null: bolt.visual.hide()
	active.clear()

func step(dt: float) -> void:
	if active.is_empty(): return
	var space:=get_world_3d().direct_space_state
	for index in range(active.size()-1,-1,-1):
		var bolt:=active[index]
		var travel:=minf(bolt.left,SPEED*dt)
		var next: Vector3=bolt.at+bolt.heading*travel
		var query:=PhysicsRayQueryParameters3D.create(bolt.at,next,WORLD_AND_PLAYER)
		query.hit_from_inside=true
		var hit:=space.intersect_ray(query)
		if not hit.is_empty():
			if hit.collider==city.runner or (city.mounted() and hit.collider==city.fleet.current):
				impacts+=1
				city.damage_player(bolt.damage,bolt.from)
			else: blocked+=1
		if not hit.is_empty() or bolt.left<=travel:
			if bolt.visual!=null: bolt.visual.hide()
			active.remove_at(index)
		else:
			bolt.at=next
			bolt.left-=travel
			if bolt.visual!=null: bolt.visual.global_position=next
