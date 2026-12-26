extends Control

const MAP=preload("res://world/city_layout.gd")
const MARKET=preload("res://world/meridian_renewal.gd")
const WIDE=preload("res://world/expanse_layout.gd")
signal waypoint_changed(point:Vector2)
signal activity_selected(id:StringName)

var player:=Vector3.ZERO
var goal:=Vector3.ZERO
var waypoint:=Vector2.INF
var visits:Dictionary={}
var chunk_side:=64.
var heading:=0.
var discovered:=1
var large:=false
var zone:=&"relay"
var center:=Vector2(36,510)
var zoom:=1.
var dragging:=false
var travel:=0.
var zoom_in:Button
var zoom_out:Button
var clear_pin:Button
var vehicles:Dictionary={}
var unavailable:Dictionary={}
var activities:Dictionary={}
var tracked:=&""
var captions:Array[Dictionary]=[]
var local_footprints:Array[Rect2]=[]
var visited_parcels:Dictionary={}
var hostile_area:=Rect2()
var battle_view:=false
var battle_zoom_set:=false
var hostiles:Array[Vector2]=[]
var rotate_minimap:=false
var tracked_route:=PackedVector2Array()
var loot:Array[Vector2]=[]

func rotation_angle() -> float:
	return PI-heading if rotate_minimap and not large else 0.

func update_parcels() -> void:
	for key in visits:
		if visited_parcels.has(key): continue
		var field:=String(key).split(",")
		if field.size()!=2: continue
		visited_parcels[key]=WIDE.parcels(Vector2i(field[0].to_int(),field[1].to_int()),chunk_side)

func draw_parcels() -> void:
	if large and zoom<2.:
		return
	for outline in local_footprints:
		map_rect(outline,Color("#68878e"))
	var center_at:=view_center()
	var meters:=viewport_region().size.length()*.6/units()
	for key in visits:
		for parcel:Dictionary in visited_parcels.get(key,[]):
			var point:Vector2=parcel.at
			if center_at.distance_squared_to(point)>(meters+12.)*(meters+12.): continue
			var extent:=WIDE.parcel_extent(parcel)
			map_rect(Rect2(point-extent*.5,extent),Color("#5a8261") if parcel.type==&"grove" else Color("#77939a"))

func draw_bearing(from:Vector2) -> void:
	if waypoint.is_finite():
		road(from,waypoint,Color("#b8a7faaa"),1.4,true)
	elif activities.has(tracked) and not activities[tracked].done:
		var at:Vector3=activities[tracked].position
		for turn in tracked_route:
			road(from,turn,Color("#a6f3faaa"),1.6,true)
			from=turn
		road(from,Vector2(at.x,at.z),Color("#a6f3faaa"),1.6,true)
	elif goal!=Vector3.ZERO:
		road(from,Vector2(goal.x,goal.z),Color("#f2bf76aa"),1.6,true)

const SAFEHOUSES := {"Relay Safehouse":Vector2(0.,5.6),"Market Station":Vector2(3.1,37.2),"Lantern Station":Vector2(-35.,14.)}
const BUILDINGS := {"Relay Exchange":Vector2(0.,-5.),"Dispatch Depot":Vector2(16.,40.),"Lantern Apartment":Vector2(-49.65,19.2),"Lantern Shelter":Vector2(-46.6,14.4),"Maintenance Store":Vector2(-2.41,-16.98),"Relay Night Clinic":Vector2(8.48,-2.61)}
const ACCESS := {"Meridian crossing":Vector2(2.85,19.),"Floodline culvert":Vector2(-40.,345.),"Lantern foot link":Vector2(-34.,73.)}

func _ready()->void:
	clip_contents=true
	zoom_in=make_zoom_button("+",1.28,-49.)
	zoom_out=make_zoom_button("−",1./1.28,-87.)
	clear_pin=make_zoom_button("×",0.,-125.)
	clear_pin.tooltip_text="Clear custom pin"
	set_mode(false)

func make_zoom_button(caption:String,factor:float,x:float)->Button:
	var button:=Button.new()
	button.text=caption
	button.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	button.offset_left=x
	button.offset_right=x+32.
	button.offset_top=5.
	button.offset_bottom=31.
	button.anchor_bottom=0.
	button.focus_mode=Control.FOCUS_NONE
	button.pressed.connect(func():
		if factor>0.: magnify(factor,size*.5)
		else: waypoint_changed.emit(Vector2.INF))
	add_child(button)
	return button

func set_mode(expanded:bool)->void:
	if expanded and battle_view and not battle_zoom_set:
		battle_zoom_set=true
		center=Vector2(10.,43.)
		zoom=13.
	large=expanded
	dragging=false
	mouse_filter=Control.MOUSE_FILTER_STOP if large else Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER if large else Control.PRESET_TOP_RIGHT)
	if large:
		offset_left=-350
		offset_right=350
		offset_top=-291
		offset_bottom=291
		z_index=3
	else:
		offset_left=-228
		offset_right=-23
		offset_top=24
		offset_bottom=219
		z_index=1
	if zoom_in!=null:
		zoom_in.visible=large
		zoom_out.visible=large
		clear_pin.visible=large
	queue_redraw()

func place_mobile(safe:Rect2,rail_bottom:float) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	if large:
		var room:=Vector2(minf(700.,safe.size.x-32.),minf(582.,safe.end.y-rail_bottom-26.))
		size=room
		position=Vector2(safe.get_center().x-room.x*.5,rail_bottom+12.)
	else:
		size=Vector2(minf(184.,safe.size.x*.20),minf(166.,safe.size.y*.27))
		position=Vector2(safe.end.x-size.x-20.,rail_bottom+12.)
	queue_redraw()

func viewport_region()->Rect2:
	return Rect2(Vector2(6,34),size-Vector2(12,79 if large else 46))

func units()->float:
	return minf(viewport_region().size.x/1065.,viewport_region().size.y/1100.)*zoom if large else 1.34

func view_center()->Vector2:
	return center if large else Vector2(player.x,player.z)

func project_point(point:Vector2)->Vector2:
	var offset:=point-view_center()
	return viewport_region().get_center()+Vector2(offset.x,-offset.y).rotated(rotation_angle())*units()

func unproject(screen:Vector2)->Vector2:
	var offset:=((screen-viewport_region().get_center())/units()).rotated(-rotation_angle())
	return view_center()+Vector2(offset.x,-offset.y)

func magnify(factor:float,at:Vector2)->void:
	var original:=unproject(at)
	zoom=clampf(zoom*factor,1.,15.)
	center=(center+original-unproject(at)).clamp(Vector2(-570,-100),Vector2(620,1140))
	queue_redraw()

func _gui_input(event:InputEvent)->void:
	if not large: return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: magnify(1.25,event.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: magnify(.8,event.position)
			MOUSE_BUTTON_RIGHT:
				if event.pressed: waypoint_changed.emit(Vector2.INF)
			MOUSE_BUTTON_LEFT:
				pointer_button(event.pressed,event.position)
			_: return
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		pan(event.relative)
		accept_event()
	elif event is InputEventScreenTouch:
		pointer_button(event.pressed,event.position)
		accept_event()
	elif event is InputEventScreenDrag and dragging:
		pan(event.relative)
		accept_event()

func pointer_button(pressed:bool,at:Vector2)->void:
	if pressed:
		dragging=viewport_region().has_point(at)
		travel=0.
	elif dragging:
		dragging=false
		if travel<5. and viewport_region().has_point(at):
			var selected:=activity_at(at)
			if selected!=&"": activity_selected.emit(selected)
			else: waypoint_changed.emit(unproject(at))

func activity_at(at:Vector2) -> StringName:
	var closest:=8.5
	var chosen:=&""
	for id in activities:
		var mark:Dictionary=activities[id]
		var point:Vector3=mark.position
		var projected:=project_point(Vector2(point.x,point.z))
		var distance:=at.distance_to(projected)
		if distance<closest and viewport_region().has_point(projected):
			closest=distance
			chosen=id
	return chosen

func pan(relative:Vector2)->void:
	travel+=relative.length()
	center=(center+Vector2(-relative.x,relative.y)/units()).clamp(Vector2(-570,-100),Vector2(620,1140))
	queue_redraw()

func map_rect(region:Rect2,color:Color,border:=false)->void:
	if rotate_minimap and not large:
		var corners:=PackedVector2Array([project_point(region.position),
			project_point(Vector2(region.end.x,region.position.y)),project_point(region.end),
			project_point(Vector2(region.position.x,region.end.y))])
		var area:=viewport_region()
		var clip:=PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
		for shape:PackedVector2Array in Geometry2D.intersect_polygons(corners,clip):
			if shape.size()<3: continue
			if border:
				shape.append(shape[0])
				draw_polyline(shape,color,1.,true)
			else: draw_colored_polygon(shape,color)
		return
	var upper:=project_point(Vector2(region.position.x,region.end.y))
	var lower:=project_point(Vector2(region.end.x,region.position.y))
	var cropped:=Rect2(upper,lower-upper).intersection(viewport_region())
	if cropped.has_area():
		if border: draw_rect(cropped,color,false,1.)
		else: draw_rect(cropped,color)

func road(from:Vector2,to:Vector2,tint:Color,width:float,dashed:=false)->void:
	var start:=project_point(from)
	var target:=project_point(to)
	var area:=viewport_region()
	var points:=PackedVector2Array()
	if area.has_point(start): points.append(start)
	if area.has_point(target): points.append(target)
	var corners:=[area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)]
	for i in range(4):
		var hit:Variant=Geometry2D.segment_intersects_segment(start,target,corners[i],corners[(i+1)%4])
		if hit is Vector2 and not points.has(hit): points.append(hit)
	if points.size()<2: return
	if dashed: draw_dashed_line(points[0],points[1],tint,width,5.,true,true)
	else: draw_line(points[0],points[1],tint,width,true)

func marker(point:Vector2,caption:String,tint:Color,radius:float,priority:=0,symbol:=&"dot")->void:
	var at:=project_point(point)
	if not viewport_region().grow(-2.).has_point(at): return
	match symbol:
		&"loot":
			draw_rect(Rect2(at-Vector2(radius,radius),Vector2.ONE*radius*2),Color("#132b36"))
			draw_line(at-Vector2(radius,0.),at+Vector2(radius,0.),tint,1.8,true)
			draw_line(at-Vector2(0.,radius),at+Vector2(0.,radius),tint,1.8,true)
		&"hostile":
			draw_colored_polygon(PackedVector2Array([at-Vector2(0.,radius+1.),at+Vector2(radius,radius),at+Vector2(-radius,radius)]),tint)
		&"objective":
			draw_colored_polygon(PackedVector2Array([at-Vector2(0.,radius),at+Vector2(radius,0.),at+Vector2(0.,radius),at-Vector2(radius,0.)]),tint)
		_: draw_circle(at,radius,tint)
	if large and not caption.is_empty(): captions.append({"at":at,"text":caption,"tint":tint,"priority":priority})

func draw_captions()->void:
	captions.sort_custom(func(a:Dictionary,b:Dictionary): return a.priority>b.priority)
	var occupied:Array[Rect2]=[]
	var area:=viewport_region()
	var font:=ThemeDB.fallback_font
	for item in captions:
		var length:=font.get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1.,12).x
		var at:Vector2=item.at
		for delta in [Vector2(6.,-5.), Vector2(-length-6.,-5.), Vector2(6.,15.), Vector2(-length-6.,15.)]:
			var origin:Vector2=at+delta
			var box:=Rect2(origin-Vector2(3,12),Vector2(length+6.,15.))
			if not area.encloses(box) or occupied.any(func(other:Rect2): return other.intersects(box)): continue
			draw_rect(box,Color("#12202bea"))
			draw_string(font,origin,item.text,HORIZONTAL_ALIGNMENT_LEFT,-1.,12,item.tint)
			occupied.append(box)
			break

func _draw()->void:
	captions.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101b29f4"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#40868e"),false,1.3)
	var title: String="CITY MAP" if large else MAP.NAMES.get(zone,WIDE.DISTRICTS.get(zone,"Transit Link"))
	draw_string(ThemeDB.fallback_font,Vector2(12,22),title,HORIZONTAL_ALIGNMENT_LEFT,-1.,16 if large else 13,Color("#a3f5dd"))
	map_rect(WIDE.BOUNDS,Color("#1c2c37"))
	for key in visits:
		var fields:=String(key).split(",")
		if fields.size()==2:
			map_rect(WIDE.cell_rect(Vector2i(fields[0].to_int(),fields[1].to_int()),chunk_side),Color("#354d4d"))
	map_rect(Rect2(WIDE.BOUNDS.position.x,WIDE.RIVER_SOUTH,WIDE.BOUNDS.size.x,WIDE.RIVER_NORTH-WIDE.RIVER_SOUTH),Color("#1c4760"))
	var flags:={&"relay":1,&"market":2,&"residential":4}
	for id in MAP.AREAS:
		var known:bool=(discovered & flags[id])!=0
		map_rect(MAP.AREAS[id],Color("#304652") if known else Color("#22343e"))
		map_rect(MAP.AREAS[id],Color("#54848b"),true)
		marker(MAP.AREAS[id].get_center(),MAP.NAMES[id],Color("#d4bda4"),1.2,3)
	update_parcels()
	if zone==&"market" and (not large or zoom>=4.):
		for lane:Rect2 in MARKET.MARKET_ROADS: map_rect(lane,Color("#485e63"))
		for plot:Rect2 in MARKET.PLANTERS: map_rect(plot,Color("#598167"))
	draw_parcels()
	if zone==&"market" and (not large or zoom>=4.):
		for building:Rect2 in [MARKET.DEPOT,MARKET.WAREHOUSE]:
			map_rect(building,Color("#597785"))
			map_rect(building,Color("#9fb7be"),true)
	if hostile_area.has_area():
		map_rect(hostile_area,Color("#b151554c"))
		map_rect(hostile_area,Color("#f58d81"),true)
	for line in MAP.ROADS:
		for index in range(line.size()-1):
			road(line[index],line[index+1],Color("#65818b"),2.)
	for x:float in WIDE.BRIDGES:
		road(Vector2(x,73),Vector2(x,WIDE.BOUNDS.end.y),Color("#80a1ab"),2.5)
		road(Vector2(x,WIDE.RIVER_SOUTH),Vector2(x,WIDE.RIVER_NORTH),Color("#a7e6d4"),4.2)
	for z in [137.,329.,521.]:
		road(Vector2(WIDE.BOUNDS.position.x,z),Vector2(WIDE.BOUNDS.end.x,z),Color("#638088"),2.)
	road(Vector2(-34.,38.),Vector2(-34.,137.),Color("#668b8e"),1.95)
	var local_detail:=large and zoom>=2.
	for point in SAFEHOUSES:
		marker(SAFEHOUSES[point],point if local_detail else "",Color("#8ee9b6"),2.8,3)
	for point in BUILDINGS:
		var locked: bool=unavailable.get(point,false)
		marker(BUILDINGS[point],(point+" · Story lock" if locked else point) if local_detail else "",Color("#f18b9a") if locked else Color("#ffce91"),2.5,2)
	for point in ACCESS:
		marker(ACCESS[point],point if local_detail or point=="Floodline culvert" else "",Color("#9bd9e8"),2.,2)
	road(Vector2(-40.,346.),Vector2(-40.,382.),Color("#6ab8be"),2.)
	for vehicle in vehicles:
		var entry: Dictionary=vehicles[vehicle]
		var at: Vector3=entry.position
		marker(Vector2(at.x,at.z),entry.name if local_detail else "",Color("#deb1ff") if entry.available else Color("#f18b9a"),3.1,4)
	if large and zoom>=2.8:
		for name in MAP.FUTURE:
			marker(MAP.FUTURE[name],name+" · Closed",Color("#a299a4"),2.,1)
	for id in WIDE.HUBS:
		var site:Dictionary=WIDE.HUBS[id]
		var at:Vector3=site.door
		var checkpoint:Vector3=site.checkpoint
		marker(Vector2(at.x,at.z),site.name,Color("#f4ca94"),3.1)
		if zoom>=2.: marker(Vector2(checkpoint.x,checkpoint.z),"Recovery station",Color("#97f4c4"),2.0)
	if large and zoom<2.:
		marker(Vector2(-170,155),"SOUTH GRID",Color("#a8c5ce"),1.4)
		marker(Vector2(235,295),"FREIGHT BELT",Color("#a8c5ce"),1.4)
		marker(Vector2(-220,426),"FLOODLINE",Color("#a8c5ce"),1.4)
		marker(Vector2(70,632),"GLASSLINE CORRIDOR",Color("#a8c5ce"),1.4)
		marker(Vector2(-91,859),"ASHWOOD OUTSKIRTS",Color("#a8c5ce"),1.4)
	draw_bearing(Vector2(player.x,player.z))
	for hostile in hostiles: marker(hostile,"Robot contact",Color("#fb806e"),4.,5,&"hostile")
	for cache in loot: marker(cache,"Supply cache" if local_detail else "",Color("#f5d086"),4.0,3,&"loot")
	for id in activities:
		var mark:Dictionary=activities[id]
		var spot:Vector3=mark.position
		var focus:bool=id==tracked
		var color:=Color("#a6f3fa") if focus else Color("#88a2ae") if mark.done else Color("#65cfe7")
		var caption:String=("Tracking · " if focus else "")+mark.name
		if mark.done and not focus: caption+=" · logged"
		marker(Vector2(spot.x,spot.z),caption if focus or local_detail else "",color,5.1 if focus else 3.,8 if focus else 4,&"objective" if focus else &"dot")
	if goal!=Vector3.ZERO and (not battle_view or not activities.has(tracked)): marker(Vector2(goal.x,goal.z),"Objective",Color("#f2bf76"),4.,6,&"objective")
	if waypoint.is_finite():
		var pin_distance:=roundi(Vector2(player.x,player.z).distance_to(waypoint))
		marker(waypoint,"Pin · %d m" % pin_distance,Color("#b8a7fa"),4.8,7)
	draw_captions()
	if not large:
		var font:=ThemeDB.fallback_font
		draw_string(font,Vector2(size.x-22.,21.),"↑" if rotate_minimap else "N",HORIZONTAL_ALIGNMENT_LEFT,-1.,12,Color("#a3f5dd"))
		var scale_end:=Vector2(size.x-13.,size.y-10.)
		draw_line(scale_end-Vector2(units()*25.,0),scale_end,Color("#a7bcc7"),1.5,true)
		draw_string(font,scale_end-Vector2(65.,-4.),"25 m",HORIZONTAL_ALIGNMENT_LEFT,-1.,10,Color("#bcd0d6"))
	var here:=project_point(Vector2(player.x,player.z))
	if viewport_region().has_point(here):
		var forward:=Vector2(-sin(heading),cos(heading)).rotated(rotation_angle())
		draw_colored_polygon(PackedVector2Array([here+forward*8.,here+forward.rotated(2.4)*5.5,here+forward.rotated(-2.4)*5.5]),Color("#5bf8de"))
	if large:
		var font:=ThemeDB.fallback_font
		var legend:=[["Safehouse","#8ee9b6"],["Building","#ffce91"],["Vehicle","#deb1ff"],["Robot","#fb806e"],["Activity","#65cfe7"]]
		var x:=13.
		for entry in legend:
			draw_circle(Vector2(x+3.,size.y-28.),3.,Color(entry[1]))
			draw_string(font,Vector2(x+11.,size.y-24.),entry[0],HORIZONTAL_ALIGNMENT_LEFT,-1.,12,Color("#cee4ef"))
			x+=font.get_string_size(entry[0],HORIZONTAL_ALIGNMENT_LEFT,-1.,12).x+25.
		draw_string(font,Vector2(12,size.y-8.),"Pan · +/− zoom · Tap to track or pin · Dashed line guides toward objective",HORIZONTAL_ALIGNMENT_LEFT,-1.,12,Color("#cee4ef"))
