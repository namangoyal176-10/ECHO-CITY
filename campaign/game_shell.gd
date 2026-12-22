extends Node

const WORLD = preload("res://exchange.tscn")
const MENU = preload("res://ui/campaign_menu.gd")
const PROGRESS = preload("res://campaign/progress.gd")
const SAVE = preload("res://save/phase_one_save.gd")

var world: Node
var menu
var profile := SAVE.PATH

func _ready() -> void:
	if OS.has_feature("mobile"): Engine.max_fps=30
	var args:=OS.get_cmdline_user_args()
	var practice_modes:={"--enemy-practice":"enemy","--practice":"combat","--vehicle-practice":"vehicle","--survival":"survival"}
	var training: String=practice_modes.get(args[0],"") if args.size()==1 else ""
	if not args.is_empty() and training.is_empty():
		world = WORLD.instantiate()
		add_child(world)
		return
	profile = PROGRESS.active_profile()
	menu = MENU.new()
	add_child(menu)
	menu.open(self)
	if not training.is_empty(): play(training,0,true,false)

func play(mode: String, level: int, start: bool, replay: bool) -> void:
	launch.call_deferred(mode,level,start,replay)

func launch(mode: String, level: int, start: bool, replay: bool) -> void:
	drop_world()
	world = WORLD.instantiate()
	world.launch_options = {"mode":mode,"path":profile,"level":level,"start":start,"replay":replay}
	world.mission_finished.connect(finish,CONNECT_DEFERRED)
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
