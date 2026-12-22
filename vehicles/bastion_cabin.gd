extends Node3D

const EXTERIOR_GLASS := 1 << 17

var readout: Label3D
var glass: MeshInstance3D
var shown_speed := -1
var shown_reverse := false

func assemble(city: Node3D, vehicle: CharacterBody3D) -> void:
	name="BastionCabin"
	vehicle.sprung.add_child(self)
	glass=vehicle.model.get_node("Glazing")
	glass.layers=EXTERIOR_GLASS
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tint:=glass.get_active_material(0).duplicate() as StandardMaterial3D
	# The exterior uses front faces only, with no depth pre-pass. The driver's
	# camera sees the windshield frame and road without a transparent overlay.
	tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.cull_mode=BaseMaterial3D.CULL_BACK
	tint.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	tint.albedo_color=Color(.76,.85,.87,.14)
	tint.metallic=.03
	tint.roughness=.58
	tint.metallic_specular=.22
	glass.set_surface_override_material(0,tint)

	city.block(Vector3(0,.33,.02),Vector3(1.52,.09,2.02),"conduit",false,self)
	for side: float in [-1.,1.]:
		var seat:=Node3D.new()
		seat.name="DriverSeat" if side<0. else "PassengerSeat"
		seat.position=Vector3(side*.43,.73,.23)
		add_child(seat)
		city.block(Vector3.ZERO,Vector3(.52,.17,.52),"conduit",false,seat)
		var back: MeshInstance3D=city.block(Vector3(0,.37,.29),Vector3(.49,.65,.12),"conduit",false,seat)
		back.rotation.x=-.11
		city.block(Vector3(0,.73,.33),Vector3(.27,.19,.14),"conduit",false,seat)
		city.block(Vector3(side*.736,.95,.02),Vector3(.09,.35,1.46),"steel",false,self)
		city.block(Vector3(side*.687,1.04,-.05),Vector3(.085,.05,.48),"conduit",false,self)
	city.block(Vector3(0,1.10,-.63),Vector3(1.43,.24,.34),"conduit",false,self)
	city.block(Vector3(0,.82,-.24),Vector3(.19,.22,.54),"steel",false,self)
	city.block(Vector3(-.41,1.26,-.69),Vector3(.30,.113,.062),"glass",false,self)
	city.block(Vector3(-.43,.41,-.48),Vector3(.27,.03,.11),"steel",false,self)

	readout=Label3D.new()
	readout.name="SpeedDisplay"
	readout.position=Vector3(-.41,1.27,-.653)
	readout.font_size=26
	readout.pixel_size=.00166
	readout.outline_size=2
	readout.modulate=Color("#87fdec")
	readout.double_sided=false
	add_child(readout)
	update_speed(0.)
	var units:=readout.duplicate() as Label3D
	units.name="SpeedUnits"
	units.text="KM/H"
	units.font_size=13
	units.position.y-=.032
	units.modulate=Color("#a5bac7")
	add_child(units)
	city.block(Vector3(0,1.931,.29),Vector3(1.19,.035,1.37),"conduit",false,self)
	var mirror: MeshInstance3D=city.block(Vector3(-.02,1.78,-.56),Vector3(.24,.085,.043),"steel",false,self)
	mirror.rotation.x=-.10

	var dome:=OmniLight3D.new()
	dome.position=Vector3(-.32,1.72,-.35)
	dome.light_color=Color("#b4eafa")
	dome.light_energy=.61
	dome.omni_range=1.75
	add_child(dome)

func update_speed(metres_per_second: float) -> void:
	var speed:=roundi(absf(metres_per_second)*3.6)
	var reverse:=metres_per_second<-.15
	if speed==shown_speed and reverse==shown_reverse: return
	shown_speed=speed
	shown_reverse=reverse
	readout.text="%s   %02d" % ["R" if reverse else "D",speed]
