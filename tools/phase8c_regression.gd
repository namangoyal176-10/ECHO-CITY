extends SceneTree

const SCENE=preload("res://exchange.tscn")
const CLINIC=preload("res://environments/relay_clinic.gd")
const SAVE=preload("res://save/phase_one_save.gd")
var world:Node3D
var clinic:Node3D
var faults:=0
var path:=OS.get_temp_dir().path_join("echo8c-test-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, message:String) -> void:
	if ok: return
	faults+=1
	push_error("Phase 8C: "+message)

func ticks(count:int) -> void:
	for frame in count: await physics_frame

func walk(x:float,z:float,limit:=160) -> bool:
	for frame in limit:
		if world.move_toward_point(Vector2(x,z)):
			await ticks(6)
			return true
		await physics_frame
	world.runner.command=Vector2.ZERO
	push_warning("Walk failed at %s heading to (%s,%s)" % [world.runner.position,x,z])
	return false

func open(mode:String,level:=0) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await process_frame
	world=SCENE.instantiate()
	world.launch_options={"mode":mode,"path":path,"level":level}
	root.add_child(world)
	world.runner.automated=true
	clinic=world.clinic
	await ticks(6)

func run() -> void:
	var fixture:=ConfigFile.new()
	fixture.set_value("Campaign","Completed",1)
	fixture.set_value("Campaign","XP",100)
	check(SAVE.new().write(fixture,path)==OK,"campaign fixture saved")
	var original:=FileAccess.get_file_as_bytes(path)
	await open("free")
	world.runner.position=Vector3(7.05,.04,-2.61)
	await ticks(6)
	check(not clinic.unit_active(),"no robot spawned during peaceful approach")
	check(await walk(8.02,-2.61),"reachable front dispatch")
	world.interact()
	check(clinic.recorded,"normal Use records the dispatch")
	check(await walk(9.50,-2.61),"continuous entry through front doorway")
	check(await walk(10.35,-1.42),"accessible triage corridor")
	await ticks(18)
	check(clinic.unit_active(),"Free Roam spawns one Stalker after entry")
	if clinic.unit_active():
		var robot:Node3D=clinic.stalker
		var health:int=world.integrity
		for i in 360:
			if robot.attack_count>0: break
			await physics_frame
		check(robot.attack_count>0 and world.integrity<health,"Stalker pursues and lands contact damage in the actual clinic")
		check(world.fire() and robot.disrupted>0.,"Suit Pulse reaches the clinic Stalker")
		world.choose_weapon(1)
		for i in 3:
			world.shoot_at(robot.eye())
			await ticks(72)
			if robot.defeated: break
		check(robot.defeated and clinic.secured,"real weapon shots clear the encounter")
	var roam_path:String=world.save_path
	check(await walk(10.27,-1.32),"reach door breaker")
	world.interact()
	check(clinic.phase==0 and not clinic.routed,"incorrect circuit input leaves the ward closed")
	check(await walk(10.26,-3.48),"reach AIR breaker")
	world.interact()
	check(clinic.phase==1,"AIR routes first")
	check(await walk(11.72,-3.50),"reach RELAY breaker")
	world.interact()
	check(clinic.phase==2,"RELAY routes second")
	check(await walk(10.30,-1.33),"return to DOORS breaker")
	world.interact()
	await ticks(40)
	check(clinic.routed and clinic.shutter.position.y>2.40,"correct circuit opens the physical shutter")
	check(await walk(11.48,-3.56),"approach unlocked ward")
	check(await walk(12.94,-3.55),"walk through physical shutter")
	world.interact()
	check(clinic.evacuated and world.maximum_integrity()==110,"rescued survivor grants a real suit capacity upgrade")
	check(world.campaign.state.xp==20 and world.campaign.state.salvage==1,"rescue gives one XP and salvage payout")
	world.interact()
	check(world.campaign.state.xp==20,"rescue reward cannot be paid twice")
	check(await walk(11.48,-3.55),"ward connects back through its shutter")
	check(await walk(11.48,-1.39),"triage connects to staff corridor")
	check(await walk(15.22,-1.41),"walk out the staff door")
	check(not clinic.room(world.runner.position),"staff exit ends outside")
	check(await walk(15.15,-.09),"east service alley remains walkable")
	check(await walk(8.14,-.09),"service passage returns to the street")
	check(await walk(7.55,-1.18),"round the curbside planter")
	check(await walk(6.84,-1.18),"return to the main street")
	check(await walk(6.85,-5.52),"reach outside roof ramp")
	check(await walk(14.60,-5.52,260),"walk up to the roof landing")
	check(world.runner.position.y>2.60,"ramp reaches roof elevation")
	check(await walk(14.40,-3.42),"roof connects to landing")
	check(await walk(12.98,-2.85),"roof cache accessible")
	world.interact()
	check(clinic.roof_found and world.campaign.state.xp==40,"hidden roof cache rewards exploration")
	check(await walk(14.51,-5.50),"roof has a return route to ramp")
	check(await walk(7.32,-5.51,260),"continuous descent to the street")
	await drive_relief_route()
	await open("free")
	check(world.fleet.pursuit.escaped and world.fleet.pursuit.bridge_clear,"road and bridge pursuit clears persist")
	check(clinic.recorded and clinic.routed and clinic.evacuated and clinic.roof_found and clinic.secured,"clinic milestones survive reload")
	check(world.integrity==110 and world.campaign.state.xp==40 and not clinic.unit_active(),"upgrade persists and a defeated robot stays cleared")
	check(FileAccess.get_file_as_bytes(path)==original,"Free Roam leaves campaign bytes unchanged")
	await open("story",1)
	check(not clinic.enabled and not clinic.unit_active(),"tutorial remains peaceful")
	quit_with_result(roam_path)

func drive_relief_route() -> void:
	var fleet:Node3D=world.fleet
	var bike:CharacterBody3D=fleet.traffic[&"bike"]
	bike.position=fleet.DISPATCH+Vector3(-2.2,0,0)
	world.runner.position=fleet.DISPATCH
	world.runner.velocity=Vector3.ZERO
	await ticks(20)
	check(fleet.interact() and fleet.dispatch_phase==1 and fleet.cargo_vehicle==&"bike","normal depot interaction loads a relief carrier")
	bike.position=Vector3(5.6,.04,180.)
	bike.rotation.y=PI
	world.runner.position=bike.position+Vector3(1.1,0.,0.)
	await ticks(24)
	fleet.automated=true
	fleet.enter(bike)
	var chassis:float=bike.condition
	await ticks(275)
	check(fleet.pursuit.tracking and fleet.pursuit.strikes>0 and bike.condition<chassis,"standing still during pursuit costs chassis integrity")
	var prior:int=fleet.pursuit.strikes
	fleet.test_axes=Vector2(0,-1)
	for frame in range(1500):
		if fleet.pursuit.escaped: break
		await physics_frame
	check(fleet.pursuit.escaped and bike.position.z>=337.,"continuous motorcycle drive loses the Watcher")
	check(fleet.pursuit.strikes<=prior+1,"vehicle speed avoids repeated pursuit strikes")
	var crossed_under_lock:=false
	for frame in range(1200):
		crossed_under_lock=crossed_under_lock or (fleet.pursuit.tracking and fleet.pursuit.on_span and bike.position.z>393.)
		if fleet.pursuit.bridge_clear: break
		await physics_frame
	check(crossed_under_lock and fleet.pursuit.bridge_clear and bike.position.z>=463.,"drive the real bridge during a second pursuit")

func quit_with_result(roam_path:String) -> void:
	for item in [path,roam_path]:
		if FileAccess.file_exists(item): DirAccess.remove_absolute(item)
	print("PHASE8C_CLINIC completed=%s faults=%d" % ["true" if faults==0 else "false",faults])
	quit(int(faults>0))
