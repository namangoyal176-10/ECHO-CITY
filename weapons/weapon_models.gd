extends RefCounted

# Positions are in the same hand socket used by the projectile and support-hand systems.
const MUZZLES := [Vector3(0,.108,-.637),Vector3(0,.108,-.381),Vector3(0,.123,-.674)]
const SUPPORT_GRIPS := [Vector3(-.046,.053,-.276),Vector3(-.036,-.015,-.099),Vector3(-.039,.058,-.287)]
const IMPORTS := [
	preload("res://assets/art6/essentials/Gun_Rifle.glb"),
	preload("res://assets/art6/essentials/Gun_Pistol.glb"),
	preload("res://assets/art6/essentials/Gun_Sniper.glb"),
]
const SCALE := [.846,1.025,.528]
const HEIGHT_OFFSET := [.005,.009,.041]
const SIGNAL := [Color("#71e9e0"),Color("#edaa62"),Color("#afa2e4")]

const FINISHES:=[
	["Factory finish",Color.WHITE,0],
	["Meridian ceramic",Color("#9cbfb4"),4],
	["Guardian oxide",Color("#ad92ce"),10],
]

static func finish(config:ConfigFile,clearance:int) -> int:
	var index:=clampi(int(config.get_value("Appearance","WeaponFinish",0)),0,FINISHES.size()-1)
	return index if clearance>=int(FINISHES[index][2]) else 0

static func create(slot:int,coating:=0) -> Node3D:
	var grip:=Node3D.new()
	grip.name=["EchoX1","Inferno","Thunder"][slot]
	var body:Node3D=IMPORTS[slot].instantiate()
	grip.add_child(body)
	body.rotation.y=-PI*.5
	body.scale=Vector3.ONE*SCALE[slot]
	body.position.y=HEIGHT_OFFSET[slot]
	if coating>0:
		for mesh:MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
			for index in mesh.mesh.get_surface_count():
				var original:=mesh.get_active_material(index) as BaseMaterial3D
				if original==null or original.emission_enabled: continue
				var paint:=original.duplicate() as BaseMaterial3D
				paint.albedo_color*=FINISHES[coating][1]
				mesh.set_surface_override_material(index,paint)
	var lens:=BoxMesh.new()
	lens.size=Vector3(.025,.013,.011)
	var light:=StandardMaterial3D.new()
	light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color=SIGNAL[slot]
	light.emission_enabled=true
	light.emission=SIGNAL[slot]
	light.emission_energy_multiplier=.46
	lens.material=light
	var diode:=MeshInstance3D.new()
	diode.mesh=lens
	diode.position=MUZZLES[slot]+Vector3(0.,.003,-.006)
	diode.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grip.add_child(diode)
	var socket:=Marker3D.new()
	socket.name="Muzzle"
	socket.position=MUZZLES[slot]
	grip.add_child(socket)
	return grip
