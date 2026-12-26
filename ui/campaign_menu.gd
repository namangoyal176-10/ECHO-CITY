extends CanvasLayer

const MEMORIES=preload("res://world/echo_memories.gd")
const BOARD=preload("res://campaign/dispatch_board.gd")
const QUICK=preload("res://world/quick_battle.gd")
const OPERATIVES=preload("res://characters/operatives.gd")
const TOUCH=preload("res://mobile/touch_pad.gd")
const MOBILE=preload("res://mobile/profile.gd")
const DIFFICULTY=preload("res://enemies/combat_difficulty.gd")
const CATALOG = preload("res://campaign/catalog.gd")
const PROGRESS = preload("res://campaign/progress.gd")
const ARMORY = preload("res://weapons/energy_armory.gd")
const PREVIEW = preload("res://ui/art_preview.gd")
const MODELS = preload("res://weapons/weapon_models.gd")
const MATTE = preload("res://assets/art6/menu_matte.webp")
const SAVE = preload("res://save/phase_one_save.gd")

var shell: Node
var config: ConfigFile
var progress
var frame: Control
var content: VBoxContainer
var focused_level := 1
var mode_choice:=0
var setup_error := ""

const MINT := Color("#6fe9d5")
const INK := Color("#09121e")
const MUTED := Color("#a6becd")
const TEXT := Color("#edf6ff")

func open(owner_shell: Node, page := "home") -> void:
	shell = owner_shell
	layer = 20
	read_profile()
	show_page(page)

func read_profile() -> void:
	config = SAVE.new().read(shell.profile)
	progress = PROGRESS.new()
	progress.load_from(config,shell.profile==SAVE.PATH)

func refresh(page: String) -> void:
	read_profile()
	show_page(page)

func begin(title: String, kicker: String, navigation := true) -> void:
	if is_instance_valid(frame):
		remove_child(frame)
		frame.queue_free()
	frame = Control.new()
	frame.theme = style()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := TextureRect.new()
	background.texture = MATTE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scrim := ColorRect.new()
	scrim.color = Color("#07121b83")
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := MarginContainer.new()
	frame.add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view:=get_viewport().get_visible_rect().size
	var safe:=Rect2(Vector2.ZERO,view)
	if OS.has_feature("mobile"):
		safe=TOUCH.safe_view(view,Vector2(DisplayServer.window_get_size()),Rect2(DisplayServer.get_display_safe_area()))
	outer.add_theme_constant_override("margin_left",30+roundi(safe.position.x))
	outer.add_theme_constant_override("margin_right",30+roundi(view.x-safe.end.x))
	outer.add_theme_constant_override("margin_top",30+roundi(safe.position.y))
	outer.add_theme_constant_override("margin_bottom",30+roundi(view.y-safe.end.y))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",30)
	outer.add_child(columns)
	if navigation:
		var rail := VBoxContainer.new()
		rail.custom_minimum_size.x = 280
		rail.add_theme_constant_override("separation",5)
		var rail_scroll:=ScrollContainer.new()
		rail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		rail_scroll.custom_minimum_size.x=296
		columns.add_child(rail_scroll)
		rail_scroll.add_child(rail)
		line(rail,"ECHO CITY",35,MINT)
		line(rail,"THE SILENT APOCALYPSE",15,MUTED)
		rail.add_child(HSeparator.new())
		for entry in [["home","Lobby"],["continue","Continue Game"],["new","New Game"],["missions","Missions"],["story","Story Campaign"],
			["levels","Level Selection"],["free","Free Roam"],["suit","Characters"],["inventory","Inventory"],["armory","Armory"],["rewards","Rewards"],
			["garage","Vehicle Garage"],["survival","Survival Mode"],["practice","Practice Mode"],["settings","Settings"],
			["credits","Credits"],["quit","Quit"]]:
			var key: String = entry[0]
			var button := action(rail,entry[1],show_page.bind(key))
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.disabled = key=="continue" and config.get_sections().is_empty()
		line(rail,"%s  /  %d XP" % [progress.rank(),progress.xp],14,MINT)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,26)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation",14)
	margin.add_child(content)
	line(content,kicker,16,MINT)
	line(content,title,43,TEXT)
	content.add_child(HSeparator.new())
	panel.modulate.a = .76
	create_tween().bind_node(panel).tween_property(panel,"modulate:a",1.,.19)

func show_page(page: String) -> void:
	match page:
		"missions": show_missions()
		"inventory": show_inventory()
		"rewards": show_rewards()
		"quick_armory": show_quick_armory()
		"continue":
			shell.play.call_deferred("story",next_playable(),false,false)
		"survival":
			begin("Survival Mode","ISOLATED TRAINING")
			line(content,"Clear five waves, resupply between rounds, and beat your best score.",22)
			action(content,"Start Survival",shell.play.bind("survival",0,false,false))
		"free":
			shell.play("free",0,false,false)
		"quit":
			begin("Quit ECHO CITY","SYSTEM")
			line(content,"Your autosaves will be available from Continue Game.")
			action(content,"Quit Game",shell.quit)
			action(content,"Cancel",show_page.bind("home"))
		"new":
			begin("Start a new campaign","SAVE PROFILES")
			line(content,"Create a separate campaign from The Awakening. Your current profile stays available in Settings.")
			action(content,"Create New Campaign",shell.new_game)
			action(content,"Cancel",show_page.bind("home"))
			if not setup_error.is_empty(): line(content,setup_error,19,Color("#ffd292"))
		"story":
			begin("Story Campaign","CHAPTER 01  /  THE BLACKOUT")
			line(content,"2087. NEXUS controls the city grid. Raven has one working radio, one contact and a city full of people the system has written off.",23)
			action(content,"Echo Archive",show_page.bind("memories"))
			if next_playable()>0: level_detail(next_playable())
			else: line(content,"Chapter opening complete. Track down equipment or return to earlier missions from Level Selection.")
		"levels":
			begin("Level Selection","CAMPAIGN ARCHIVE")
			for i in range(1, CATALOG.PLAYABLE+1): level_card(i)
			line(content,"Scheduled for future development",18,MUTED)
			line(content,"Five chapters · 50 planned levels",16,MUTED)
		"armory": show_armory()
		"garage": show_garage()
		"suit": show_suit()
		"practice":
			begin("Practice Mode","ISOLATED TRAINING")
			line(content,"Weapons Range and Robot Encounters use the enclosed Relay training grounds. Vehicle Practice opens the city roads. Survival has five waves and keeps a best score per difficulty. Training progress is isolated.")
			for mode in ["combat","enemy","vehicle","survival"]:
				action(content,{"combat":"Weapons Range","enemy":"Robot Encounters","vehicle":"Vehicle Practice","survival":"Survival · Five Waves"}[mode],shell.play.bind(mode,0,false,false))
		"memories":
			begin("Echo Archive","RECOVERED RECORDINGS")
			var roam:=SAVE.new().read(shell.profile.get_base_dir().path_join("roam-"+shell.profile.get_file()))
			var found:Dictionary=config.get_value("EchoMemory","Found",{}).duplicate()
			found.merge(roam.get_value("EchoMemory","Found",{}))
			for id in MEMORIES.SITES:
				var tape:Dictionary=MEMORIES.SITES[id]
				line(content,(tape.name if found.has(id) else "Unread trace")+"  /  "+tape.district,21,MINT)
				if found.has(id): line(content,tape.clue,18)
			if bool(roam.get_value("DistrictFieldwork","GlassDone",false)):
				line(content,"Mirror Authorization  /  Glassline",21,MINT)
				line(content,"The forensic transcript shows NEXUS replayed a human clearance key to suppress the evacuation order.",18)
			if bool(config.get_value("RelayClinic","RoofCache",false)) or bool(roam.get_value("RelayClinic","RoofCache",false)):
				line(content,"Roof Survey  /  Relay Night Clinic",21,MINT)
				line(content,"The roof recorder logged a deliberate relay cutoff before dawn. The clinic was still taking patients.",18)
		"settings": show_settings()
		"credits":
			begin("Credits","ECHO CITY")
			line(content,"ECHO CITY: The Silent Apocalypse · Godot 4.7 prototype",23)
			line(content,"Character and kit assets by Quaternius and the project's other credited artists. Vehicle meshes by Mint. Vegetation by Kenney. Sound effects and music include project-authored synthesis.")
			action(content,"Read Asset and License Notices",show_notices)
		_: show_lobby()

func nova_xp() -> int:
	return maxi(0,int(roam_profile().get_value("Campaign","NovaXP",0)))

func operative_preview(operative:StringName) -> void:
	var exhibit:=PREVIEW.new()
	content.add_child(exhibit)
	var model:PackedScene=OPERATIVES.model(config,operative)
	var center:=Vector3(0.,.84 if operative==OPERATIVES.NOVA else .92,0.)
	var finish:Vector3i=PREVIEW.FINISH.selection(config,progress.completed)
	var instance:=model.instantiate()
	if operative==OPERATIVES.NOVA and bool(config.get_value("Operatives","ScoutOutfit",false)) and OPERATIVES.nova_level(nova_xp())>=2:
		OPERATIVES.apply_scout_finish(instance)
	exhibit.present(instance,1.,center,finish,true)

func show_lobby() -> void:
	begin("Field Operations","ECHO CITY  /  2087")
	var battle:=action(content,"Quick Battle",shell.quick_battle.bind(false))
	battle.custom_minimum_size.y=62.
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		battle.add_theme_color_override(state,Color("#081a25"))
	battle.add_theme_font_size_override("font_size",26)
	battle.add_theme_stylebox_override("normal",surface(Color("#8af0db"),Color("#acffe8"),1))
	battle.add_theme_stylebox_override("hover",surface(Color("#b0ffe8"),Color("#d8fff6"),2))
	line(content,"Meridian Market · Break the patrol and extract a technician.",17,MUTED)
	var field=battle_progress()
	if field.collected.has(QUICK.KEY):
		action(content,"Elite Quick Battle · Titan",shell.quick_battle.bind(true))
		action(content,"Quick Battle Loadout",show_page.bind("quick_armory"))
	var modes:=OptionButton.new()
	for name in ["Story Campaign","Free Roam","Survival","Combat Training","Vehicle Practice"]: modes.add_item(name)
	modes.selected=mode_choice
	modes.item_selected.connect(func(index): mode_choice=index)
	content.add_child(modes)
	action(content,"Start Game",start_selected_mode)
	action(content,"View Missions",show_page.bind("missions"))

	var callsign:=LineEdit.new()
	callsign.max_length=20
	callsign.placeholder_text="Raven"
	callsign.text=str(config.get_value("Player","Callsign","Raven"))
	callsign.text_submitted.connect(func(value): write_option("Player","Callsign",value.strip_edges().left(20)))
	callsign.focus_exited.connect(func(): write_option("Player","Callsign",callsign.text.strip_edges().left(20)))
	content.add_child(callsign)
	line(content,"%s   ·   Level %d" % [progress.rank(),progress.player_level()],21,MINT)
	var xp:=ProgressBar.new()
	xp.max_value=200.
	xp.value=progress.xp%200
	xp.show_percentage=false
	xp.custom_minimum_size.y=10.
	content.add_child(xp)
	line(content,"%d / %d XP to next level   ·   %d salvage" % [progress.xp%200,200,progress.salvage],16,MUTED)
	var active:=OPERATIVES.selected(config,progress.completed)
	operative_preview(active)
	line(content,"%s  /  %s   ·   %s" % [OPERATIVES.title(active).to_upper(),
		"Optical cloak" if active==OPERATIVES.NOVA else "Echo Pulse",
		ARMORY.NAMES[clampi(int(config.get_value("Progress","EquippedWeapon",0)),0,2)]],16,MINT)
	action(content,"Choose Operative",show_page.bind("suit"))

func start_selected_mode() -> void:
	match mode_choice:
		0:
			if next_playable()>0: shell.play("story",next_playable(),false,false)
			else: show_page("levels")
		1: shell.dispatch(&"relay_patrol")
		2: shell.play("survival",0,false,false)
		3: shell.play("enemy",0,false,false)
		4: shell.play("vehicle",0,false,false)

func roam_profile() -> ConfigFile:
	return SAVE.new().read(shell.profile.get_base_dir().path_join("roam-"+shell.profile.get_file()))

func battle_progress():
	var state:=PROGRESS.new()
	state.load_from(roam_profile())
	return state

func show_quick_armory() -> void:
	begin("Quick Battle Loadout","MERIDIAN MARKET")
	var state=battle_progress()
	line(content,"%d field salvage  /  %d field XP" % [state.salvage,state.xp],23,MINT)
	var available:bool=state.collected.has(QUICK.KEY)
	if not available: line(content,"Clear Quick Battle to unlock field calibration.",18)
	for slot in ARMORY.NAMES.size():
		var equipped:=int(state.data.get_value("QuickBattle","Loadout",0))==slot
		var calibrated:bool=(state.calibrated_weapons & (1<<slot))!=0
		var damage:=ARMORY.damage(slot,progress.completed>=9,state.calibrated_weapons | progress.calibrated_weapons)
		line(content,"%s  /  %d damage" % [ARMORY.NAMES[slot],damage],19)
		action(content,"Equipped" if equipped else "Equip "+ARMORY.NAMES[slot],select_battle_weapon.bind(slot)).disabled=equipped
		action(content,"Calibrated" if calibrated else "Calibrate · 3 field salvage",buy_field_calibration.bind(slot)).disabled=not available or calibrated or state.salvage<3
	action(content,"Quick Battle",shell.quick_battle.bind(false))

func select_battle_weapon(slot:int) -> void:
	var state=battle_progress()
	state.data.set_value("QuickBattle","Loadout",slot)
	if SAVE.new().write(state.data,shell.profile.get_base_dir().path_join("roam-"+shell.profile.get_file()))==OK: show_quick_armory()

func buy_field_calibration(slot:int) -> void:
	var state=battle_progress()
	if not state.collected.has(QUICK.KEY) or not state.calibrate_weapon(slot,false): return
	if SAVE.new().write(state.data,shell.profile.get_base_dir().path_join("roam-"+shell.profile.get_file()))==OK: show_quick_armory()

func battle_results(summary:Dictionary) -> void:
	read_profile()
	var succeeded:bool=not summary.failed
	begin("Technician Extracted" if succeeded else "Run Ended","QUICK BATTLE  /  MERIDIAN MARKET",false)
	line(content,"%d machines disabled   ·   %d:%02d" % [summary.defeated,floori(summary.elapsed/60.),floori(summary.elapsed)%60],22,MINT)
	if succeeded:
		line(content,"+%d field XP   ·   +%d salvage" % [summary.xp,summary.salvage],26,MINT)
		if summary.first and not summary.elite: line(content,"Unlocked · Elite Quick Battle and field weapon calibration",19)
		elif not summary.first: line(content,"Replay complete. Your first-clear reward is already recorded.",17,MUTED)
		action(content,"Quick Battle Loadout",show_page.bind("quick_armory"))
		if not summary.elite: action(content,"Start Elite Quick Battle",shell.quick_battle.bind(true))
	action(content,"Play Again" if succeeded else "Retry Quick Battle",shell.quick_battle.bind(summary.elite))
	action(content,"Return to Lobby",show_page.bind("home"))

func show_missions() -> void:
	begin("Mission Dispatch","STORY  /  CONTRACTS  /  TRAINING")
	action(content,"Quick Battle · Meridian Market",shell.quick_battle.bind(false))
	var active:=next_playable()
	if active>0: level_detail(active)
	action(content,"All Story Missions",show_page.bind("levels"))
	line(content,"Free Roam contracts",25,MINT)
	var roaming:=roam_profile()
	for job in BOARD.JOBS:
		content.add_child(HSeparator.new())
		var state:="Complete" if BOARD.complete(roaming,job) else "Available"
		line(content,job.title+"  /  "+state,21,MINT)
		line(content,job.district+"  ·  "+job.difficulty,16,MUTED)
		line(content,job.detail,17)
		line(content,job.reward,16,MINT)
		action(content,"Track in Free Roam",shell.dispatch.bind(job.id))
	line(content,"Survival Challenge",23,MINT)
	line(content,"Defend the Relay range through five waves. Resupply between waves and beat your best score.",18)
	action(content,"Start Survival",shell.play.bind("survival",0,false,false))

func show_inventory() -> void:
	begin("Inventory","CAMPAIGN EQUIPMENT")
	line(content,"Salvage   %d" % progress.salvage,24,MINT)
	line(content,"Suit integrity   %d" % progress.maximum_integrity(),20)
	var trace_count:int=int(config.get_value("SignalTrace","FieldCells",0))
	line(content,"Field cells   %d" % trace_count,20)
	line(content,"Field cells restore suit integrity and one Pulse charge. Pick them up at marked field caches.",17,MUTED)
	action(content,"Inspect Weapons",show_page.bind("armory"))
	action(content,"Inspect Raven",show_page.bind("suit"))
	line(content,"Free Roam salvage   %d" % int(roam_profile().get_value("Campaign","Salvage",0)),20)

func show_rewards() -> void:
	begin("Progression","RANK  /  REWARDS  /  UPGRADES")
	line(content,"%s  ·  Level %d  ·  %d XP" % [progress.rank(),progress.player_level(),progress.xp],24,MINT)
	line(content,"Next level at %d XP   ·   %d salvage available" % [progress.player_level()*200,progress.salvage],18)
	line(content,"Free Roam XP   %d" % int(roam_profile().get_value("Campaign","XP",0)),20)
	line(content,"Raven · Echo Pulse level %d" % (progress.pulse_tier+1),21,MINT)
	if progress.pulse_tier<2:
		var buy:=action(content,"Extend Pulse disruption · %d salvage" % progress.pulse_upgrade_cost(),buy_pulse)
		buy.disabled=progress.salvage<progress.pulse_upgrade_cost() or progress.completed<2
		if progress.completed<2: line(content,"Complete Dead Channel to unlock the first Pulse upgrade.",16,MUTED)
	action(content,"Armor and Suit Upgrades",show_page.bind("suit"))
	action(content,"Weapon Upgrades",show_page.bind("armory"))

func buy_pulse() -> void:
	if progress.upgrade_pulse(): write_then_refresh("rewards")

func next_playable() -> int:
	return progress.completed+1 if progress.completed<CATALOG.PLAYABLE else 0

func level_card(id: int) -> void:
	var entry := CATALOG.level(id)
	var status := "Completed · Replay" if id<=progress.completed else ("Unlocked" if progress.available(id) else "Locked")
	var card := PanelContainer.new()
	content.add_child(card)
	var body := VBoxContainer.new()
	card.add_child(body)
	var name_button := action(body,"%02d   %s" % [id,entry.name],select_level.bind(id))
	line(body,"  "+status,16,MINT if progress.available(id) else MUTED)
	name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	line(body,"  %s · %d XP · %s" % [entry.difficulty,entry.xp,entry.reward],16,MUTED)

func select_level(id: int) -> void:
	focused_level = id
	begin(str(CATALOG.level(focused_level).name),"LEVEL %02d  /  THE BLACKOUT" % focused_level)
	level_detail(focused_level)
	action(content,"Back to Level Selection",show_page.bind("levels"))

func level_detail(id: int) -> void:
	var entry := CATALOG.level(id)
	line(content,entry.brief,22)
	if progress.available(id): line(content,entry.comms,17,MINT)
	for item: String in entry.objectives: line(content,"• "+item,18)
	line(content,"%s   /   %d XP   /   %s" % [entry.difficulty,entry.xp,entry.reward],17,MINT)
	if progress.available(id):
		var replay: bool = id<=progress.completed
		action(content,"Replay Mission" if replay else "Start Mission",shell.play.bind("story",id,true,replay))
	else: line(content,"Locked · complete the previous level",18,MUTED)

func preview(model: Node3D, size: float, center: Vector3, suit := Vector3i(-1,0,0)) -> void:
	var exhibit := PREVIEW.new()
	content.add_child(exhibit)
	exhibit.present(model,size,center,suit)

func show_suit() -> void:
	var active:=OPERATIVES.selected(config,progress.completed)
	begin("Operatives","FIELD OPERATIONS  /  WARDROBE")
	var roster:=HBoxContainer.new()
	content.add_child(roster)
	action(roster,"Raven · Assault",select_operative.bind(0)).disabled=active==OPERATIVES.RAVEN
	action(roster,"Nova · Scout",select_operative.bind(1)).disabled=active==OPERATIVES.NOVA or progress.completed<OPERATIVES.NOVA_UNLOCK
	if progress.completed<OPERATIVES.NOVA_UNLOCK: line(content,"Complete Operation Blackout to unlock Nova.",17,MUTED)
	operative_preview(active)
	if active==OPERATIVES.NOVA:
		var xp:=nova_xp()
		var level:=OPERATIVES.nova_level(xp)
		line(content,"Nova  /  Level %d  ·  %d XP" % [level,xp],22,MINT)
		line(content,"Sprint %.2f m/s · Optical cloak %.2fs · Recharges in %ds" % [6.65*OPERATIVES.NOVA_SPEED,OPERATIVES.cloak_duration(xp),int(OPERATIVES.CLOAK_COOLDOWN)],18)
		line(content,"Earn Nova XP through first-time Free Roam rewards. Cloak upgrades at 60 and 120 XP.",17,MUTED)
		line(content,"Available in Free Roam, Survival and Practice. Raven leads story missions.",17,MUTED)
		var expedition:bool=bool(config.get_value("Operatives","ScoutOutfit",false))
		action(content,"Switch to Field Uniform" if expedition else "Equip Night Survey Uniform",scout_finish.bind(not expedition)).disabled=level<2
		if level<2: line(content,"Night Survey unlocks at Nova Level 2.",16,MUTED)
	else:
		line(content,"Raven  /  Level %d  ·  %d XP" % [progress.player_level(),progress.xp],22,MINT)
		line(content,"Sprint 6.65 m/s · %d integrity · Echo Pulse level %d" % [progress.maximum_integrity(),progress.pulse_tier+1],18)
		var legacy:bool=bool(config.get_value("Operatives","LegacyRaven",false))
		action(content,"Equip Mk II Armor and Helmet" if legacy else "Equip Heritage Armor and Helmet",raven_armor.bind(not legacy))
		cosmetics("Outfit",PREVIEW.FINISH.OUTFITS)
		cosmetics("Visor",PREVIEW.FINISH.VISORS)
		cosmetics("Helmet optics",PREVIEW.FINISH.HELMETS,"Helmet")
		action(content,"Upgrade Echo Pulse",show_page.bind("rewards"))
	action(content,"Weapon Appearances",show_page.bind("armory"))

func select_operative(index:int) -> void:
	if index==1 and progress.completed<OPERATIVES.NOVA_UNLOCK: return
	config.set_value("Operatives","Selected","nova" if index==1 else "raven")
	write_then_refresh("suit")

func raven_armor(legacy:bool) -> void:
	config.set_value("Operatives","LegacyRaven",legacy)
	write_then_refresh("suit")

func scout_finish(active:bool) -> void:
	config.set_value("Operatives","ScoutOutfit",active)
	write_then_refresh("suit")

func cosmetics(label:String,options:Array,setting:="") -> void:
	line(content,label,18)
	var key:=label if setting.is_empty() else setting
	var picker := OptionButton.new()
	for item: Array in options:
		var locked: bool = progress.completed<int(item[2])
		picker.add_item("%s · Level %d" % [item[0],item[2]] if locked else str(item[0]))
		picker.set_item_disabled(picker.item_count-1,locked)
	picker.select(PREVIEW.FINISH.allowed(options,int(config.get_value("Appearance",key,0)),progress.completed))
	picker.item_selected.connect(func(index: int):
		config.set_value("Appearance",key,index)
		write_then_refresh("suit")
	)
	content.add_child(picker)

var viewed_weapon := 0
var viewed_vehicle := 0

func show_armory() -> void:
	begin("Armory","WEAPON AND SUIT LOADOUT")
	preview(MODELS.create(viewed_weapon,MODELS.finish(config,progress.completed)),2.4,Vector3(0,.05,-.38))
	var paint:=OptionButton.new()
	for entry:Array in MODELS.FINISHES:
		paint.add_item(entry[0] if progress.completed>=entry[2] else "%s · Clear Level %d" % [entry[0],entry[2]])
		paint.set_item_disabled(paint.item_count-1,progress.completed<entry[2])
	paint.selected=MODELS.finish(config,progress.completed)
	paint.item_selected.connect(weapon_finish)
	content.add_child(paint)
	action(content,"Preview · "+ARMORY.NAMES[viewed_weapon],cycle_weapon)
	action(content,"Suit Customization",show_page.bind("suit"))
	var owned: bool = progress.completed>=3 or int(config.get_value("Progress","Blackout",0))>=1
	for i in range(ARMORY.NAMES.size()):
		var equipped: bool = int(config.get_value("Progress","EquippedWeapon",0))==i
		line(content,"%s  ·  %d damage  ·  %d m range" % [ARMORY.NAMES[i],ARMORY.damage(i,progress.completed>=9,progress.calibrated_weapons),ARMORY.RANGE[i]],20)
		action(content,"Equipped" if equipped and owned else ("Equip "+ARMORY.NAMES[i] if owned else "Unlocked during Operation Blackout"),pick_weapon.bind(i)).disabled = not owned or equipped
		if owned:
			var calibrated:bool=(progress.calibrated_weapons & (1 << i))!=0
			action(content,"Calibrated · +8% damage" if calibrated else "Calibrate · 3 salvage",buy_calibration.bind(i)).disabled=calibrated or progress.salvage<3
	if progress.completed>=9: line(content,"Glassline capacitors · +15% weapon damage",18,MINT)
	line(content,"Suit integrity %d · %d salvage available" % [progress.maximum_integrity(),progress.salvage],20,MINT)
	action(content,"Reinforce Suit  /  4 Salvage",upgrade_suit).disabled = progress.suit_tier>=2 or progress.salvage<4

func weapon_finish(index:int) -> void:
	config.set_value("Appearance","WeaponFinish",index)
	write_then_refresh("armory")

func buy_calibration(slot:int) -> void:
	if progress.calibrate_weapon(slot): write_then_refresh("armory")

func cycle_weapon() -> void:
	viewed_weapon = (viewed_weapon+1)%ARMORY.NAMES.size()
	show_armory()

func pick_weapon(slot: int) -> void:
	config.set_value("Progress","EquippedWeapon",slot)
	write_then_refresh("armory")

func upgrade_suit() -> void:
	if progress.upgrade(): write_then_refresh("armory")

func show_garage() -> void:
	begin("Vehicle Garage","MOTOR POOL")
	var vehicle_scene: PackedScene = preload("res://assets/vehicles/kestrel_rig.glb") if viewed_vehicle==0 else preload("res://assets/vehicles/bastion_rig.glb")
	preview(vehicle_scene.instantiate(),.74 if viewed_vehicle==0 else .48,Vector3(0,.69,0))
	action(content,"Preview · "+("Kestrel Motorcycle" if viewed_vehicle==0 else "Bastion Armored SUV"),cycle_vehicle)
	var raw: Variant = config.get_value("Vehicles","Fleet",{})
	var records: Dictionary = raw if raw is Dictionary else {}
	for id: StringName in [&"bike",&"suv"]:
		var title := "Kestrel Motorcycle" if id==&"bike" else "Bastion Armored SUV"
		var record: Dictionary = records.get(id,{})
		line(content,title,23)
		if progress.vehicle_available(id):
			line(content,"Unlocked · chassis %d%% · charge %d%%" % [roundi(record.get("condition",100.)),roundi(record.get("energy",100.))],18,MUTED)
		else:
			line(content,"Locked until level %d" % (3 if id==&"bike" else 4),18,MUTED)
	action(content,"Remove Signal Blue Finish" if progress.equipped_finish else "Equip Signal Blue Finish",toggle_finish).disabled = not progress.finish
	if progress.completed>=10: action(content,"Remove Guardian Amber" if progress.equipped_amber else "Equip Guardian Amber",toggle_amber)
	line(content,"Relief run · Collect cargo at Bastion Freightworks and bring it to Glassline in the same vehicle to earn salvage, repairs and fleet livery.",18,MUTED)
	action(content,"Drive Both in Vehicle Practice",shell.play.bind("vehicle",0,false,false))

func cycle_vehicle() -> void:
	viewed_vehicle = 1-viewed_vehicle
	show_garage()

func toggle_finish() -> void:
	progress.equipped_finish = not progress.equipped_finish
	if progress.equipped_finish: progress.equipped_amber=false
	progress.store()
	write_then_refresh("garage")

func toggle_amber() -> void:
	progress.equipped_amber=not progress.equipped_amber
	if progress.equipped_amber: progress.equipped_finish=false
	progress.store()
	write_then_refresh("garage")

func show_settings() -> void:
	begin("Settings","DISPLAY, SOUND AND SAVES")
	for name in ["Music","Ambience","Effects","Sensitivity"]:
		line(content,name,17)
		var slider := HSlider.new()
		slider.min_value = .25 if name=="Sensitivity" else 0.
		slider.max_value = 2.25 if name=="Sensitivity" else 1.
		slider.step = .05
		var group := "Player" if name=="Sensitivity" else "Audio"
		slider.value = float(config.get_value(group,name,1. if name=="Sensitivity" else .65))
		slider.value_changed.connect(func(value: float): write_option(group,name,value))
		content.add_child(slider)
	var quality := OptionButton.new()
	for option in ["Low","Balanced","High"]: quality.add_item(option)
	quality.select(clampi(int(config.get_value("Player","Quality",1)),0,2))
	quality.item_selected.connect(func(index: int):
		for key in MOBILE.VIDEO:
			if config.has_section_key("Mobile",key): config.erase_section_key("Mobile",key)
		write_option("Player","Quality",index)
		if OS.has_feature("mobile"): refresh("settings"))
	content.add_child(quality)
	if OS.has_feature("mobile"):
		var values:Dictionary={&"Quality":quality.selected}
		MOBILE.read_into(config,values)
		for group:Dictionary in [MOBILE.CONTROL,MOBILE.VIDEO]:
			for key in group:
				var rule:Array=group[key]
				line(content,rule[4],17)
				var slider:=HSlider.new()
				slider.custom_minimum_size.y=40.
				slider.min_value=rule[0]
				slider.max_value=rule[1]
				slider.step=rule[2]
				slider.value=values[key]
				slider.value_changed.connect(func(value): write_option("Mobile",key,value))
				content.add_child(slider)
	line(content,"Combat difficulty",19,MINT)
	var challenge := OptionButton.new()
	for option in DIFFICULTY.NAMES: challenge.add_item(option)
	challenge.select(DIFFICULTY.selection(config))
	challenge.item_selected.connect(func(index: int): write_option("Player","Difficulty",index))
	content.add_child(challenge)
	line(content,"Campaign profile",19,MINT)
	var profiles := OptionButton.new()
	var paths := PROGRESS.profile_paths()
	for path in paths:
		profiles.add_item(str(SAVE.new().read(path).get_value("Profile","Name","Original progress")))
	profiles.select(paths.find(shell.profile))
	profiles.item_selected.connect(func(index: int): shell.switch_profile(paths[index]))
	content.add_child(profiles)
	if not setup_error.is_empty(): line(content,setup_error,18,Color("#ffd292"))

func write_option(group: String, key: String, value: Variant) -> void:
	config.set_value(group,key,value)
	if SAVE.new().write(config,shell.profile)!=OK:
		line(content,"Could not save settings.",18,Color("#ffd292"))

func write_then_refresh(page: String) -> void:
	setup_error = "" if SAVE.new().write(config,shell.profile)==OK else "Could not write to the selected save profile."
	refresh(page)
	if not setup_error.is_empty(): line(content,setup_error,18,Color("#ffd292"))

func show_notices() -> void:
	begin("Asset Notices","CREDITS AND LICENSES")
	line(content,FileAccess.get_file_as_string("res://assets/Prototype-LICENSE.txt"),16)
	action(content,"Back to Credits",show_page.bind("credits"))

func results(id: int, replay: bool, state) -> void:
	var entry := CATALOG.level(id)
	begin("Chapter One Complete" if id==10 else str(entry.name),"THE BLACKOUT  /  GUARDIAN SIGNAL RECOVERED" if id==10 else "MISSION COMPLETE  /  LEVEL %02d" % id,false)
	for item: String in entry.objectives: line(content,"✓  "+item,21)
	line(content,entry.discovery,20,MUTED)
	var ledger:=PanelContainer.new()
	content.add_child(ledger)
	var rewards:=VBoxContainer.new()
	ledger.add_child(rewards)
	line(rewards,"Replay complete" if replay else "+%d XP   ·   %s" % [entry.xp,entry.reward],22,MINT)
	line(rewards,"%s  /  %d total XP" % [state.rank(),state.xp],20,MUTED)
	var next: int = id+1 if id<CATALOG.PLAYABLE and state.available(id+1) else 0
	line(content,"Next unlocked · "+str(CATALOG.level(next).name) if next>0 else "End of the playable campaign. Explore the city in Free Roam.",20)
	action(content,"Continue",shell.play.bind("story" if next>0 else "free",next,true,next>0 and state.completed>=next))
	if id==1:
		action(content,"Try the Relay Road Patrol",shell.dispatch.bind(&"relay_patrol"))
		action(content,"Practice Aim and Reload",shell.play.bind("combat",0,false,false))
	action(content,"Replay",shell.play.bind("story",id,true,true))
	action(content,"Return to Menu",shell.return_to_menu)

func line(parent: Container, value: String, size := 20, tint := TEXT) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)

func action(parent: Container, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 38
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func style() -> Theme:
	var theme_new := Theme.new()
	theme_new.default_font_size = 19
	theme_new.set_stylebox("panel","PanelContainer",surface(Color("#0b1825de"),Color("#395d6c"),1))
	theme_new.set_stylebox("normal","Button",surface(Color("#152837"),Color("#365264"),1))
	theme_new.set_stylebox("hover","Button",surface(Color("#234754"),MINT,1))
	theme_new.set_stylebox("pressed","Button",surface(Color("#234754"),MINT,2))
	theme_new.set_stylebox("focus","Button",surface(Color.TRANSPARENT,MINT,2))
	theme_new.set_stylebox("disabled","Button",surface(INK,Color("#293b49"),1))
	return theme_new

func surface(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(6)
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box
