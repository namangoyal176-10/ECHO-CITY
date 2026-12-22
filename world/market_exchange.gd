extends Node3D

const DRESSING=preload("res://world/showcase_dressing.gd")

const ROBOT=preload("res://enemies/watcher.gd")
const TRADER=preload("res://assets/marine.glb")
const TRADER_AT:=Vector3(14.25,.65,37.94)
const CONSOLE:=Vector3(18.02,.65,38.46)
const REPEATER:=Vector3(-8.65,.65,36.67)
const REGISTER:=Vector3(12.31,.65,54.03)
const EQUIPMENT:=Vector3(16.85,.65,55.50)
const SHOP:=Rect2(11.,34.92,8.25,4.60)
const YARD:=Rect2(11.2,52.5,10.6,5.8)
const POUCH_COST:=2
const GOLD:=Color("#ffda96")

var city:Node3D
var market:Node3D
var sentry:Node3D
var cache:Node3D
var announced:=false

func install(section:Node3D) -> void:
	market=section
	city=market.city
	build_exchange()
	build_stockyard()
	if city.free_roam and DisplayServer.get_name()!="headless":
		var attendant:=TRADER.instantiate()
		attendant.position=Vector3(14.25,.02,38.78)
		attendant.rotation.y=PI
		attendant.scale=Vector3.ONE*.92
		add_child(attendant)
		var animation:=attendant.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
		if animation.has_animation("idle"): animation.play("idle",.15)

func build_exchange() -> void:
	var shop:=Node3D.new()
	shop.name="CopperlineEquipmentExchange"
	add_child(shop)
	market.deck(SHOP,"pave",.035)
	# This aisle carries the existing north-south route to the Dispatch Depot.
	for z in [34.96,39.49]:
		market.wall_z(z,11.0,14.93,3.16,"plaster")
		market.wall_z(z,17.21,19.25,3.16,"plaster")
		market.block(Vector3(16.07,2.94,z),Vector3(2.30,.45,.38),"steel")
		market.portal_frame(Vector3(16.07,.035,z),0.,2.30)
	for x in [11.0,19.25]:
		market.wall_x(x,34.96,36.,3.16,"plaster")
		market.wall_x(x,37.86,39.49,3.16,"plaster")
		market.block(Vector3(x,2.94,36.93),Vector3(.37,.45,1.86),"steel")
		market.portal_frame(Vector3(x,.035,36.93),-PI*.5,1.94)
	market.block(Vector3(15.13,3.14,37.23),Vector3(8.6,.23,4.72),"conduit")
	market.prop("WallAstra_Straight_Window",Vector3(12.98,1.68,34.73),Vector3(3.75,2.30,.25),PI,shop)
	market.prop("WallAstra_Straight_Window",Vector3(18.25,1.68,34.73),Vector3(1.88,2.30,.25),PI,shop)
	market.prop("Platform_DarkPlates",Vector3(10.52,2.67,36.96),Vector3(1.20,.16,2.93),0.,shop)
	market.prop("WallBand_Straight_Broken",Vector3(15.1,3.65,34.99),Vector3(7.70,1.12,.23),PI,shop)
	market.prop("Prop_Vent_Big",Vector3(17.01,3.63,37.55),Vector3(1.6,.76,1.25),.41,shop)
	market.sign_at("COPPERLINE  /  EQUIPMENT EXCHANGE",Vector3(15.10,2.73,34.65),PI,GOLD,shop)
	market.sign_at("TRADE COUNTER",Vector3(10.79,2.58,36.93),-PI*.5,GOLD,shop)
	market.sign_at("EAST EXIT",Vector3(19.02,2.58,36.93),-PI*.5,GOLD,shop)
	market.prop("Prop_Computer",CONSOLE+Vector3(0,.27,.49),Vector3(.66,1.12,.47),PI,shop)
	market.prop("Prop_Locker",Vector3(18.36,1.04,38.94),Vector3(.68,2.08,.47),PI,shop)
	market.prop("Prop_Crate_Tarp",Vector3(12.16,.29,38.83),Vector3(.88,.55,.74),-.12,shop)
	market.block(Vector3(14.16,.53,38.21),Vector3(1.58,1.06,.38),"steel")
	market.block(Vector3(18.01,.44,38.94),Vector3(.84,.88,.42),"conduit")
	for n in 5:
		market.stripe(Rect2(10.0+n*.18,36.45,.10,1.0),"amber")
	if DisplayServer.get_name()!="headless":
		DRESSING.pool(shop,Vector3(14.44,2.94,36.75),GOLD,1.26,5.1)
		DRESSING.pool(shop,Vector3(18.2,2.93,36.97),Color("#99b4ff"),.91,4.2)

func build_stockyard() -> void:
	market.prop("Prop_Rail_4",Vector3(15.77,.57,56.75),Vector3(4.05,1.12,.17))
	market.block(Vector3(15.77,.53,56.75),Vector3(4.05,1.06,.16),"steel")
	market.prop("Door_Frame_A",Vector3(13.21,1.44,54.53),Vector3(2.48,2.81,.23),-PI*.5)
	market.prop("Prop_Computer",REGISTER+Vector3(-.27,.14,.32),Vector3(.47,1.05,.41),-.95)
	market.prop("containers_C",Vector3(17.85,.74,53.68),Vector3(2.40,1.42,.91),.03)
	market.block(Vector3(17.85,.70,53.68),Vector3(2.32,1.4,.88),"conduit")
	cache=market.prop("Prop_Chest",EQUIPMENT-Vector3.UP*.33,Vector3(.79,.64,.57),.14)
	cache.visible=not state("Stock")

func state(key:String) -> bool:
	return bool(city.config.get_value("Copperline",key,false))

func near(at:Vector3,target:Vector3,reach:=1.2) -> bool:
	return at.distance_to(target)<reach and city.guard.clear_line(at,target)

func prompt(at:Vector3) -> String:
	if not city.free_roam: return ""
	if near(at,TRADER_AT): return "Talk to the equipment trader"
	if near(at,CONSOLE):
		return "Buy reserve pouch · %d salvage" % POUCH_COST if not state("Pouch") else "Refill your expanded reserve"
	if not state("Repeater") and near(at,REPEATER): return "Recover abandoned repeater supplies"
	if not state("Stock"):
		if near(at,REGISTER): return "Read stockyard security log"
		if state("Register") and near(at,EQUIPMENT): return "Claim guarded equipment" if state("Clear") else "Check the security lock"
	return ""

func use(at:Vector3) -> bool:
	var text:=prompt(at)
	if text.is_empty(): return false
	if near(at,TRADER_AT):
		city.hud.flash("TRADER / The repeater still has stock. Salvage from there and the yard will buy a reserve pouch.")
	elif near(at,CONSOLE):
		if not state("Pouch"):
			if city.campaign.state.salvage<POUCH_COST:
				city.hud.flash("Pouch requires %d salvage · you have %d" % [POUCH_COST,city.campaign.state.salvage])
				return true
			city.campaign.state.salvage-=POUCH_COST
			city.armory.reserve_pouch=true
			save("Pouch")
			city.hud.flash("Reserve pouch installed · +8 ECHO-X1, +5 INFERNO, +3 THUNDER")
		else: city.hud.flash("Reserve ammunition refilled")
		city.armory.refill()
	elif near(at,REPEATER):
		reward("Repeater",&"copperline_repeater","Repeater stock recovered")
	elif near(at,REGISTER):
		save("Register")
		city.hud.flash("YARD LOG / The Sentinel has the gear lock. Disrupt it first, then finish the chassis.")
	elif state("Clear"):
		cache.hide()
		reward("Stock",&"copperline_stock","Guarded equipment recovered")
	else: city.hud.flash("Defeat the stockyard Sentinel to release the case")
	return true

func save(key:String) -> void:
	city.config.set_value("Copperline",key,true)
	city.campaign.persist()

func reward(key:String,id:StringName,message:String) -> void:
	var paid:bool=city.campaign.state.collect(id)
	save(key)
	city.audio.play_at(&"reward",city.runner.global_position)
	city.hud.flash(message+(" · +20 XP · +1 salvage" if paid else ""))

func tick(dt:float) -> void:
	if not city.free_roam or not state("Register") or state("Clear"): return
	if city.runner.position.distance_squared_to(EQUIPMENT)>23.*23.:
		if is_instance_valid(sentry):
			sentry.process_mode=Node.PROCESS_MODE_DISABLED
			sentry.queue_free()
			sentry=null
		return
	if not is_instance_valid(sentry):
		sentry=ROBOT.new()
		sentry.ground=true
		sentry.position=Vector3(17.4,.035,54.95)
		sentry.rotation.y=PI*.5
		sentry.pursuit_limits=YARD
		sentry.route=PackedVector3Array([sentry.position,Vector3(14.3,.035,54.8)])
		add_child(sentry)
		city.bind_robot(sentry)
		sentry.destroyed.connect(func():
			save("Clear")
			city.hud.flash("Stockyard Sentinel offline · claim the guarded case"))
	sentry.step(dt,city.combat_point(),.78 if city.runner.crouching else 0.)
