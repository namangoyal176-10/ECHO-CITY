extends Control

var tags:Array[Dictionary]=[]
var damage_direction:=Vector2.ZERO
var impact_left:=0.
var popups:Array[Dictionary]=[]

func show_impact(direction:Vector2) -> void:
	damage_direction=direction.normalized()
	impact_left=.36

func number(world_point:Vector3,amount:int) -> void:
	if popups.size()>=6: popups.pop_front()
	popups.append({"point":world_point,"caption":str(amount),"life":.58})

func _process(dt:float) -> void:
	impact_left=maxf(0.,impact_left-dt)
	for index in range(popups.size()-1,-1,-1):
		popups[index].life-=dt
		if popups[index].life<=0.: popups.remove_at(index)
	queue_redraw()

func _draw() -> void:
	for tag in tags:
		var base:Vector2=tag.at+Vector2(-24.,0.)
		draw_rect(Rect2(base-Vector2(2.,2.),Vector2(52.,9.)),Color("#081825ea"))
		draw_rect(Rect2(base,Vector2(48.,5.)),Color("#824443"))
		draw_rect(Rect2(base,Vector2(48.*tag.ratio,5.)),Color("#ffc180") if tag.alert else Color("#95f3e4"))
	if impact_left>0. and damage_direction.length_squared()>.3:
		var point:=size*.5+damage_direction*minf(114.,size.y*.20)
		var normal:=damage_direction.orthogonal()
		var fade:=minf(1.,impact_left*5.)
		draw_polyline(PackedVector2Array([point-normal*13.,point+damage_direction*8.,point+normal*13.]),Color(1.,.37,.29,fade),3.5,true)
	var camera:=get_viewport().get_camera_3d()
	if camera==null: return
	for popup in popups:
		var world:Vector3=popup.point
		if camera.is_position_behind(world): continue
		var point:=camera.unproject_position(world)+Vector2(-9.,-30.-(.58-popup.life)*23.)
		draw_string(ThemeDB.fallback_font,point,popup.caption,HORIZONTAL_ALIGNMENT_LEFT,-1.,18,Color(1.,.89,.66,minf(1.,popup.life*5.)))
