extends RefCounted

const OUTFITS := [
	["Obsidian", "obsidian", 0], ["Freight Runner", "freight", 4],
	["Glacier Recon", "glacier", 8], ["Guardian Weave", "guardian", 10],
]
const VISORS := [
	["Ice cyan", Color("#63eaff"), 0], ["Warm amber", Color("#ffd28b"), 5],
	["Violet", Color("#b9a2ff"), 9],
]
const HELMETS := [["Scout optics", "visor_band", 0], ["Wide optics", "visor_wide", 6]]

static func selection(config: ConfigFile, completed: int) -> Vector3i:
	return Vector3i(
		allowed(OUTFITS, int(config.get_value("Appearance", "Outfit", 0)), completed),
		allowed(VISORS, int(config.get_value("Appearance", "Visor", 0)), completed),
		allowed(HELMETS, int(config.get_value("Appearance", "Helmet", 0)), completed)
	)

static func allowed(options: Array, index: int, completed: int) -> int:
	if index < 0 or index >= options.size(): return 0
	return index if completed >= int(options[index][2]) else 0

static func apply(suit: Node3D, chosen: Vector3i) -> bool:
	var painted := false
	var armor_path := "res://assets/art6/raven_%s.jpg" % OUTFITS[chosen.x][1]
	var visor_path := "res://assets/art6/%s.png" % HELMETS[chosen.z][1]
	for surface: MeshInstance3D in suit.find_children("*", "MeshInstance3D", true, false):
		if surface.skin==null: continue
		var base := surface.get_active_material(0) as BaseMaterial3D
		if base == null: continue
		var armor := base.duplicate() as BaseMaterial3D
		armor.albedo_texture=load(armor_path)
		armor.emission_enabled=true
		armor.emission=VISORS[chosen.y][1]
		armor.emission_texture=load(visor_path)
		armor.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		armor.emission_energy_multiplier=1.38
		armor.metallic=.74
		armor.normal_scale=1.04
		armor.roughness=.98
		armor.roughness_texture=preload("res://assets/art6/raven_surface.jpg")
		armor.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
		surface.set_surface_override_material(0,armor)
		painted=armor.albedo_texture!=null and armor.emission_texture!=null and armor.normal_enabled and armor.roughness_texture!=null
	return painted
