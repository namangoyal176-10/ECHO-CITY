extends "res://world/district_geometry.gd"

const DRESSING=preload("res://world/showcase_dressing.gd")
const MAP=preload("res://world/city_layout.gd")

func prepare(owner_city:Node3D) -> void:
	setup(owner_city,Rect2(-54.6,19.2,9.9,9.4))
	road_overlay(Rect2(-37.4,3.4,6.4,35.1),.014)
	road_overlay(Rect2(-43,4.05,27,4.15),.019)
	road_overlay(Rect2(-60,29.61,44,4.79),.018)
	for z in range(7,39,3): stripe(Rect2(-34.25,z,.09,1.6))
	for x in range(-58,-17,3): stripe(Rect2(x,31.98,1.65,.09))
	for index in range(6): stripe(Rect2(-36.6+index*.88,15.6,.4,1.26))
	wall_z(.19,-60,-16)
	wall_z(39.8,-60,-41.2)
	wall_z(39.8,-26.8,-16)
	wall_x(-59.8,0,40)
	wall_x(-16.18,0,4.08)
	wall_x(-16.18,8.12,29.61)
	wall_x(-16.18,34.39,40)
	portal_frame(Vector3(-16.22,0,6.10),PI*.5,3.80)
	sign_at("LANTERN COURT / RELAY WALK",Vector3(-16.38,3.10,6.10),-PI*.5)
	sign_at("MARKET WALK / EAST",Vector3(-16.4,3.12,32),-PI*.5)
	sign_at("HOSPITAL ROUTE / CLOSED",Vector3(-59.56,3.05,21.5),PI*.5,Color("#ffb380"))
	sign_at("METRO / EVACUATION SUSPENDED",Vector3(-30,3.18,39.46),PI,Color("#ffb380"))
	sign_at("DEAD ZONE / NO ENTRY",Vector3(-47,3.10,.42),0.,Color("#ffb380"))

func dress_streets() -> void:
	for entry in [[-54.,10.,10.7],[-53.5,34.9,11.2],[-24.2,15.5,12.7],[-24.5,24.0,9.1],[-42.4,36.8,13.5]]:
		tower(Vector3(entry[0],0,entry[1]),7.2,entry[2],5.0,true)
	for at in [Vector3(-41,0,13.1),Vector3(-39.7,0,20.5),Vector3(-28.4,0,19.4),Vector3(-39,0,27.3)]:
		planted_seat(at)
	for z in [7.9,14.4,20.9,27.8,35.8]:
		streetlamp(Vector3(-30.45,0,z),PI)
	prop("WallBand_Straight_Broken",Vector3(-26,.49,37.),Vector3(3.3,.98,.86),.21)
	block(Vector3(-26,.41,37.),Vector3(3.15,.82,.72),"conduit")
	crash_vehicle("white-ambulance" if ResourceLoader.exists("res://assets/districts/white-ambulance.glb") else "interceptor",Vector3(-37.6,.02,7.1),Vector3(2.28,2.25,5.15),PI*.5)
	crash_vehicle("interceptor",Vector3(-32.65,.02,22.3),Vector3(1.99,1.44,4.25),.07)
	prop("Prop_Computer",MAP.HOME_CHECKPOINT+Vector3(.80,.52,0),Vector3(.55,1.27,.47))
	sign_at("LANTERN STATION / CHECKPOINT",Vector3(-35,2.22,13.58))

func build_interiors() -> void:
	build_apartment()
	build_shelter()
	DRESSING.court(self)
	build_resident_court()

func build_resident_court() -> void:
	# Leave the existing checkpoint, apartment route and roadway open.
	deck(Rect2(-30.5,8.95,4.55,3.80),"pave",.025)
	block(Vector3(-28.38,.25,9.60),Vector3(2.18,.44,1.07),"conduit")
	prop("Platform_DarkPlates",Vector3(-28.38,.48,9.60),Vector3(2.11,.12,1.02))
	prop("Prop_Rail_Round_Big",Vector3(-27.2,.48,11.18),Vector3(2.14,.96,.24),PI*.5)
	block(Vector3(-26.18,.58,10.88),Vector3(.24,1.11,2.04),"steel")
	city.solid_kit("Column_Astra",Vector3(-26.28,1.37,9.24),Vector3(.23,2.74,.24),0.,self)
	prop("Platform_DarkPlates",Vector3(-28.51,2.76,10.80),Vector3(4.03,.19,2.66))
	sign_at("LANTERN  /  COMMUNITY TABLE",Vector3(-28.48,2.51,10.09),PI,Color("#ffd296"))
	if DisplayServer.get_name()!="headless":
		prop("Pine_1",Vector3(-25.52,1.68,11.06),Vector3(1.72,3.36,1.51))
		prop("Fern_1",Vector3(-26.09,.35,10.51),Vector3(.67,.71,.64))
		DRESSING.pool(self,Vector3(-27.73,2.61,10.60),Color("#ffb681"),1.26,4.2)
	city.obstacle(self,Vector3(-25.52,.54,11.06),Vector3(.28,1.08,.28),&"wood")

func build_apartment() -> void:
	wall_x(-54.6,19.2,28.6,3.45,"plaster")
	wall_x(-44.7,19.2,28.6,3.45,"plaster")
	for z in [19.2,28.6]:
		wall_z(z,-54.6,-51,3.45,"plaster")
		wall_z(z,-48.3,-44.7,3.45,"plaster")
		portal_frame(Vector3(-49.65,0,z),0.,2.66)
		block(Vector3(-49.65,3.12,z),Vector3(2.72,.59,.40),"steel")
	block(Vector3(-49.65,3.53,23.9),Vector3(10.2,.25,9.8),"conduit")
	wall_z(23.5,-48.24,-44.85,2.9,"plaster")
	wall_z(23.5,-54.5,-51.18,2.9,"plaster")
	prop("WallWindow_Straight",Vector3(-46.4,1.83,18.98),Vector3(2.68,1.35,.27),PI)
	sign_at("LANTERN APARTMENT 04",Vector3(-49.65,3.65,18.98),PI,Color("#ffd096"))
	sign_at("COURTYARD EXIT",Vector3(-49.65,3.07,28.33),PI)
	prop("Prop_Computer",MAP.HOME_ACCESS+Vector3(.92,.18,.21),Vector3(.70,1.02,.61),PI,furnishings)
	block(MAP.HOME_ACCESS+Vector3(.92,-.37,.21),Vector3(.70,.70,.61),"steel")
	sign_at("RESIDENT ARCHIVE",MAP.HOME_ACCESS+Vector3.UP*.95,0.,Color("#f3c082"))
	for spot in [Vector3(-53,.37,21.9),Vector3(-52.7,.37,26.9),Vector3(-46.0,.42,25.3)]:
		prop("Prop_Crate4",spot,Vector3(.73,.74,.69),.20,furnishings)
		block(spot,Vector3(.66,.67,.65),"conduit")
	prop("Platform_DarkPlates",Vector3(-46.25,.51,21.71),Vector3(1.59,.23,1.05),PI,furnishings)
	block(Vector3(-46.25,.22,21.71),Vector3(1.46,.44,1.05),"steel")
	prop("Prop_Vent_Big",Vector3(-46.2,3.92,24.4),Vector3(2.8,.62,1.37))

func build_shelter() -> void:
	deck(Rect2(-50,7.36,7.,3.22),"steel",-2.64)
	slope(Vector3(-46.58,-2.64,9.74),Vector3(-46.58,.04,14.45),2.08)
	wall_x(-50.10,7.4,14.4,1.34)
	wall_x(-42.90,7.4,14.4,1.34)
	block(Vector3(-46.5,-1.13,7.55),Vector3(7.02,3.16,.22),"steel")
	block(Vector3(-49.70,-1.46,8.58),Vector3(.26,2.32,2.2),"steel")
	block(Vector3(-43.24,-1.46,8.61),Vector3(.26,2.32,2.20),"steel")
	block(Vector3(-46.46,-.29,8.57),Vector3(6.9,.20,2.16),"conduit")
	block(Vector3(-49.10,.59,10.71),Vector3(1.70,1.18,.13),"steel")
	block(Vector3(-44.55,.59,10.71),Vector3(2.52,1.18,.13),"steel")
	sign_at("COMMUNITY SHELTER / SERVICE ACCESS",Vector3(-46.6,2.10,14.4))
	block(Vector3(-43.15,.53,14.62),Vector3(.93,1.06,.88),"steel")
	prop("Prop_Computer",Vector3(-43.15,1.15,14.62),Vector3(.92,.47,.82))
	block(Vector3(-49.3,-2.34,9.19),Vector3(.65,.55,.65),"steel")
	prop("Prop_Crate4",Vector3(-49.28,-2.33,9.14),Vector3(.63,.55,.66),.12,furnishings)
	sign_at("RESIDENT RESERVE",Vector3(-48.80,-1.48,8.57),0.,Color("#ffb081"))
	barrier=StaticBody3D.new()
	barrier.position=Vector3(-46.58,-2.43,9.92)
	add_child(barrier)
	city.collider(barrier,Vector3(2.32,2.16,.2),Vector3.UP*1.04)
	prop("Door_DarkMetal",Vector3.UP*1.04,Vector3(2.32,2.16,.20),0.,barrier)
