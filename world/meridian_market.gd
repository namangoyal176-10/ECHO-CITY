extends "res://world/district_geometry.gd"

const EXCHANGE=preload("res://world/market_exchange.gd")
var services:Node3D

const DRESSING=preload("res://world/showcase_dressing.gd")
const MAP=preload("res://world/city_layout.gd")

func prepare(owner_city:Node3D) -> void:
	setup(owner_city,Rect2(10,40,12,11))
	road_overlay(Rect2(-.55,19,7.8,53.),.014)
	road_overlay(Rect2(-16,29.6,40.,4.80),.019)
	road_overlay(Rect2(-14,49.1,37.9,4.55),.017)
	for z in range(21,73,3):
		if z not in [30,33,51]: stripe(Rect2(3.21,z,.095,1.6))
	for x in range(-14,23,3): stripe(Rect2(x,31.94,1.65,.10))
	for stripe_number in range(7):
		stripe(Rect2(.15+stripe_number*.94,28.60,.38,1.16))
		stripe(Rect2(.15+stripe_number*.94,48.00,.38,1.16))
	wall_z(19,-16,-.68)
	wall_z(19,6.05,24)
	wall_z(72.8,-16,-2.31)
	wall_z(72.8,8.81,24)
	wall_x(23.8,19,73)
	wall_x(-15.85,19,29.62)
	wall_x(-15.85,34.38,73)
	portal_frame(Vector3(-15.58,0,32),PI*.5,4.75)
	sign_at("LANTERN COURT / WEST",Vector3(-15.49,3.1,32),PI*.5)
	sign_at("SOUTH GRID / BASTION FREIGHTWORKS",Vector3(3.2,3.55,72.49),PI,Color("#a7f3e9"))
	sign_at("INDUSTRIAL ACCESS / LOCKED",Vector3(23.52,3.1,52.9),-PI*.5,Color("#ffb081"))

func dress_streets() -> void:
	for entry in [[Vector3(-9,0,23.4),15.4,false],[Vector3(-10,0,42.0),14.0,true],
			[Vector3(-10,0,59.3),15.3,false],[Vector3(16.5,0,61.5),13.5,true]]:
		tower(entry[0],8.85,entry[1],7.1,entry[2])
	for z:float in [26.5,41.,56.,68.]:
		stripe(Rect2(5.85,z,.12,1.24))
		stripe(Rect2(.15,z,.12,1.24))
	for z in [23.,28.,38.,46.9,56.3,65.5]:
		streetlamp(Vector3(-1.26,0.,z),PI)
	for z in [36.4,42.6,58.5]:
		planted_seat(Vector3(-3.7,0.,z))
	prop("district_facade",Vector3(10.5,4.8,23),Vector3(6.5,9.6,6.1),PI*.5)
	block(Vector3(10.5,4.8,23),Vector3(6.4,9.6,5.6),"plaster")
	prop("basemodule_garage",Vector3(11.6,1.93,58.6),Vector3(5.2,3.86,4.3),PI)
	block(Vector3(11.6,1.80,58.6),Vector3(5.15,3.6,4.25),"conduit")
	prop("containers_C",Vector3(19.0,.82,55.9),Vector3(3.2,1.64,1.66),.19)
	block(Vector3(19.0,.76,55.9),Vector3(3.0,1.52,1.57),"steel")
	prop("WallBand_Straight_Broken",Vector3(-3.9,.44,64.),Vector3(3.3,.88,.68),.18)
	block(Vector3(-3.9,.35,64.),Vector3(3.12,.7,.61),"steel")
	crash_vehicle("electric-delivery-van" if ResourceLoader.exists("res://assets/districts/electric-delivery-van.glb") else "interceptor",Vector3(5.71,.025,25.52),Vector3(2.08,2.27,4.74),.10)
	crash_vehicle("interceptor",Vector3(-10.0,.030,51.93),Vector3(2.05,1.51,4.06),PI*.5-.11)
	crash_vehicle("cyberpunk-motorcycle" if ResourceLoader.exists("res://assets/districts/cyberpunk-motorcycle.glb") else "interceptor",Vector3(7.88,.03,39.9),Vector3(.84,1.22,2.18),-.32)
	prop("Prop_Computer",MAP.MARKET_CHECKPOINT+Vector3(-1.12,.50,0),Vector3(.62,1.19,.54))
	sign_at("MARKET STATION / CHECKPOINT",Vector3(2.95,2.35,37.53),PI)
	city.solid_kit("Prop_PipeHolder",Vector3(-4.17,1.32,55.3),Vector3(.95,2.64,.74),0.,self)

func build_interiors() -> void:
	build_depot()
	DRESSING.market(self)
	services=EXCHANGE.new()
	add_child(services)
	services.install(self)

func build_depot() -> void:
	# Offset rooms and corridor keep both public doors available.
	for z in [40.,50.]:
		wall_z(z,10.2,14.6,5.55,"plaster")
		wall_z(z,17.4,21.8,5.55,"plaster")
		block(Vector3(16,4.2,z),Vector3(2.8,2.7,.43),"steel")
		portal_frame(Vector3(16,0,z),0.,2.74)
	wall_x(10.25,40,50,5.55,"plaster")
	wall_x(21.75,40,50,5.55,"plaster")
	block(Vector3(16,5.52,45),Vector3(11.65,.24,10.2),"conduit")
	block(Vector3(16,3.31,39.76),Vector3(8.2,.21,.33),"cyan",false)
	prop("WallWindow_Straight",Vector3(12.1,2.10,39.78),Vector3(2.78,1.24,.23),PI)
	prop("WallWindow_Straight",Vector3(19.9,2.10,39.78),Vector3(2.78,1.24,.23),PI)
	sign_at("DISPATCH DEPOT / ENTRY",Vector3(16,3.70,39.73),PI)
	sign_at("DISPATCH DEPOT / REAR EXIT",Vector3(16,3.66,50.22))
	wall_x(13.9,42.2,46.4,2.9,"conduit")
	portal_frame(Vector3(12,0,42.2))
	prop("Prop_Computer",MAP.MARKET_PANEL+Vector3.UP*.24,Vector3(.66,1.23,.52),0.,furnishings)
	block(MAP.MARKET_PANEL-Vector3.UP*.26,Vector3(.61,.69,.49),"steel")
	prop("Prop_Crate4",MAP.MARKET_FUSE-Vector3.UP*.24,Vector3(.74,.76,.57),.08,furnishings)
	block(MAP.MARKET_FUSE-Vector3.UP*.30,Vector3(.68,.66,.51),"conduit")
	sign_at("FUSE BANK / 04",MAP.MARKET_FUSE+Vector3.UP*.80,PI)
	slope(Vector3(19.69,.01,42.15),Vector3(19.69,2.67,47.56),1.8)
	deck(Rect2(13.0,47.70,8.68,2.12),"steel",2.60)
	block(Vector3(15.01,3.04,47.79),Vector3(3.95,.88,.13),"conduit")
	prop("Prop_Computer",Vector3(17.62,3.08,49.0),Vector3(.65,.95,.48),PI,furnishings)
	sign_at("UPLINK ARCHIVE",Vector3(17.65,4.01,49.31),PI)
	for at in [Vector3(11.5,.39,44.8),Vector3(12.6,.39,46.2),Vector3(20.8,.37,49.)]:
		prop("Prop_Crate4",at,Vector3(.7,.72,.61),.18,furnishings)
		block(at,Vector3(.60,.67,.52),"steel")
