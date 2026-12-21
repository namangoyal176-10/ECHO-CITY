extends CanvasLayer

const DIFFICULTY=preload("res://enemies/combat_difficulty.gd")
const CITY_MAP=preload("res://ui/city_map.gd")
var city_map:Control

signal action_requested(action: StringName)
signal option_changed(option: StringName,value: float)
var combat_line: HBoxContainer
var combat_name: Label
var combat_health: ProgressBar
var objective: Label
var briefing: Label
var briefing_timer := 0.
var health:ProgressBar
var energy:ProgressBar
var weapon:Label
var armory_stats:Label
var crosshair:Label
var status: Label
var prompt: Label
var toast: Label
var panel: PanelContainer
var touch_row: HBoxContainer
var drive_row:HBoxContainer
var abilities_row:HBoxContainer
var foot_help:Label
var drive_help:Label
var vehicle_mode:=false
var confined:=false
var toast_timer := 0.0

func frame_label(text: String, size: int, tint: Color) -> Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",tint)
	label.add_theme_color_override("font_outline_color",Color("#08131e"))
	label.add_theme_constant_override("outline_size",6)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

func _ready() -> void:
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,23)
	add_child(margin)
	var rows:=VBoxContainer.new()
	rows.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation",7)
	margin.add_child(rows)
	rows.add_child(frame_label("ECHO CITY",19,Color("#6ceada")))
	briefing=frame_label("",15,Color("#8ee8de"))
	rows.add_child(with_map_margin(briefing))
	combat_line=HBoxContainer.new()
	combat_line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	combat_name=frame_label("",15,Color("#ffca9c"))
	combat_line.add_child(combat_name)
	combat_health=ProgressBar.new()
	combat_health.custom_minimum_size=Vector2(142,14)
	combat_health.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	combat_health.show_percentage=false
	combat_health.mouse_filter=Control.MOUSE_FILTER_IGNORE
	combat_line.add_child(combat_health)
	rows.add_child(combat_line)
	combat_line.hide()
	briefing.hide()
	objective=frame_label("",22,Color("#e5eff5"))
	objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(with_map_margin(objective))
	status=frame_label("",16,Color("#a9b8c9"))
	rows.add_child(with_map_margin(status))
	var meters:=HBoxContainer.new()
	rows.add_child(meters)
	health=add_meter(meters,"INTEGRITY",100.,Color("#ff9870"))
	energy=add_meter(meters,"SUIT CELLS",4.,Color("#68ebea"))
	weapon=frame_label("",18,Color("#d9f7fa"))
	rows.add_child(weapon)
	armory_stats=frame_label("",16,Color("#99dbe3"))
	armory_stats.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(with_map_margin(armory_stats))
	armory_stats.hide()
	crosshair=frame_label("+",27,Color("#dafcfc"))
	crosshair.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(crosshair)
	crosshair.visible=false
	toast=frame_label("",18,Color("#ffce88"))
	toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(with_map_margin(toast))
	var gap:=Control.new()
	gap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
	rows.add_child(gap)
	prompt=frame_label("",19,Color("#91f6e8"))
	prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(prompt)
	if OS.has_feature("mobile"):
		touch_row=HBoxContainer.new()
		touch_row.alignment=BoxContainer.ALIGNMENT_END
		touch_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rows.add_child(touch_row)
		abilities_row=HBoxContainer.new()
		abilities_row.alignment=BoxContainer.ALIGNMENT_END
		abilities_row.hide()
		rows.add_child(abilities_row)
		for item in [[&"settings","SET"],[&"map","MAP"],[&"log","TRACK"],[&"field_cell","CELL"],[&"jump","JUMP"],[&"crouch","CROUCH"],[&"interact","USE"],[&"pulse","PULSE"],[&"aim","AIM"],[&"shoot","FIRE"],[&"reload","LOAD"],[&"swap","SWAP"]]:
			add_touch_action(item[0],item[1])
		drive_row=HBoxContainer.new()
		drive_row.alignment=BoxContainer.ALIGNMENT_END
		drive_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rows.add_child(drive_row)
		for control in [[&"move_left","LEFT"],[&"move_right","RIGHT"],[&"move_up","GO"],[&"move_down","REV"],[&"jump","BRAKE"]]:
			add_touch_action(control[0],control[1],drive_row,true)
		for control in [[&"interact","EXIT"],[&"vehicle_recover","RESET"],[&"vehicle_camera","CAM"],[&"map","MAP"],[&"settings","SET"]]:
			add_touch_action(control[0],control[1],drive_row)
		drive_row.hide()
	else:
		foot_help=frame_label("WASD MOVE  ·  E USE  ·  Q PULSE  ·  1–3 EQUIP  ·  RMB AIM  ·  LMB FIRE  ·  R RELOAD  ·  M MAP  ·  J TRACK  ·  H CELL  ·  F2 SETTINGS",13,Color("#cad7e2"))
		drive_help=frame_label("W ACCELERATE   ·   S BRAKE / REVERSE   ·   A/D STEER   ·   SPACE HANDBRAKE   ·   E EXIT   ·   V VIEW   ·   R RECOVER   ·   M MAP",13,Color("#cad7e2"))
		rows.add_child(foot_help)
		rows.add_child(drive_help)
		drive_help.hide()
	panel=PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left=-188
	panel.offset_right=188
	panel.offset_top=-155
	panel.z_index=2
	panel.visible=false
	add_child(panel)
	city_map=CITY_MAP.new()
	add_child(city_map)

func with_map_margin(label:Label) -> MarginContainer:
	var wrap:=MarginContainer.new()
	wrap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wrap.add_theme_constant_override("margin_right",226)
	wrap.add_child(label)
	return wrap

func add_meter(parent:Container,title:String,maximum:float,tint:Color) -> ProgressBar:
	var item:=VBoxContainer.new()
	parent.add_child(item)
	item.add_child(frame_label(title,11,Color("#ddedf0")))
	var meter:=ProgressBar.new()
	meter.custom_minimum_size=Vector2(140,9)
	meter.max_value=maximum
	meter.value=maximum
	meter.show_percentage=false
	var fill:=StyleBoxFlat.new()
	fill.bg_color=tint
	fill.set_corner_radius_all(2)
	meter.add_theme_stylebox_override("fill",fill)
	item.add_child(meter)
	return meter

func add_touch_action(action: StringName, caption: String, row:HBoxContainer=null,held:=false) -> void:
	var cell:=PanelContainer.new()
	cell.custom_minimum_size=Vector2(74,48)
	cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#20384be6")
	style.border_color=Color("#598297")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	cell.add_theme_stylebox_override("panel",style)
	var target:=touch_row if row==null else row
	target.add_child(cell)
	cell.set_meta(&"action",action)
	var label:=frame_label(caption,15,Color("#ebf8ff"))
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cell.add_child(label)
	var press:=TouchScreenButton.new()
	var hit:=RectangleShape2D.new()
	hit.size=cell.custom_minimum_size
	press.shape=hit
	press.shape_centered=false
	press.position=hit.size*.5
	cell.add_child(press)
	if held: press.action=action
	press.pressed.connect(func():
		style.bg_color=Color("#28667e")
		if not held: action_requested.emit(action))
	press.released.connect(func(): style.bg_color=Color("#20384be6"))

func set_advanced(parkour:bool,_slide:bool,shield:bool)->void:
	if abilities_row!=null and parkour:
		add_touch_action(&"scan","SCAN",abilities_row)
		add_touch_action(&"dodge","DODGE",abilities_row)
		if shield: add_touch_action(&"shield","SHIELD",abilities_row)
		abilities_row.show()

func blocks_touch(at: Vector2) -> bool:
	for row in [drive_row if vehicle_mode else touch_row,abilities_row]:
		if row==null or not row.visible: continue
		for cell: Control in row.get_children():
			if cell.get_global_rect().has_point(at): return true
	return false

func set_vehicle_mode(mounted:bool)->void:
	if abilities_row!=null: abilities_row.visible=abilities_row.get_child_count()>0 and not mounted and not panel.visible and not city_map.large
	vehicle_mode=mounted
	health.get_parent().visible=not mounted
	energy.get_parent().visible=not mounted
	if touch_row!=null:
		touch_row.visible=not mounted and not panel.visible
		drive_row.visible=mounted and not panel.visible
	if foot_help!=null:
		foot_help.visible=not mounted
		drive_help.visible=mounted

func combat_target(caption:String, value:float, maximum:float, boss:bool) -> void:
	combat_line.visible=maximum>0. and not panel.visible and not city_map.large
	if not combat_line.visible: return
	combat_name.text=caption+"   %d / %d" % [roundi(value),roundi(maximum)]
	combat_health.max_value=maximum
	combat_health.value=value
	combat_health.custom_minimum_size.x=260 if boss else 142

func settings(values: Dictionary, main_menu := false, tutorial := false, arena := false,
		arena_map_disabled := false, roam_available := false) -> void:
	confined=arena_map_disabled
	if confined:
		if foot_help!=null: foot_help.text=foot_help.text.replace("  ·  M MAP","").replace("  ·  J TRACK","").replace("  ·  H CELL","")
		if touch_row!=null:
			for cell in touch_row.get_children():
				if cell.get_meta(&"action",&"") in [&"map",&"log",&"field_cell"]: cell.hide()
	var rows:=VBoxContainer.new()
	rows.add_theme_constant_override("separation",8)
	panel.add_child(rows)
	rows.add_child(frame_label("SETTINGS",22,Color("#77efe3")))
	for name in [&"Music",&"Ambience",&"Effects",&"Sensitivity"]:
		rows.add_child(frame_label(str(name),15,Color.WHITE))
		var slider:=HSlider.new()
		slider.custom_minimum_size.x=340
		slider.min_value=.25 if name==&"Sensitivity" else 0.
		slider.max_value=2.25 if name==&"Sensitivity" else 1.
		slider.step=.05
		slider.set_value_no_signal(values[name])
		slider.value_changed.connect(func(value): option_changed.emit(name,value))
		rows.add_child(slider)
	var quality:=OptionButton.new()
	for name in ["Low","Balanced","High"]: quality.add_item(name)
	quality.select(int(values[&"Quality"]))
	quality.item_selected.connect(func(index): option_changed.emit(&"Quality",float(index)))
	rows.add_child(quality)
	var challenge:=OptionButton.new()
	for option in DIFFICULTY.NAMES: challenge.add_item("Combat · "+option)
	challenge.select(int(values[&"Difficulty"]))
	challenge.item_selected.connect(func(index): option_changed.emit(&"Difficulty",float(index)))
	rows.add_child(challenge)
	if arena:
		var controls:=HBoxContainer.new()
		rows.add_child(controls)
		for item in [["Next Encounter",&"enemy"],["Reset Arena",&"arena_reset"]]:
			var control:=Button.new()
			control.text=item[0]
			control.pressed.connect(func(): action_requested.emit(item[1]))
			controls.add_child(control)
	var resume:=Button.new()
	resume.text="Resume"
	resume.pressed.connect(func(): action_requested.emit(&"settings"))
	rows.add_child(resume)
	if tutorial:
		var skip:=Button.new()
		skip.text="Skip Movement Tutorial"
		var confirm:=ConfirmationDialog.new()
		confirm.title="Skip The Awakening?"
		confirm.dialog_text="Finish the tutorial and unlock Dead Channel. You can replay The Awakening later."
		confirm.ok_button_text="Skip Tutorial"
		confirm.confirmed.connect(func(): action_requested.emit(&"skip_tutorial"))
		add_child(confirm)
		skip.pressed.connect(func(): confirm.popup_centered(Vector2i(425,160)))
		rows.add_child(skip)
	if roam_available:
		var roam:=Button.new()
		roam.text="Return to Free Roam"
		roam.pressed.connect(func(): action_requested.emit(&"free_roam"))
		rows.add_child(roam)
	if main_menu:
		var menu:=Button.new()
		menu.text="Return to Main Menu"
		menu.pressed.connect(func(): action_requested.emit(&"menu"))
		rows.add_child(menu)
	var weather:=Button.new()
	weather.text="Cycle weather"
	weather.pressed.connect(func(): action_requested.emit(&"weather"))
	rows.add_child(weather)
	if not OS.has_feature("mobile"):
		var full:=Button.new()
		full.text="Toggle fullscreen (F11)"
		full.pressed.connect(func(): action_requested.emit(&"fullscreen"))
		rows.add_child(full)

func start_briefing(id: int, name: String) -> void:
	announce("LEVEL %02d   /   %s" % [id,name.to_upper()])

func announce(caption: String) -> void:
	briefing.text=caption
	briefing.modulate.a=1.
	briefing.show()
	briefing_timer=6.

func flash(message: String) -> void:
	toast.text=message
	toast_timer=3.6

func _process(delta: float) -> void:
	if briefing_timer>0.:
		briefing_timer=maxf(0.,briefing_timer-delta)
		briefing.modulate.a=minf(briefing_timer,1.)
		if briefing_timer==0.: briefing.hide()
	if toast_timer>0:
		toast_timer-=delta
		if toast_timer<=0.: toast.text=""
