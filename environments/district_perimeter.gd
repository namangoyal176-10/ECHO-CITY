extends RefCounted

const UPLINK := Vector3(0.0, .05, 5.6)
const ROOF_RELAY := Vector3(-1.55, 4.38, -10.8)
const SUPPLY_GATE := Vector3(12.55, .65, -3.1)
const SUPPLY_CACHE := Vector3(14.14, .70, -3.17)
const MAP_AREA := Rect2(-8.95,-19.02,25.14,39.04)
const PORTALS := {
	"MERIDIAN TRANSIT BOOTH": Vector3(0,0,18.75),
	"HOSPITAL SERVICE ACCESS": Vector3(-8.45,0,10.6),
	"INDUSTRIAL / RESEARCH": Vector3(15.64,0,-2.5),
	"NEXUS HQ / METRO": Vector3(0,0,-18.52),
}

static func outside(at: Vector3) -> bool:
	return at.y < -1.20 or not MAP_AREA.has_point(Vector2(at.x, at.z))

static func build(city) -> AnimatableBody3D:
	# Continuous visible façade backs close the gaps behind the modular street buildings.
	city.block(Vector3(-8.48,2.0,-7.38),Vector3(.38,4.,22.78),"plaster",true)
	city.block(Vector3(-8.48,2.0,13.44),Vector3(.38,4.,10.70),"plaster",true)
	city.marker("LANTERN COURT",Vector3(-8.20,2.90,6.12),Color("#f5b180"),25,PI*.5)
	city.marker("MERIDIAN MARKET",Vector3(3.25,3.22,18.63),Color("#7ff8e8"),26,PI)
	city.block(Vector3(8.52,2.0,9.66),Vector3(.38,4.,18.55),"plaster",true)
	city.block(Vector3(8.52,2.0,-11.96),Vector3(.38,4.,13.18),"plaster",true)
	for z in [-5.55,.42]:
		city.block(Vector3(12.12,1.57,z),Vector3(7.24,3.14,.24),"steel",true)
	# These gates are separate from Relay Exchange's two working shutters.
	for title in PORTALS:
		var at:Vector3=PORTALS[title]
		var end_gate:=is_zero_approx(at.x)
		if end_gate:
			if at.z>0.:
				city.block(Vector3(-3.75,1.85,at.z),Vector3(10.,3.7,.48),"plaster",true)
				city.block(Vector3(6.96,1.85,at.z),Vector3(3.59,3.7,.48),"plaster",true)
			else: city.block(at+Vector3.UP*1.85,Vector3(17.5,3.7,.48),"plaster",true)
			for x in ([-5.8] if at.z>0. else [-5.8,5.8]):
				city.solid_kit("WallBand_Straight_Broken",at+Vector3(x,.60,-.58 if at.z>0. else -.29),Vector3(4.1,1.2,1.20),0.,city,&"stone")
		var yaw:=0.0 if at.z<0. and end_gate else PI if end_gate else PI*.5 if at.x<0 else -PI*.5
		var facing:=Vector3(sin(yaw),0,cos(yaw))
		var face:=at+facing*.30
		if end_gate and at.z>0.: face.x=-1.8
		city.kit("Door_Frame_A",face+Vector3.UP*1.41,Vector3(4.65,2.82,.24),yaw)
		city.kit("Door_DarkMetal",face+Vector3.UP*1.34,Vector3(4.25,2.69,.18),yaw)
		city.marker(title+"  /  SEALED",face+facing*.15+Vector3.UP*3.,Color("#f6ac72"),26,yaw)
	# Distant silhouettes use the existing façade and simple shared city finishes beyond the gates.
	for side in [-1]:
		for index in range(3):
			var at:=Vector3((index-1)*8.+side*2.0,0.,side*(24.+index*3.0))
			var height:=8.+float((index*5+2*side+6)%7)
			city.block(at+Vector3.UP*height*.5,Vector3(5.7,height,4.2),"conduit")
			city.block(at+Vector3.UP*(height+.55),Vector3(3.0,1.1,2.4),"steel")
			city.block(at+Vector3(.0,height*.68,-side*2.12),Vector3(3.7,.12,.05),"cyan")
	city.kit("containers_C",Vector3(5.75,.73,16.55),Vector3(2.8,1.46,1.0),.21)
	city.block(Vector3(5.75,.67,16.55),Vector3(2.72,1.34,.96),"conduit",true)
	city.kit("Column_MetalSupport",Vector3(-6.8,.33,16.25),Vector3(.66,.66,3.85),-.4)
	city.marker("SAFEHOUSE / UPLINK",Vector3(-.76,2.15,4.60),Color("#80eddf"),20)
	city.marker("ROOF ACCESS",Vector3(5.64,1.32,-16.67),Color("#83efdf"),19,PI)
	build_rooftop(city)
	return build_supply(city)

static func build_rooftop(city) -> void:
	# A rear service catwalk climbs independently of the two ground-floor exits.
	var ramp:=Node3D.new()
	ramp.position=Vector3(5.75,1.80,-12.52)
	ramp.rotation.x=-atan2(3.74,8.94)
	city.add_child(ramp)
	city.block(Vector3.ZERO,Vector3(1.88,.22,9.69),"steel",true,ramp)
	for x in [-.94,.94]:
		city.block(Vector3(x,.51,-.68),Vector3(.11,1.02,8.33),"conduit",true,ramp)
		city.block(Vector3(x,1.04,-.68),Vector3(.12,.065,8.33),"cyan",false,ramp)
	city.block(Vector3(5.70,3.48,-7.98),Vector3(2.0,.24,.70),"steel",true)
	city.block(Vector3(4.64,3.48,-7.95),Vector3(1.9,.24,1.24),"steel",true)
	city.block(Vector3(5.96,4.06,-7.27),Vector3(1.68,.92,.14),"conduit",true)
	city.block(Vector3(6.63,4.06,-8.05),Vector3(.14,.92,1.60),"conduit",true)
	for x in [-3.76,3.76]:
		for segment in ([Vector2(-11.98,5.90),Vector2(-6.20,2.28)] if x>0. else [Vector2(-10.,9.75)]):
			city.block(Vector3(x,4.12,segment.x),Vector3(.20,1.04,segment.y),"conduit",true)
	for z in [-5.12,-14.87]:
		city.block(Vector3(0.,4.12,z),Vector3(7.5,1.04,.19),"conduit",true)
	city.kit("Prop_Computer",ROOF_RELAY-Vector3.UP*.28,Vector3(.60,1.04,.54))
	city.block(ROOF_RELAY-Vector3.UP*.43,Vector3(.58,.74,.50),"steel",true)
	city.marker("RELAY 07 / NIGHT SHIFT",ROOF_RELAY+Vector3.UP*.50,Color("#a3f5e8"),20)

static func build_supply(city) -> AnimatableBody3D:
	city.block(Vector3(13.85,1.3,-1.94),Vector3(2.75,2.6,.19),"steel",true)
	city.block(Vector3(13.85,1.3,-4.31),Vector3(2.75,2.6,.18),"steel",true)
	city.block(Vector3(13.85,2.48,-3.13),Vector3(2.75,.18,2.30),"conduit",true)
	city.marker("MAINTENANCE / SUPPLY",Vector3(12.40,2.55,-3.10),Color("#ebac63"),18,-PI*.5)
	city.kit("Prop_Crate4",SUPPLY_CACHE-Vector3.UP*.35,Vector3(.74,.70,.65))
	city.block(SUPPLY_CACHE-Vector3.UP*.38,Vector3(.63,.64,.63),"steel",true)
	var gate:=AnimatableBody3D.new()
	gate.sync_to_physics=false
	gate.position=Vector3(SUPPLY_GATE.x,0.,SUPPLY_GATE.z)
	city.add_child(gate)
	city.kit("Door_DarkMetal",Vector3(0,1.06,0),Vector3(2.20,2.11,.22),PI*.5,gate)
	city.collider(gate,Vector3(.19,2.11,2.20),Vector3(0,1.06,0))
	return gate

static func near_portal(at: Vector3) -> bool:
	for entry in PORTALS.values():
		if at.distance_to(entry+Vector3.UP*.65)<1.65: return true
	return false
