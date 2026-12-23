extends Node3D

const CACHE:=Vector3(-2.78,.76,24.15)
const KEY:=&"relay_medical_cache"
const NEAR_COVER:=Vector3(6.19,.63,21.65)
const LABEL_COLOR:=Color("#f5c68e")

func install(city:Node3D) -> void:
	name="NorthCrossingAidPoint"
	# Keep the driving corridor, crossing and both pavement exits open.
	city.solid_kit("WallBand_Straight_Broken",NEAR_COVER,Vector3(1.19,1.26,.70),PI*.5,self,&"stone")
	city.solid_kit("Prop_Crate_Tarp",CACHE-Vector3.UP*.35,Vector3(.91,.81,.72),.04,self)
	city.kit("Column_MetalSupport",Vector3(-4.10,1.44,24.22),Vector3(.32,2.90,.32),0.,self)
	city.kit("Column_MetalSupport",Vector3(-4.10,1.44,26.84),Vector3(.32,2.90,.32),0.,self)
	city.kit("Prop_Rail_4",Vector3(-3.41,2.86,25.52),Vector3(1.79,.32,2.88),0.,self)
	city.block(Vector3(-3.51,3.03,25.54),Vector3(1.83,.16,3.04),"conduit",false,self)
	city.block(Vector3(-2.61,2.85,25.55),Vector3(.057,.048,2.65),"amber",false,self)
	city.block(Vector3(-3.31,.026,25.19),Vector3(1.68,.015,3.42),"steel",false,self)
	for x in range(7):
		city.block(Vector3(.37+x*.82,.032,20.22),Vector3(.27,.011,.74),"paint",false,self)
	for x in [-4.2,7.12]:
		city.kit("Column_Pipes",Vector3(x,2.02,19.13),Vector3(.32,3.7,.42),0.,self)
	city.marker("NORTH CROSSING",Vector3(2.83,3.13,19.10),LABEL_COLOR,42,PI,self,true,40.)
	city.marker("RELAY AID POINT",Vector3(-2.54,2.51,25.46),LABEL_COLOR,24,PI*.5,self,true,22.)
	city.lamp(Vector3(-2.55,2.74,24.32),Vector3(-2.7,.45,23.4),LABEL_COLOR,.74,false)
