extends Control

const MAP=preload("res://world/city_layout.gd")
var player:=Vector3.ZERO
var goal:=Vector3.ZERO
var heading:=0.
var discovered:=1
var large:=false
var zone:=&"relay"

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_mode(false)

func set_mode(expanded:bool) -> void:
	large=expanded
	set_anchors_and_offsets_preset(Control.PRESET_CENTER if large else Control.PRESET_TOP_RIGHT)
	if large:
		offset_left=-285
		offset_right=285
		offset_top=-270
		offset_bottom=270
		z_index=3
	else:
		offset_left=-228
		offset_right=-23
		offset_top=24
		offset_bottom=219
		z_index=1
	queue_redraw()

func project_point(point: Vector2) -> Vector2:
	return Vector2(15.,size.y-25.)+Vector2((point.x+65.)*(size.x-30.)/94.,-(point.y+23.)*(size.y-49.)/102.)

func region_box(region:Rect2) -> Rect2:
	var upper:=project_point(Vector2(region.position.x,region.end.y))
	var lower:=project_point(Vector2(region.end.x,region.position.y))
	return Rect2(upper,lower-upper)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101b29ed"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#40868e"),false,1.3)
	var font:=ThemeDB.fallback_font
	draw_string(font,Vector2(12,19),"CITY MAP  /  M CLOSE" if large else MAP.NAMES.get(zone,"Transit Link"),HORIZONTAL_ALIGNMENT_LEFT,-1.,16 if large else 13,Color("#a3f5dd"))
	var flags:={&"relay":1,&"market":2,&"residential":4}
	for id in MAP.AREAS:
		var box:=region_box(MAP.AREAS[id])
		var known:bool=(discovered & flags[id])!=0
		draw_rect(box,Color("#253d4c") if known else Color("#172735"))
		draw_rect(box,Color("#47768a") if known else Color("#3b4d5b"),false,1.)
		if large: draw_string(font,box.position+Vector2(7,17),MAP.NAMES[id],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#f3d3ae"))
	for line in MAP.ROADS:
		for segment in range(line.size()-1):
			draw_line(project_point(line[segment]),project_point(line[segment+1]),Color("#567587"),4. if large else 1.8,true)
	for location in MAP.POINTS:
		var point:Vector2=MAP.POINTS[location]
		var id:=MAP.area_for(point)
		if (discovered & flags.get(id,0))==0: continue
		var at:=project_point(point)
		draw_circle(at,3.2 if large else 2.,Color("#ffce91"))
		if large: draw_string(font,at+Vector2(5,-5),location,HORIZONTAL_ALIGNMENT_LEFT,-1.,12,Color("#b8cedd"))
	if large:
		for location in MAP.FUTURE:
			var at:=project_point(MAP.FUTURE[location])
			draw_circle(at,4.,Color("#c47d72"),false,1.4)
			draw_string(font,at+Vector2(-11,-8),location,HORIZONTAL_ALIGNMENT_LEFT,-1.,12,Color("#e3a99a"))
		draw_string(font,Vector2(14,size.y-8),"●  POINT OF INTEREST      ◇  OBJECTIVE      ○  SEALED ROUTE",HORIZONTAL_ALIGNMENT_LEFT,-1.,12,Color("#cee4ef"))
	if goal!=Vector3.ZERO:
		draw_circle(project_point(Vector2(goal.x,goal.z)),5. if large else 3.,Color("#ecb876"),false,1.2)
	var here:=project_point(Vector2(player.x,player.z))
	var forward:=Vector2(-sin(heading),cos(heading))
	var tip:=PackedVector2Array([here+forward*8.,here+forward.rotated(2.4)*5.5,here+forward.rotated(-2.4)*5.5])
	draw_colored_polygon(tip,Color("#5bf8de"))
