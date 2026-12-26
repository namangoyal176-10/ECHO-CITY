extends Control

const FOOT=[
	[&"shoot","FIRE"],[&"aim","AIM"],[&"jump","JUMP"],[&"interact","USE"],
	[&"reload","LOAD"],[&"swap","SWAP"],[&"sprint","SPRINT"],[&"pulse","PULSE"],
	[&"crouch","CROUCH"],[&"dodge","DODGE"],[&"shield","SHIELD"],[&"scan","SCAN"],
]
const DRIVE_LEFT=[[&"move_left","LEFT"],[&"move_right","RIGHT"]]
const DRIVE_RIGHT=[[&"move_up","GO"],[&"move_down","BRAKE / REV"],[&"handbrake","HANDBRAKE"],[&"interact","EXIT"]]
const ICONS={
	&"melee":[[-6,3],[-1,-3],[-1,-3],[5,-3],[5,-3],[7,0],[7,0],[3,4],[-6,3],[3,4]],
	&"guard_shield":[[-5,-4],[5,-4],[-5,-4],[-3,2],[5,-4],[3,2],[-3,2],[0,5],[3,2],[0,5]],
	&"field_cell":[[-6,0],[6,0],[0,-6],[0,6]],
	&"cloak":[[-7,0],[0,-5],[0,-5],[7,0],[7,0],[0,5],[0,5],[-7,0],[-7,5],[7,-5]],
	&"crouch":[[-6,4],[5,4],[-4,1],[2,1],[2,1],[5,-3]],
	&"shoot":[[-7,-4],[-7,4],[-7,-4],[1,-4],[1,-4],[6,0],[6,0],[1,4],[1,4],[-7,4]],
	&"aim":[[-6,0],[-3,0],[3,0],[6,0],[0,-6],[0,-3],[0,3],[0,6]],
	&"jump":[[-5,2],[0,-4],[0,-4],[5,2],[0,-4],[0,6]],
	&"interact":[[-5,0],[-2,3],[-2,3],[5,-4]],
	&"reload":[[-5,3],[-5,-3],[-5,-3],[4,-3],[4,-3],[4,3]],
	&"swap":[[-6,-3],[6,-3],[6,-3],[2,-6],[6,4],[-6,4],[-6,4],[-2,1]],
	&"sprint":[[-6,4],[1,-4],[1,-4],[6,4],[-3,4],[3,-2]],
	&"pulse":[[-6,1],[-2,1],[-2,1],[0,-5],[0,-5],[2,5],[2,5],[4,0],[4,0],[6,0]],
	&"shield":[[-5,-4],[5,-4],[-5,-4],[-3,2],[5,-4],[3,2],[-3,2],[0,5],[3,2],[0,5]],
	&"scan":[[-6,0],[0,-4],[0,-4],[6,0],[6,0],[0,4],[0,4],[-6,0]],
	&"dodge":[[-6,-4],[-2,0],[-2,0],[-6,4],[0,-4],[4,0],[4,0],[0,4]],
	&"move_left":[[4,-5],[-3,0],[-3,0],[4,5]],
	&"move_right":[[-4,-5],[3,0],[3,0],[-4,5]],
	&"move_up":[[-5,3],[0,-3],[0,-3],[5,3]],
	&"move_down":[[-5,-3],[0,3],[0,3],[5,-3]],
	&"handbrake":[[-4,-5],[-4,5],[4,-5],[4,5],[-4,0],[4,0]],
	&"map":[[-5,-4],[0,-2],[0,-2],[5,-4],[-5,4],[0,6],[0,6],[5,4],[-5,-4],[-5,4],[5,-4],[5,4]],
	&"settings":[[-5,-4],[5,-4],[-5,0],[5,0],[-5,4],[5,4]],
	&"vehicle_camera":[[-6,-3],[6,-3],[-6,3],[6,3],[-6,-3],[-6,3],[6,-3],[6,3]],
}
const HOLD=[&"shoot",&"sprint",&"move_up",&"move_down",&"move_left",&"move_right"]
signal action_pressed(action:StringName)
signal view_drag(delta:Vector2)

var bounds:=Rect2()
var look_exclusion:=Rect2()
var buttons:Dictionary={}
var fingers:Dictionary={}
var held:Dictionary={}
var mode:=&"foot"
var confined:=false
var armed:=false
var context:=false
var parkour:=false
var shield:=false
var cloak:=false
var cloak_shield:=false
var scan:=false
var recovery:=false
var stances:=Vector2i.ZERO
var scale_buttons:=1.
var opacity:=.78
var offset:=0.
var inset:=0.
var rail_end:=0.
var controls_top:=0.
var move_center:=Vector2.ZERO
var move:=Vector2.ZERO
var axis_radius:=88.

static func safe_view(viewport:Vector2,window:Vector2,safe:Rect2) -> Rect2:
	var full:=Rect2(Vector2.ZERO,viewport)
	if window.x<=0. or window.y<=0. or not safe.has_area(): return full
	var ratio:=minf(window.x/viewport.x,window.y/viewport.y)
	var padding:=(window-viewport*ratio)*.5
	var area:=Rect2((safe.position-padding)/ratio,safe.size/ratio).intersection(full)
	return area if area.size.x>=viewport.x*.5 and area.size.y>=viewport.y*.5 else full

func layout(safe:Rect2) -> void:
	bounds=safe
	buttons.clear()
	var side:=minf(safe.size.x/900.,safe.size.y/520.)
	var cell:=Vector2(77.,60.)*clampf(scale_buttons,.8,1.25)*minf(1.,side)
	var stride:=cell+Vector2.ONE*8.
	var inward:=clampf(inset,0.,1.)*minf(54.,safe.size.x*.045)
	var end:=safe.end-Vector2(20.+inward,20.)
	controls_top=end.y-cell.y-stride.y*2.
	end.y-=clampf(offset,0.,1.)*minf(safe.size.y*.15,85.)
	var right:=end-cell
	var top:=Vector2(safe.end.x-20.-cell.x,safe.position.y+18.)
	rail_end=top.y+cell.y
	put(&"settings","SET",top,cell)
	if not confined: put(&"map","MAP",top-Vector2(stride.x,0.),cell)
	if mode==&"map":
		buttons.erase(&"settings")
		queue_redraw()
		return
	if mode==&"drive":
		for i in DRIVE_LEFT.size():
			var item:Array=DRIVE_LEFT[i]
			put(item[0],item[1],Vector2(safe.position.x+20.+inward+stride.x*i,right.y),cell)
		for i in DRIVE_RIGHT.size():
			var item:Array=DRIVE_RIGHT[i]
			put(item[0],item[1],right-Vector2(stride.x*(i%2),stride.y*floori(i/2.0)),cell)
		put(&"vehicle_camera","CAM",right-Vector2(0.,stride.y*2.),cell)
		put(&"vehicle_recover","RESET",right-Vector2(stride.x,stride.y*2.),cell)
	else:
		for i in FOOT.size():
			var item:Array=FOOT[i]
			var key:StringName=item[0]
			if (key in [&"shoot",&"aim",&"reload",&"swap"] and not armed) or (key==&"interact" and not context): continue
			if (key==&"scan" and not scan) or (key==&"dodge" and not parkour) or (key==&"shield" and not shield): continue
			put(key,"CLOAK" if key==&"shield" and cloak else item[1],right-Vector2(stride.x*(i%4),stride.y*floori(i/4.0)),cell)
		var center_column:=safe.position.x+safe.size.x*.30+inward*.35
		put(&"melee","MELEE",Vector2(center_column,right.y-stride.y),cell)
		if recovery: put(&"field_cell","HEAL",Vector2(center_column,right.y),cell)
		if cloak_shield: put(&"guard_shield","SHIELD",Vector2(center_column,right.y-stride.y*2.),cell)
		axis_radius=clampf(cell.y*1.35,38.,90.)
	queue_redraw()

func put(action:StringName,caption:String,at:Vector2,dimensions:Vector2) -> void:
	buttons[action]={"rect":Rect2(at,dimensions),"caption":caption}

func show_stances(aimed:bool,crouched:bool) -> void:
	var next:=Vector2i(int(aimed),int(crouched))
	if next==stances: return
	stances=next
	queue_redraw()

func cancel() -> void:
	fingers.clear()
	held.clear()
	move=Vector2.ZERO
	queue_redraw()

func input_event(event:InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if not fingers.has(event.index): return false
			var action:StringName=fingers[event.index]
			fingers.erase(event.index)
			if held.get(action,-1)==event.index: held.erase(action)
			if action==&"movement": move=Vector2.ZERO
			queue_redraw()
			return true
		if fingers.has(event.index): return true
		for action in buttons:
			if buttons[action].rect.has_point(event.position):
				fingers[event.index]=action
				if not held.has(action):
					held[action]=event.index
					if action==&"shoot" or (action not in HOLD and action!=&"handbrake"): action_pressed.emit(action)
					queue_redraw()
				return true
		if mode==&"map" or not bounds.has_point(event.position) or look_exclusion.has_point(event.position): return false
		var left:bool=event.position.x<bounds.position.x+bounds.size.x*.43
		if mode==&"foot" and left and event.position.y>=bounds.position.y+bounds.size.y*.36 and not held.has(&"movement"):
			fingers[event.index]=&"movement"
			held[&"movement"]=event.index
			move_center=event.position
		elif not left and not held.has(&"look"):
			fingers[event.index]=&"look"
			held[&"look"]=event.index
		else: return false
		queue_redraw()
		return true
	if event is InputEventScreenDrag and fingers.has(event.index):
		match fingers[event.index]:
			&"movement":
				var raw:Vector2=((event.position-move_center)/axis_radius).limit_length()
				move=raw.normalized()*remap(raw.length(),.10,1.,0.,1.) if raw.length()>.10 else Vector2.ZERO
			&"look": view_drag.emit(event.relative)
		queue_redraw()
		return true
	return false

func drive_axes() -> Vector2:
	return Vector2(int(held.has(&"move_right"))-int(held.has(&"move_left")),int(held.has(&"move_down"))-int(held.has(&"move_up")))

func _draw() -> void:
	for action in buttons:
		var entry:Dictionary=buttons[action]
		var box:Rect2=entry.rect
		var selected:bool=held.has(action) or (action==&"aim" and stances.x>0) or (action==&"crouch" and stances.y>0)
		draw_style_box(button_style(selected,action==&"shoot"),box)
		var font:=ThemeDB.fallback_font
		var size_px:=maxi(10,mini(14,roundi(box.size.y*.27)))
		var span:=font.get_string_size(entry.caption,HORIZONTAL_ALIGNMENT_LEFT,-1.,size_px)
		var glyph:Array=ICONS.get(&"cloak" if action==&"shield" and cloak else action,[])
		var ink:=Color(.91,1.,1.,maxf(opacity,.74))
		var center:=box.get_center()
		if not glyph.is_empty() and box.size.y>=42.:
			for i in range(0,glyph.size(),2):
				draw_line(center+Vector2(glyph[i][0],glyph[i][1]-8),center+Vector2(glyph[i+1][0],glyph[i+1][1]-8),ink,1.7,true)
		draw_string(font,center+Vector2(-span.x*.5,size_px*.33+(8. if not glyph.is_empty() and box.size.y>=42. else 0.)),entry.caption,HORIZONTAL_ALIGNMENT_LEFT,-1.,size_px,ink)
	if mode==&"foot":
		var anchor:=move_center if held.has(&"movement") else bounds.position+Vector2(axis_radius+24.+inset*48.,bounds.size.y-axis_radius-27.-offset*70.)
		draw_circle(anchor,axis_radius,Color(.22,.42,.50,opacity*.26))
		draw_arc(anchor,axis_radius,0.,TAU,32,Color(.57,.91,.95,opacity*.51),2.,true)
		draw_circle(anchor+move*axis_radius*.7,axis_radius*.32,Color(.51,.89,.88,opacity*.66))

var styles:Dictionary={}
func button_style(down:bool,fire:=false) -> StyleBoxFlat:
	var key:=Vector3(opacity,float(down),float(fire))
	if styles.has(key): return styles[key]
	if styles.size()>4: styles.clear()
	var finish:=StyleBoxFlat.new()
	finish.bg_color=Color(.17,.47,.57,opacity) if down else Color(.09,.19,.27,opacity)
	finish.border_color=Color(1.,.72,.38,opacity) if fire else Color(.54,.75,.81,opacity)
	finish.set_border_width_all(1)
	finish.set_corner_radius_all(22)
	styles[key]=finish
	return finish
