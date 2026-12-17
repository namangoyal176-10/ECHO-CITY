extends RefCounted

const RELAY_LOG:=Vector3(-3.72,.78,8.15)
const MARKET_LOG:=Vector3(-9.05,.82,36.78)
const COURT_LOG:=Vector3(-49.15,4.33,25.3)
const CYAN:=Color("#92f7ed")
const GOLD:=Color("#ffd39d")
const LILAC:=Color("#dbc2ff")

static func instrument(city, at:Vector3, caption:String, tint:Color, parent:Node3D) -> void:
	city.kit("signal_terminal",at+Vector3(0,.32,.17),Vector3(.68,.95,.40),PI,parent)
	city.block(at+Vector3(0,-.36,.17),Vector3(.63,.73,.41),"steel",true,parent)
	city.marker(caption,at+Vector3(0,1.03,.22),tint,22,PI,parent)

static func pool(parent:Node3D,at:Vector3,tint:Color,energy:float,reach:float) -> void:
	var practical:=OmniLight3D.new()
	practical.position=at
	practical.light_color=tint
	practical.light_energy=energy
	practical.omni_range=reach
	parent.add_child(practical)

static func relay(city) -> void:
	# A freight alcove and a signal desk beside the original armory.
	var axle:=Vector3(-5.56,.72,8.9)
	city.kit("safehouse_relay",axle,Vector3(1.52,1.44,2.16),PI*.5)
	city.block(axle-Vector3.UP*.10,Vector3(1.40,1.24,2.05),"conduit",true)
	for post in [Vector3(-5.7,1.45,7.05),Vector3(-3.2,1.45,9.59)]:
		city.kit("Column_Astra",post,Vector3(.51,2.9,.5))
		city.block(post,Vector3(.39,2.90,.39),"steel",true)
	city.kit("WallAstra_Straight_Flat_Window",Vector3(-5.49,2.95,8.46),Vector3(3.23,.42,2.51),PI*.5)
	city.kit("Prop_Barrel_Large",Vector3(-5.1,.48,10.46),Vector3(.62,.96,.65),.37)
	city.kit("Prop_Clamp",Vector3(-5.37,.34,10.36),Vector3(.45,.67,.76),.64)
	city.marker("SHELTER 01  /  FIELD ARMORY",Vector3(-4.55,2.52,7.28),CYAN,26,0.)
	city.kit("Prop_Rail_4",Vector3(-6.6,.49,9.73),Vector3(1.78,.98,.16),PI*.5)
	instrument(city,RELAY_LOG,"EMERGENCY PATCH BAY",CYAN,city)
	for target in [Vector3(-2.06,.008,6.84),Vector3(-3.20,.008,8.10)]:
		city.block(target,Vector3(.10,.012,1.52),"cyan")
	pool(city,Vector3(-3.48,2.75,7.38),Color("#60d9e9"),1.08,5.6)
	pool(city,Vector3(.14,2.30,-10.34),Color("#94d5f2"),.54,4.2)

static func market(section) -> void:
	var city:Node3D=section.city
	# A roofed communications stall opens onto the transit plaza.
	for x in [-10.58,-7.51]:
		section.prop("Column_Astra",Vector3(x,1.35,34.92),Vector3(.43,2.70,.43))
		section.block(Vector3(x,1.30,34.92),Vector3(.36,2.60,.36),"steel")
	for x in [-10.76,-7.33]:
		section.prop("WallAstra_Straight_Flat_Window",Vector3(x,1.28,36.14),Vector3(2.33,2.55,.21),PI*.5)
		section.block(Vector3(x,1.21,36.14),Vector3(.18,2.42,2.27),"conduit")
	section.prop("WallAstra_Straight_Broken",Vector3(-9.05,1.27,37.43),Vector3(3.40,2.53,.20))
	section.block(Vector3(-9.05,1.14,37.43),Vector3(3.48,2.28,.20),"steel")
	section.prop("Platform_DarkPlates",Vector3(-9.05,2.63,36.10),Vector3(4.07,.19,3.10))
	section.block(Vector3(-9.05,2.62,36.1),Vector3(3.83,.18,2.99),"conduit")
	section.sign_at("NOCTILUCA  /  PUBLIC COMMS",Vector3(-9.05,2.66,34.56),PI,LILAC)
	section.prop("Prop_Chest",Vector3(-10.02,.35,36.87),Vector3(.60,.70,.62),PI)
	section.block(Vector3(-10.02,.34,36.87),Vector3(.59,.68,.58),"steel")
	instrument(city,MARKET_LOG,"MUNICIPAL REPEATER",LILAC,section)
	for index in range(4):
		var x:float=-12.8+index*1.3
		section.prop("Prop_Light_Floor",Vector3(x,.035,33.9),Vector3(.39,.07,.28),PI)
	section.prop("Prop_Rail_Round_Big",Vector3(-6.65,.49,34.62),Vector3(2.18,.98,.46),PI*.16)
	section.prop("Prop_AccessPoint",Vector3(7.67,1.15,40.2),Vector3(.77,2.30,.77),-.34)
	section.block(Vector3(7.67,1.02,40.2),Vector3(.52,2.04,.48),"conduit")
	section.prop("Prop_Clamp",Vector3(11.32,.39,53.88),Vector3(.81,.78,.79),.65)
	section.prop("Prop_Rail_4",Vector3(20.56,3.01,47.76),Vector3(2.09,.94,.14))
	pool(section,Vector3(-9.15,2.44,36.1),Color("#be8fff"),1.24,4.9)
	pool(section,Vector3(17.49,4.55,44.5),Color("#b9caff"),.84,6.7)

static func court(section) -> void:
	var city:Node3D=section.city
	section.prop("court_sofa",Vector3(-53.02,.43,25.08),Vector3(1.14,.86,2.02),-PI*.5)
	section.block(Vector3(-53.02,.35,25.08),Vector3(.96,.70,1.89),"conduit")
	section.prop("Prop_ItemHolder",Vector3(-47.0,.54,20.69),Vector3(.74,1.08,.61))
	section.prop("Prop_Chest",Vector3(-48.28,-2.42,8.20),Vector3(.72,.44,.62),PI)
	section.sign_at("BLOCK 04  /  WE LEFT A LIGHT ON",Vector3(-51.3,2.66,25.74),0.,GOLD)
	section.sign_at("ROOF 04 / SERVICE STAIRS",Vector3(-56.48,1.41,18.41),PI,GOLD)
	pool(section,Vector3(-50.10,2.90,25.03),Color("#edac70"),1.28,5.9)
	pool(section,Vector3(-46.92,-.71,8.63),Color("#f5c08b"),.65,4.3)
	var ramp_start:=Vector3(-56.33,.04,18.86)
	var ramp_end:=Vector3(-56.33,3.655,27.57)
	section.slope(ramp_start,ramp_end,1.96,false)
	var trim:=Node3D.new()
	trim.position=(ramp_start+ramp_end)*.5
	trim.rotation.x=-atan2(3.615,8.71)
	section.add_child(trim)
	for x in [-1.02,1.02]:
		city.kit("Prop_Rail_4",Vector3(x,.56,-.88),Vector3(.14,1.06,7.1),PI*.5,trim)
		city.block(Vector3(x,.49,-.88),Vector3(.13,1.0,7.04),"conduit",true,trim)
	section.deck(Rect2(-57.35,27.66,2.19,.96),"steel",3.655)
	section.deck(Rect2(-56.2,27.66,2.18,.96),"steel",3.655)
	section.block(Vector3(-56.3,4.15,28.62),Vector3(2.21,1.02,.18),"conduit")
	section.block(Vector3(-57.37,4.15,27.91),Vector3(.18,1.02,1.2),"conduit")
	for z in [19.24,28.54]:
		section.prop("Prop_Rail_4",Vector3(-49.68,4.16,z),Vector3(9.68,1.02,.14))
		section.block(Vector3(-49.68,4.15,z),Vector3(9.64,1.0,.15),"conduit")
	section.block(Vector3(-44.62,4.15,23.88),Vector3(.17,1.02,9.27),"conduit")
	section.block(Vector3(-54.60,4.15,23.24),Vector3(.17,1.02,7.9),"conduit")
	instrument(city,COURT_LOG,"LANTERN ROOFTOP UPLINK",GOLD,section)
	section.prop("Prop_Fan_Small",Vector3(-46.85,3.96,26.24),Vector3(.70,.57,1.09),.26)
