extends RefCounted

const ROAD_DIFF = "res://assets/art6/asphalt_diff.jpg"
const ROAD_NORMAL = "res://assets/art6/asphalt_normal.jpg"
const ROAD_ORM = "res://assets/art6/asphalt_orm.jpg"
const NIGHT = "res://assets/art6/night_sky.hdr"

static func road_finish(tint: Color, metres := 2.) -> ORMMaterial3D:
	var finish:=ORMMaterial3D.new()
	finish.albedo_color=tint
	finish.albedo_texture=load(ROAD_DIFF)
	finish.orm_texture=load(ROAD_ORM)
	finish.normal_enabled=true
	finish.normal_texture=load(ROAD_NORMAL)
	finish.normal_scale=.62
	finish.uv1_triplanar=true
	finish.uv1_world_triplanar=true
	finish.uv1_scale=Vector3.ONE/metres
	finish.uv1_triplanar_sharpness=4.
	finish.roughness=.83
	return finish

static func install(city: Node3D) -> void:
	var street:=Node3D.new()
	street.name="RelayStreetArt"
	city.add_child(street)
	city.materials.pave.albedo_color=Color("#9b9fa2")
	# Recessed windows, canopies, balcony beams and utility runs are visual, outside the street clearances.
	for address in [
		[Vector3(-7.89,2.58,8.7),PI*.5,4.35,"amber"],
		[Vector3(7.96,2.58,-12.05),-PI*.5,4.0,"cyan"],
		[Vector3(-7.96,2.72,-8.7),PI*.5,4.5,"amber"],
	]:
		var at:Vector3=address[0]
		var yaw:float=address[1]
		var outside:=Vector3.FORWARD.rotated(Vector3.UP,yaw)
		var panel:Node3D=city.kit("WallWindow_Straight",at,Vector3(address[2],1.69,.28),yaw,street)
		var eave:=Node3D.new()
		eave.position=panel.position+Vector3.UP*.98-outside*.44
		eave.rotation.y=yaw
		street.add_child(eave)
		city.block(Vector3.ZERO,Vector3(address[2]+.28,.16,1.02),"conduit",false,eave)
		city.block(Vector3(0,-.052,.45),Vector3(address[2]-.24,.025,.058),address[3],false,eave)
	# Ground the service frontage with reused props outside the player and vehicle route.
	city.solid_kit("Prop_Crate_Tarp",Vector3(-7.02,.39,10.82),Vector3(.94,.78,.89),.12,street)
	for where in [Vector3(6.91,3.38,9.2),Vector3(-7.18,3.32,11.3),Vector3(-7.20,3.30,-1.1)]:
		city.lamp(where,where+Vector3(0,-3.3,-1.09),Color("#ffca90"),1.38,false)
	for side in [-1.,1.]:
		for z in [-13.,-4.,5.,14.]:
			var gutter:=Vector3(side*5.70,.022,z)
			city.block(gutter,Vector3(.24,.013,1.14),"steel",false,street)
		for z in [-14.5,-7.2,1.1,10.5]:
			city.block(Vector3(side*5.90,.042,z),Vector3(.13,.035,1.72),"paint",false,street)
	for at in [Vector3(-4.32,.018,11.78),Vector3(4.02,.018,6.2),Vector3(4.13,.018,-7.7)]:
		city.block(at,Vector3(1.02,.019,.68),"steel",false,street)
	for lane in [-1.,1.]:
		for z in [2.65,2.96,3.27,3.58]:
			city.block(Vector3(lane*3.87,.024,z),Vector3(1.26,.009,.14),"paint",false,street)
	# Pavement insets sit above the original collision decks.
	for at in [Vector3(-6.25,.017,-3.1),Vector3(6.28,.017,3.3),Vector3(6.29,.017,11.4)]:
		city.block(at,Vector3(.82,.010,1.52),"pave",false,street)
	for entry in [
		[Vector3(-7.67,3.25,8.6),"EXCHANGE / HOLD FOR RELIEF",PI*.5],
		[Vector3(7.8,3.60,-12.2),"SERVICE ACCESS", -PI*.5],
	]:
		city.marker(entry[1],entry[0],Color("#f2cfaa"),19,entry[2],street,true,17.)
