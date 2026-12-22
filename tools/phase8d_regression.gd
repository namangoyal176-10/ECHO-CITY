extends SceneTree

const WORLD=preload("res://exchange.tscn")
const SAVE=preload("res://save/phase_one_save.gd")
const FIELDWORK=preload("res://world/district_fieldwork.gd")
const TITAN=preload("res://enemies/titan.gd")
const MARKET=preload("res://world/market_exchange.gd")
var city:Node3D
var failures:=0
var path:=OS.get_temp_dir().path_join("echo8d-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	run.call_deferred()

func expect(ok:bool, details:String) -> void:
	if ok: return
	failures+=1
	push_error(details)

func ticks(count:int) -> void:
	for frame in count: await physics_frame

func open() -> void:
	if is_instance_valid(city):
		city.queue_free()
		await process_frame
	city=WORLD.instantiate()
	city.launch_options={"mode":"free","path":path}
	root.add_child(city)
	city.runner.automated=true
	await ticks(6)

func place(x:float,z:float,y:=.045) -> void:
	city.runner.position=Vector3(x,y,z)
	city.runner.command=Vector2.ZERO
	city.runner.velocity=Vector3.ZERO
	await ticks(18)

func walk(x:float,z:float) -> bool:
	for frame in 440:
		if city.move_toward_point(Vector2(x,z)):
			await ticks(5)
			return true
		await physics_frame
	push_warning("stalled at %s toward %s" % [city.runner.position,Vector2(x,z)])
	return false

func run() -> void:
	var base:=ConfigFile.new()
	base.set_value("Campaign","Completed",3)
	expect(SAVE.new().write(base,path)==OK,"test profile")
	var bytes:=FileAccess.get_file_as_bytes(path)
	await open()
	await place(9.5,36.94)
	var shop:Node3D=city.market_services()
	expect(is_instance_valid(shop),"market streamed in")
	expect(await walk(12.,36.94),"west shop door is walkable")
	expect(await walk(14.22,37.22),"trader accessible")
	expect(shop.prompt(city.runner.position+Vector3.UP*.6).begins_with("Talk"),"real trader prompt")
	city.interact()
	expect(await walk(18.03,37.81),"checkout accessible")
	city.interact()
	expect(not shop.state("Pouch") and city.campaign.state.salvage==0,"insufficient salvage cannot buy a pouch")
	expect(await walk(17.12,36.93),"clear shop route")
	expect(await walk(20.21,36.93),"east shop door is walkable")
	await place(-8.95,33.96)
	expect(await walk(-8.68,35.96),"abandoned stall has walkable access")
	city.interact()
	expect(shop.state("Repeater") and city.campaign.state.salvage==1,"repeater stash paid once")
	city.interact()
	expect(city.campaign.state.salvage==1,"repeater can't be farmed")
	await place(11.61,53.98)
	expect(not is_instance_valid(shop.sentry),"yard encounter is opt-in")
	city.interact()
	await ticks(9)
	expect(is_instance_valid(shop.sentry),"security log activates only one Sentinel")
	await place(13.7,54.96)
	var sentry:Node3D=shop.sentry
	if is_instance_valid(sentry):
		var hp:int=city.integrity
		for frame in 260:
			if city.integrity<hp: break
			await physics_frame
		expect(sentry.attack_count>0 and city.integrity<hp,"stockyard Sentinel attacks and damages Raven")
		expect(city.fire() and sentry.disrupted>0.,"real Suit Pulse hits stockyard Sentinel")
		city.choose_weapon(1)
		for shot in 3:
			city.shoot_at(sentry.eye())
			await ticks(48)
			if sentry.defeated: break
		expect(shop.state("Clear"),"real shots clear stockyard")
	expect(await walk(16.68,55.45),"equipment case can be reached")
	city.interact()
	expect(shop.state("Stock") and city.campaign.state.salvage==2,"yard pays for equipment trade")
	await place(18.03,37.81)
	city.interact()
	expect(city.campaign.state.salvage==0 and city.armory.reserve==[44,29,18],"purchase consumes two salvage and increases actual reserve")
	city.interact()
	expect(city.campaign.state.salvage==0,"repeat refill cannot charge again")
	await place(3.25,110.)
	await ticks(18)
	expect(city.market_services()==null,"market actually unloaded")
	await place(12,36.93)
	shop=city.market_services()
	expect(shop.state("Stock") and not is_instance_valid(shop.sentry),"unloaded market remembers clearing")
	await verify_districts()
	await open()
	await place(12,36.93)
	shop=city.market_services()
	expect(city.tracked_activity==&"glassline" and city.fieldwork.state("GlassDone"),"tracked archive and rewards survive reload")
	expect(shop.state("Pouch") and city.armory.reserve_pouch and city.armory.reserve[0]==44,"pouch survives reload")
	expect(FileAccess.get_file_as_bytes(path)==bytes,"Free Roam leaves campaign save unchanged")
	for item in [path,city.save_path]:
		if FileAccess.file_exists(item): DirAccess.remove_absolute(item)
	print("PHASE8D_WORLD completed=%s faults=%d" % ["true" if failures==0 else "false",failures])
	quit(int(failures>0))

func verify_districts() -> void:
	var field:Node3D=city.fieldwork
	await place(-46.59,14.15)
	expect(await walk(-46.60,8.73),"walk down into Lantern shelter")
	expect(await walk(-45.48,8.92),"Lantern caretaker is reachable")
	city.interact()
	expect(field.state("LanternJob"),"caretaker requests a filter")
	await place(-49.65,18.53)
	expect(await walk(-49.65,24.77),"walk into the apartment from the street")
	expect(await walk(-48.27,24.66),"reach filter kit")
	city.interact()
	expect(field.state("LanternKit"),"retrieve apartment filters")
	await place(-46.59,14.15)
	expect(await walk(-46.60,8.73) and await walk(-45.48,8.92),"return to caretaker through shelter ramp")
	city.integrity=55
	city.interact()
	expect(field.state("LanternDone") and city.integrity==city.maximum_integrity(),"helping the shelter pays reward and restores integrity")

	await place(3.25,125.)
	await ticks(25)
	var titan:Node3D=city.wide.bots.get(&"freight")
	expect(is_instance_valid(titan) and titan.get_script()==TITAN,"approaching Freightworks activates its Titan")
	if is_instance_valid(titan):
		await place(26.9,126.5)
		titan.rotation.y=0.
		var hp:int=titan.health
		titan.receive_energy(23,0.,titan.global_position-titan.global_basis.z*2.)
		expect(titan.health==hp,"field Titan blocks front hits")
		expect(city.fire() and titan.disrupted>0.,"player Pulse targets the field Titan")
		city.choose_weapon(1)
		for round in 4:
			city.shoot_at(titan.eye())
			await ticks(42)
			if not is_instance_valid(titan) or titan.defeated: break
		expect(city.wide_state.encounters.get(&"freight",false),"Titan defeat persists as cleared Freightworks patrol")

	await place(-40.,347.)
	expect(await walk(-40.,363.5),"walk through streamed Floodline culvert")
	expect(city.runner.position.y< -2.2,"culvert cache is below the surface")
	expect(await walk(-42.68,363.5),"reach cache off the crossing lane")
	city.interact()
	expect(field.state("CulvertDone"),"Floodline cache grants reward")
	expect(await walk(-40.,363.5) and await walk(-40.,381.3),"culvert retains continuous rear exit")

	await place(3.25,534.2)
	await ticks(26)
	var survey:Node3D=city.wide.bots.get(&"glassline")
	expect(is_instance_valid(survey) and not survey.ground and survey.base_health==125,"Glassline activates its upgraded Watcher")
	await place(-38.0,541.5)
	expect(await walk(-38.,550.41) and await walk(-45.84,550.44),"walk into the Glassline west lab")
	city.request_action(&"scan")
	expect(field.state("GlassScan"),"normal scan action reads Glassline memory")
	await place(-43.22,554.16)
	city.interact()
	expect(not field.state("GlassDone"),"incorrect circuit order cannot claim transcript")
	await place(-44.75,547.05)
	city.interact()
	expect(field.circuit==1,"reference control enables isolation")
	await place(-43.22,554.16)
	city.interact()
	expect(field.state("GlassDone"),"Glassline puzzle completion pays")
	var chart:Control=city.hud.city_map
	chart.set_mode(true)
	chart.center=Vector2(FIELDWORK.ARCHIVE.x,FIELDWORK.ARCHIVE.z)
	chart.zoom=8.
	chart.activities=city.activity_markers()
	var icon:Vector2=chart.project_point(chart.center)
	expect(chart.activity_at(icon)==&"glassline","click snapping selects the map activity")
	chart.pointer_button(true,icon)
	chart.pointer_button(false,icon)
	expect(city.tracked_activity==&"glassline","map click saves tracked activity")
	chart.set_mode(false)

	await place(10.89,817.55)
	city.interact()
	await ticks(22)
	expect(field.state("AshJob") and is_instance_valid(field.stalker),"ranger log activates a nearby Stalker")
	expect(await walk(12.30,821.32),"walk through the ranger trail")
	if is_instance_valid(field.stalker) and not field.stalker.defeated:
		city.pulse_cooldown=0.
		city.inventory.pulse_cells=4
		expect(city.fire() and field.stalker.disrupted>0.,"Ashwood stalking threat can be disabled")
	expect(await walk(13.24,822.94),"reach ranger locker")
	city.interact()
	expect(field.state("AshDone"),"disruption permits recovery of ranger supplies")
