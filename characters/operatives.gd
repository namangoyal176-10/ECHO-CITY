extends RefCounted

const RAVEN:=&"raven"
const NOVA:=&"nova"
const NOVA_UNLOCK:=3
const RAVEN_MK2=preload("res://assets/operatives/raven_mk2.glb")
const LEGACY=preload("res://assets/marine.glb")
const SCOUT=preload("res://assets/operatives/nova.glb")
const NOVA_SPEED:=1.12
const CLOAK_DURATION:=3.5
const CLOAK_COOLDOWN:=14.

static func selected(config:ConfigFile,clearance:int) -> StringName:
	return NOVA if clearance>=NOVA_UNLOCK and str(config.get_value("Operatives","Selected","raven"))=="nova" else RAVEN

static func model(config:ConfigFile,operative:StringName) -> PackedScene:
	if operative==NOVA: return SCOUT
	if config.get_value("Operatives","LegacyRaven",false): return LEGACY
	return RAVEN_MK2

static func title(operative:StringName) -> String:
	return "Nova" if operative==NOVA else "Raven"

static func nova_level(xp:int) -> int:
	return mini(3,1+floori(maxi(0,xp)/60.0))

static func cloak_duration(xp:int) -> float:
	return CLOAK_DURATION+.55*(nova_level(xp)-1)


static func apply_scout_finish(suit:Node3D) -> void:
	for mesh:MeshInstance3D in suit.find_children("*","MeshInstance3D",true,false):
		if mesh.skin==null: continue
		var surface:=mesh.get_active_material(0) as BaseMaterial3D
		if surface==null: continue
		var finish:=surface.duplicate() as BaseMaterial3D
		finish.albedo_color=Color("#91aeb7")
		mesh.set_surface_override_material(0,finish)
