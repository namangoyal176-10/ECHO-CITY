extends CanvasLayer

const DIFFICULTY=preload("res://enemies/combat_difficulty.gd")
const TOUCH=preload("res://mobile/touch_pad.gd")
const MOBILE=preload("res://mobile/profile.gd")
const CITY_MAP=preload("res://ui/city_map.gd")
var city_map:Control
var combat_feedback:Control

signal action_requested(action: StringName)
signal option_changed(option: StringName,value: float)
var combat_line: HBoxContainer
var combat_name: Label
var combat_health: ProgressBar
var objective: Label
var briefing: Label
var radio: Label
var speed_panel: VBoxContainer
var speed_label: Label
var vehicle_detail: Label
var integrity_caption: Label
var pulse_caption: Label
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
var game_margin:MarginContainer
var mobile_pad:Control
var touch_layout_key:Array=[]
var foot_help:Label
var drive_help:Label
var camera_veil: ColorRect
var camera_fade: Tween
var vehicle_mode:=false
var confined:=false
var toast_timer := 0.0
var diagnostic_box:PanelContainer
var diagnostic_label:Label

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
	game_margin=margin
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
	radio=frame_label("",16,Color("#b9d0da"))
	radio.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(with_map_margin(radio))
	radio.hide()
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
	rows.add_child(with_map_margin(weapon))
	integrity_caption=health.get_parent().get_child(0)
	pulse_caption=energy.get_parent().get_child(0)
	speed_panel=VBoxContainer.new()
	speed_panel.add_theme_constant_override("separation",1)
	speed_label=frame_label("",35,Color("#d6f8f9"))
	speed_panel.add_child(speed_label)
	vehicle_detail=frame_label("",14,Color("#a9c4d0"))
	vehicle_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	speed_panel.add_child(vehicle_detail)
	rows.add_child(speed_panel)
	speed_panel.hide()
	weapon.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	armory_stats=frame_label("",16,Color("#99dbe3"))
	armory_stats.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(with_map_margin(armory_stats))
	armory_stats.hide()
	combat_feedback=preload("res://ui/combat_feedback.gd").new()
	add_child(combat_feedback)
	combat_feedback.mouse_filter=Control.MOUSE_FILTER_IGNORE
	combat_feedback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	if not OS.has_feature("mobile"):
		foot_help=frame_label("WASD MOVE  ·  E USE  ·  Q PULSE  ·  F MELEE  ·  1–3 EQUIP  ·  RMB AIM  ·  LMB FIRE  ·  R RELOAD  ·  M MAP  ·  J TRACK  ·  H CELL  ·  F2 SETTINGS",13,Color("#cad7e2"))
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
	camera_veil=ColorRect.new()
	camera_veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	camera_veil.color=Color("#09162000")
	camera_veil.z_index=1
	add_child(camera_veil)
	camera_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func camera_transition() -> void:
	if camera_fade!=null: camera_fade.kill()
	camera_veil.color.a=.78
	camera_fade=create_tween()
	camera_fade.tween_property(camera_veil,"color:a",0.,.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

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

func enable_mobile(values:Dictionary) -> void:
	mobile_pad=TOUCH.new()
	mobile_pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mobile_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mobile_pad.z_index=4
	add_child(mobile_pad)
	mobile_pad.action_pressed.connect(func(action): action_requested.emit(action))
	update_touch_settings(values)
	diagnostic_box=PanelContainer.new()
	diagnostic_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	diagnostic_box.z_index=2
	diagnostic_box.hide()
	add_child(diagnostic_box)
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#0b1a26e8")
	style.set_corner_radius_all(10)
	style.set_content_margin_all(10.)
	diagnostic_box.add_theme_stylebox_override("panel",style)
	diagnostic_label=frame_label("",15,Color("#b6e7e4"))
	diagnostic_box.add_child(diagnostic_label)

func show_diagnostics(show_panel:bool, text:String) -> void:
	if diagnostic_box==null: return
	diagnostic_box.visible=show_panel and not city_map.large and not panel.visible
	if diagnostic_box.visible:
		diagnostic_label.text=text
		diagnostic_box.position=Vector2(mobile_pad.bounds.end.x-333.,city_map.position.y+city_map.size.y+8.)

func update_touch_settings(values:Dictionary) -> void:
	if mobile_pad==null: return
	mobile_pad.scale_buttons=values[&"TouchSize"]
	mobile_pad.opacity=values[&"TouchOpacity"]
	mobile_pad.offset=values[&"TouchPosition"]
	mobile_pad.inset=values[&"TouchInset"]
	touch_layout_key=[]

func refresh_mobile(armed:bool,nearby:bool,recovery:=false) -> void:
	if mobile_pad==null: return
	mobile_pad.visible=not panel.visible
	var size:=get_viewport().get_visible_rect().size
	var safe:=Rect2(Vector2.ZERO,size)
	if OS.has_feature("mobile"):
		safe=TOUCH.safe_view(size,Vector2(DisplayServer.window_get_size()),Rect2(DisplayServer.get_display_safe_area()))
	var next:=&"map" if city_map.large else &"drive" if vehicle_mode else &"foot"
	var key:=[safe,next,armed,nearby,mobile_pad.parkour,mobile_pad.shield,mobile_pad.scan,mobile_pad.cloak,mobile_pad.cloak_shield,confined,recovery]
	if touch_layout_key==key: return
	if mobile_pad.mode!=next: mobile_pad.cancel()
	touch_layout_key=key
	mobile_pad.mode=next
	mobile_pad.confined=confined
	mobile_pad.armed=armed
	mobile_pad.context=nearby
	mobile_pad.recovery=recovery
	mobile_pad.layout(safe)
	city_map.place_mobile(safe,mobile_pad.rail_end)
	mobile_pad.look_exclusion=city_map.get_rect() if not confined and not city_map.large else Rect2()
	game_margin.add_theme_constant_override("margin_left",23+roundi(safe.position.x))
	game_margin.add_theme_constant_override("margin_right",23+roundi(size.x-safe.end.x))
	game_margin.add_theme_constant_override("margin_top",23+roundi(safe.position.y))
	game_margin.add_theme_constant_override("margin_bottom",roundi(size.y-mobile_pad.controls_top+8.))

func set_advanced(parkour:bool,_slide:bool,shield:bool,memory:=false,cloak:=false)->void:
	if mobile_pad==null: return
	mobile_pad.parkour=parkour
	mobile_pad.shield=shield or cloak
	mobile_pad.cloak=cloak
	mobile_pad.cloak_shield=cloak and shield
	mobile_pad.scan=memory or parkour

func blocks_touch(at:Vector2) -> bool:
	if mobile_pad==null: return false
	for entry in mobile_pad.buttons.values():
		if entry.rect.has_point(at): return true
	return false

func update_suit(integrity:int, cells:int) -> void:
	health.value=integrity
	energy.value=cells
	integrity_caption.text="INTEGRITY   %d / %d" % [integrity,roundi(health.max_value)]
	pulse_caption.text="PULSE CELLS   %d" % cells

func update_vehicle(kph:int, reverse:bool, camera_name:String, condition:int, charge:int, pin:String) -> void:
	speed_label.text="%s  %02d km/h" % ["R" if reverse else "D",kph]
	vehicle_detail.text="%s   ·   CHASSIS %d%%   ·   CHARGE %d%%%s" % [camera_name,condition,charge,pin]

func set_vehicle_mode(mounted:bool)->void:
	vehicle_mode=mounted
	speed_panel.visible=mounted and not panel.visible and not city_map.large
	weapon.visible=not mounted
	health.get_parent().visible=not mounted
	energy.get_parent().visible=not mounted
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
		arena_map_disabled := false, roam_available := false, survival_mode := false, quick_battle := false) -> void:
	confined=arena_map_disabled
	if confined:
		if foot_help!=null: foot_help.text=foot_help.text.replace("  ·  M MAP","").replace("  ·  J TRACK","").replace("  ·  H CELL","")
	var backdrop:=StyleBoxFlat.new()
	backdrop.bg_color=Color("#0b1925f5")
	backdrop.border_color=Color("#376b76")
	backdrop.set_border_width_all(1)
	backdrop.set_corner_radius_all(9)
	backdrop.content_margin_left=16
	backdrop.content_margin_right=16
	backdrop.content_margin_top=12
	backdrop.content_margin_bottom=12
	panel.add_theme_stylebox_override("panel",backdrop)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size=Vector2(364,455)
	panel.offset_top=-244
	panel.add_child(scroll)
	var rows:=VBoxContainer.new()
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",8)
	scroll.add_child(rows)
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
	var numbers:=CheckButton.new()
	numbers.text="Show damage numbers"
	numbers.set_pressed_no_signal(values.get(&"DamageNumbers",0.)>.5)
	numbers.toggled.connect(func(on): option_changed.emit(&"DamageNumbers",float(on)))
	rows.add_child(numbers)
	var quality:=OptionButton.new()
	for name in ["Low","Balanced","High"]: quality.add_item(name)
	quality.select(int(values[&"Quality"]))
	quality.item_selected.connect(func(index): option_changed.emit(&"Quality",float(index)))
	quality.custom_minimum_size.y=36
	if mobile_pad!=null:
		for group:Dictionary in [MOBILE.CONTROL,MOBILE.VIDEO]:
			for key in group:
				var rule:Array=group[key]
				rows.add_child(frame_label(rule[4],15,Color.WHITE))
				var slider:=HSlider.new()
				slider.custom_minimum_size=Vector2(324,40)
				slider.min_value=rule[0]
				slider.max_value=rule[1]
				slider.step=rule[2]
				slider.set_value_no_signal(values[key])
				slider.value_changed.connect(func(value): option_changed.emit(key,value))
				if key in MOBILE.VIDEO:
					quality.item_selected.connect(func(index): slider.set_value_no_signal(MOBILE.PRESETS[index][MOBILE.VIDEO.keys().find(key)]))
				rows.add_child(slider)
	rows.add_child(quality)
	if mobile_pad!=null:
		for entry in [[&"diagnostics","Toggle diagnostics panel"],[&"diagnostics_export","Export diagnostics to file and clipboard"]]:
			var button:=Button.new()
			button.text=entry[1]
			button.custom_minimum_size.y=42
			button.pressed.connect(func(): action_requested.emit(entry[0]))
			rows.add_child(button)
	var challenge:=OptionButton.new()
	for option in DIFFICULTY.NAMES: challenge.add_item("Combat · "+option)
	challenge.select(int(values[&"Difficulty"]))
	challenge.item_selected.connect(func(index): option_changed.emit(&"Difficulty",float(index)))
	rows.add_child(challenge)
	if arena:
		var controls:=HBoxContainer.new()
		rows.add_child(controls)
		for item in ([["Restart Survival",&"arena_reset"]] if survival_mode else [["Next Encounter",&"enemy"],["Reset Arena",&"arena_reset"]]):
			var control:=Button.new()
			control.text=item[0]
			control.pressed.connect(func(): action_requested.emit(item[1]))
			controls.add_child(control)
	var resume:=Button.new()
	resume.text="Resume"
	resume.pressed.connect(func(): action_requested.emit(&"settings"))
	rows.add_child(resume)
	if quick_battle:
		var restart:=Button.new()
		restart.text="Restart Quick Battle"
		restart.custom_minimum_size.y=42
		restart.pressed.connect(func(): action_requested.emit(&"restart_quick"))
		rows.add_child(restart)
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

func start_briefing(id: int, name: String, comms: String) -> void:
	start_operation("2087  /  RELAY EXCHANGE  /  %s" % name.to_upper() if id==1 else "LEVEL %02d   /   %s" % [id,name.to_upper()],comms)

func start_operation(title:String,comms:String) -> void:
	announce(title)
	radio.text=comms
	radio.modulate.a=1.
	radio.show()
	briefing_timer=7.8

func announce(caption: String) -> void:
	briefing.text=caption
	radio.hide()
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
		radio.modulate.a=briefing.modulate.a
		if briefing_timer==0.:
			briefing.hide()
			radio.hide()
	if toast_timer>0:
		toast_timer-=delta
		if toast_timer<=0.: toast.text=""
