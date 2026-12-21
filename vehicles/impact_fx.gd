extends Node3D

const COUNT := 8
var sparks: Array[MeshInstance3D] = []
var motion: Array[Vector3] = []
var age := 0.

func _ready() -> void:
	set_process(false)
	if DisplayServer.get_name()=="headless": return
	var spark := BoxMesh.new()
	spark.size=Vector3(.028,.028,.10)
	var finish := StandardMaterial3D.new()
	finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.albedo_color=Color("#ffd594")
	finish.emission_enabled=true
	finish.emission=Color("#ffaa4f")
	spark.material=finish
	for i in range(COUNT):
		var part:=MeshInstance3D.new()
		part.mesh=spark
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.hide()
		add_child(part)
		sparks.append(part)
		motion.append(Vector3.ZERO)

func burst(at: Vector3, normal: Vector3, strength: float, surface: StringName) -> void:
	if sparks.is_empty() or surface in [&"wood",&"stone"]: return
	age=.23
	var tangent:=normal.cross(Vector3.UP).normalized()
	for i in range(sparks.size()):
		var part:=sparks[i]
		part.global_position=at+normal*.04
		motion[i]=normal*(1.+i*.16)+tangent*(float(i)-3.5)*.82+Vector3.UP*(1.2+float(i%3)*.8)
		motion[i]*=clampf(strength*.1,.6,1.6)
		part.look_at(part.global_position+motion[i])
		part.scale=Vector3.ONE
		part.show()
	set_process(true)

func _process(dt: float) -> void:
	age=maxf(0.,age-dt)
	for i in range(sparks.size()):
		var part:=sparks[i]
		part.position+=motion[i]*dt
		motion[i].y-=12.*dt
		part.scale=Vector3.ONE*sqrt(age/.23)
		part.visible=age>0.
	if age==0.: set_process(false)
