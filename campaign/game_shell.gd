extends Node

const WORLD = preload("res://exchange.tscn")
const MENU = preload("res://ui/campaign_menu.gd")
const PROGRESS = preload("res://campaign/progress.gd")
const SAVE = preload("res://save/phase_one_save.gd")

var world: Node
var menu
var profile := SAVE.PATH
var replay_touch_input:=false

const DESKTOP_REVIEW=[
	"--smoke","--benchmark","--combat-smoke","--district-smoke","--practice-smoke","--city-smoke",
	"--trace-smoke","--enemy-practice-smoke","--west-link-smoke","--wide-smoke","--vehicle-range-smoke",
	"--vehicle-smoke","--review-capture","--city-review","--expanse-review","--wide-profile","--vehicle-profile",
]
const TRAINING={"--enemy-practice":"enemy","--practice":"combat","--vehicle-practice":"vehicle","--survival":"survival"}

static func startup_route(args:PackedStringArray,mobile:bool) -> String:
	if mobile: return "menu"
	for arg in args:
		if arg in DESKTOP_REVIEW: return "review"
	return TRAINING.get(args[0],"menu") if args.size()==1 else "menu"

func _ready() -> void:
	var mobile:=OS.has_feature("mobile")
	var route:=startup_route(OS.get_cmdline_user_args(),mobile)
	if route=="review":
		world=WORLD.instantiate()
		add_child(world)
		return
	if mobile:
		Engine.max_fps=30
		get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	profile=PROGRESS.active_profile()
	menu=MENU.new()
	add_child(menu)
	menu.open(self)
	if mobile: show_startup()
	if route!="menu": play(route,0,true,false)

func show_startup() -> void:
	var layer:=CanvasLayer.new()
	layer.layer=100
	add_child(layer)
	var veil:=ColorRect.new()
	veil.color=Color("#09131e")
	layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack:=VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",18)
	center.add_child(stack)
	var logo:=TextureRect.new()
	logo.texture=preload("res://assets/exchange_icon.svg")
	logo.custom_minimum_size=Vector2(118,118)
	logo.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stack.add_child(logo)
	for title in ["ECHO CITY","Loading profile"]:
		var label:=Label.new()
		label.text=title
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",34 if title=="ECHO CITY" else 18)
		stack.add_child(label)
	var fade:=layer.create_tween()
	fade.tween_interval(.55)
	fade.tween_property(veil,"modulate:a",0.,.20)
	fade.tween_callback(layer.queue_free)

func play(mode: String, level: int, start: bool, replay: bool) -> void:
	launch.call_deferred(mode,level,start,replay)

func quick_battle(elite:=false,combat_difficulty:=-1) -> void:
	launch.call_deferred("quick",0,false,false,&"meridian_quick_elite" if elite else &"meridian_quick_battle",combat_difficulty)

func dispatch(id:StringName) -> void:
	launch.call_deferred("free",0,false,false,id)

func launch(mode: String, level: int, start: bool, replay: bool, activity:=&"", combat_difficulty:=-1) -> void:
	drop_world()
	world = WORLD.instantiate()
	world.launch_options = {"mode":mode,"path":profile,"level":level,"start":start,"replay":replay,"activity":activity,"touch_test":replay_touch_input and DisplayServer.get_name()=="headless"}
	if combat_difficulty>=0: world.launch_options["quick_difficulty"]=combat_difficulty
	world.mission_finished.connect(finish,CONNECT_DEFERRED)
	world.quick_finished.connect(finish_battle,CONNECT_DEFERRED)
	world.quick_restart.connect(quick_battle)
	world.menu_requested.connect(return_to_menu)
	world.roam_requested.connect(play.bind("free",0,false,false))
	add_child(world)
	menu.hide()

func drop_world() -> void:
	if not is_instance_valid(world): return
	world.flush_mobile_settings()
	world.audio.update_motor(0.,0.,false)
	if world.save_enabled and world.mounted(): world.fleet.save_state()
	remove_child(world)
	world.queue_free()
	world = null

func finish(level: int, replay: bool) -> void:
	if not is_instance_valid(world): return
	menu.results(level,replay,world.campaign.state)
	drop_world()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu.show()

func finish_battle(summary:Dictionary) -> void:
	if not is_instance_valid(world): return
	drop_world()
	menu.battle_results(summary)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu.show()

func return_to_menu() -> void:
	open_home.call_deferred()

func open_home() -> void:
	drop_world()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu.refresh("home")
	menu.show()

func new_game() -> void:
	var path := PROGRESS.new_profile(menu.config)
	if path.is_empty():
		menu.setup_error="Could not create a campaign profile."
		menu.show_page("new")
		return
	profile=path
	play("story",1,true,false)

func switch_profile(path: String) -> void:
	if not PROGRESS.select_profile(path):
		menu.setup_error="Could not select this save profile."
		menu.show_page("settings")
		return
	profile=path
	menu.refresh("settings")

func _notification(what:int) -> void:
	if what!=NOTIFICATION_WM_GO_BACK_REQUEST or not OS.has_feature("mobile"): return
	if is_instance_valid(world): world.request_action(&"settings")
	elif is_instance_valid(menu): menu.show_page("quit")

func quit() -> void:
	get_tree().quit()
