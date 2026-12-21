extends Node3D

const HUNTER=preload("res://enemies/hunter.gd")
const WIDE=preload("res://world/expanse_layout.gd")
const SURVEY:=Vector3(43.,.65,140.)
const LEDGE:=Vector3(46.,.64,145.)
const ROOF:=Vector3(46.,2.26,146.65)
const INTEL:=Vector3(47.2,2.88,148.1)
const YARD_SPAWN:=Vector3(40.4,.05,139.)
const COURIER:=Vector3(3.25,.65,527.)
const DRIVE_START:=Vector3(2.5,.05,528.5)
const PUMP:=Vector3(-13.,.65,349.)
const VAULT_LIFT:=Vector3(-41.5,-1.94,358.8)
const VAULT_ENTRY:=Vector3(-61.,-7.95,352.)
const ANNEX_LOG:=Vector3(-41.,.76,549.)
const ARCHIVE:=Vector3(-38.7,.72,552.3)
const GUARDIAN_LIFT:=Vector3(-33.6,.64,540.4)
const BOSS_ENTRY:=Vector3(-83.,-8.,534.)

var city:Node3D
var session
var id:=0
var stage:=0
var echo_left:=0.
var echo_cooldown:=0.
var shield_left:=0.
var shield_cooldown:=0.
var survey_time:=0.
var hunter:Node3D
var marker:Label3D
var echo_tag:Label3D
var scan_tags:Array[Label3D]=[]
var scan_refresh:=0.
var panel:ConfirmationDialog
var passage:AnimatableBody3D
var sample_visual:Node3D
var active_room_time:=0.
var boss:Node3D
var chase:Node3D
var pursuit_timer:=0.
var cue:=0

func prepare(world:Node3D, owner_session) -> void:
	city=world
	session=owner_session
	id=session.id
	stage=0 if session.replay else clampi(int(city.config.get_value("ChapterOne","Stage%d" % id,0)),0,3)

func spawn() -> Vector3:
	match id:
		6: return YARD_SPAWN
		7:
			if stage==2: return Vector3(3.25,.05,477.)
			if stage>=3: return Vector3(3.25,.05,387.)
			return DRIVE_START
		8: return VAULT_ENTRY if stage>0 else Vector3(-40.,.05,344.)
		9: return WIDE.HUBS.glassline.checkpoint
		10: return BOSS_ENTRY if stage>0 else WIDE.HUBS.glassline.checkpoint
	return Vector3.INF

func setup() -> void:
	marker=label_at("◆",Vector3.ZERO,Color("#8afbe4"),28)
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	match id:
		6: build_yard()
		7: setup_escape()
		8: build_vault()
		9: setup_archive()
		10: build_chamber()
	update_marker()

func label_at(text:String,at:Vector3,color:Color,size:int) -> Label3D:
	var node:=Label3D.new()
	node.text=text
	node.position=at
	node.modulate=color
	node.font_size=size
	node.pixel_size=.007
	node.outline_size=6
	add_child(node)
	return node

func prop(name:String,center:Vector3,dimensions:Vector3,yaw:=0.) -> void:
	city.kit(name,center,dimensions,yaw,self)

func solid(at:Vector3,size:Vector3,finish:String,collision:=true) -> void:
	city.block(at,size,finish,collision,self)

func placard(text:String,at:Vector3,yaw:=0.) -> void:
	city.marker(text,at,Color("#a6f3e3"),21,yaw,self,true)

func checkpoint(next:int,line:String) -> void:
	stage=next
	city.config.set_value("ChapterOne","Stage%d" % id,stage)
	session.persist()
	city.hud.flash(line)
	city.audio.play_at(&"reward",city.runner.position)
	update_marker()

func update_marker() -> void:
	if marker==null: return
	marker.position=goal()+Vector3.UP*1.25
	marker.visible=goal()!=Vector3.ZERO

func goal() -> Vector3:
	match id:
		6: return [SURVEY,Vector3(43.,.60,143.5),LEDGE,INTEL][stage]
		7: return escape_goal()
		8: return vault_goal()
		9: return ANNEX_LOG if stage==0 else ARCHIVE
		10: return guardian_goal()
	return Vector3.ZERO

func heading() -> String:
	match id:
		6:
			return ["Check the survey terminal at the intercept yard.",
				"X / SCAN · Use Echo Vision while crouched near the Hunter. Keep out of its sight.",
				"E / USE · Climb the marked survey ledge.",
				"Recover the highlighted patrol manifest on the survey deck."][stage]
		7: return escape_heading()
		8: return vault_heading()
		9: return ["Use the Glassline route log.","Solve the archive signal route.","Read the classified archive."][mini(stage,2)]
		10: return guardian_heading()
	return ""

func near(at:Vector3,target:Vector3,range_now:=1.32) -> bool:
	return at.distance_to(target)<range_now

func prompt(at:Vector3) -> String:
	match id:
		6:
			if stage==0 and near(at,SURVEY): return "Calibrate Echo Vision"
			if stage==2 and near(at,LEDGE): return "Climb to observation deck"
			if stage==3 and near(at,INTEL): return "Recover the patrol manifest"
		7:
			if stage==0 and near(at,COURIER): return "Collect Vale's courier manifest"
			if stage==3 and not city.mounted() and near(at,PUMP,1.7): return "Hand the manifest to Imani Vale"
		8: return vault_prompt(at)
		9:
			if stage==0 and near(at,ANNEX_LOG): return "Read archive routing log"
			if stage==1 and near(at,ARCHIVE): return "Route the archive signal"
			if stage==2 and near(at,ARCHIVE): return "Read classified NEXUS file"
		10: return guardian_prompt(at)
	return ""

func interact(at:Vector3) -> bool:
	if prompt(at).is_empty(): return false
	match id:
		6:
			if stage==0: checkpoint(1,"VALE / Crouch beside cover and scan the Hunter before it sees you.")
			elif stage==2:
				if city.runner.begin_traverse(ROOF,false): checkpoint(3,"Observation deck · the convoy manifest is above the lane.")
			else: session.finish()
		7:
			if stage==0: checkpoint(1,"VALE / Take either ride. Cross the bridge through the marked checkpoints.")
			else:
				city.hud.flash("VALE / Those dates are wrong. The transfers started before the shutdown.")
				session.finish()
		8: use_vault()
		9: use_archive()
		10: use_guardian()
	return true

func tick(dt:float) -> void:
	echo_left=maxf(0.,echo_left-dt)
	echo_cooldown=maxf(0.,echo_cooldown-dt)
	shield_left=maxf(0.,shield_left-dt)
	shield_cooldown=maxf(0.,shield_cooldown-dt)
	if shield_fx!=null: shield_fx.visible=shield_left>0. and not city.mounted()
	scan_refresh-=dt
	if scan_refresh<=0.:
		scan_refresh=.10
		update_scan_tags()
	match id:
		6: step_hunt(dt)
		7: step_escape(dt)
		8:
			active_room_time+=dt
			if sample_visual!=null and stage<3:
				sample_visual.rotation.y=active_room_time*.85
				sample_visual.position.y=CORE.y+.26+sin(active_room_time*1.7)*.08
		10: if is_instance_valid(boss) and stage==1: boss.step(dt)
	update_marker()

func scan() -> bool:
	if city.mounted() or echo_cooldown>0. or not unlocked_scan(): return false
	echo_left=5.
	echo_cooldown=6.
	city.audio.play_at(&"drone_scan",city.runner.position)
	city.hud.flash("ECHO VISION / Nearby signals marked for five seconds.")
	return true

func unlocked_scan() -> bool:
	return id>6 or (id==6 and stage>=1) or city.chapter_clearance>=6

func shield() -> bool:
	if city.mounted() or shield_cooldown>0. or (id<9 and city.chapter_clearance<8): return false
	shield_left=3.2
	shield_cooldown=10.
	city.audio.play_at(&"pulse",city.runner.position)
	city.hud.flash("ENERGY SHIELD / 3 seconds")
	return true

func build_yard() -> void:
	solid(Vector3(46.,1.05,148.),Vector3(5.2,2.1,4.25),"conduit")
	solid(Vector3(46.,2.16,148.),Vector3(5.35,.19,4.5),"steel")
	prop("Platform_DarkPlates",Vector3(46.,2.23,148.),Vector3(5.25,.14,4.42))
	prop("Prop_Computer",SURVEY+Vector3.UP*.22,Vector3(.59,1.28,.49))
	prop("Prop_Chest",INTEL-Vector3.UP*.3,Vector3(.86,.59,.68))
	for x in [44.1,47.9]:
		prop("Column_Astra",Vector3(x,1.03,145.8),Vector3(.37,2.08,.4))
		solid(Vector3(x,1.03,145.8),Vector3(.11,2.06,.09),"cyan",false)
	placard("SURVEY DECK   /   E TO CLIMB",Vector3(46.,2.65,145.67),PI)
	placard("PATROL INTERCEPT",Vector3(43.,1.87,140.),PI)
	city.solid_kit("Prop_Crate4",Vector3(43.,.61,144.6),Vector3(2.,1.22,1.00),0.,self)
	hunter=HUNTER.new()
	hunter.position=Vector3(48.,.05,142.)
	hunter.route=PackedVector3Array([hunter.position,Vector3(52.,.05,141.),Vector3(53.,.05,147.),Vector3(50.,.05,150.)])
	hunter.pursuit_limits=Rect2(40,137,17,17)
	add_child(hunter)
	city.bind_robot(hunter)
	echo_tag=label_at("◆ HUNTER / AUDIO & VISUAL SENSOR",hunter.position,Color("#aaf8ff"),21)
	echo_tag.no_depth_test=true
	echo_tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	echo_tag.hide()
	city.lamp(Vector3(45.,4.6,144.),Vector3(45.,0,143.),Color("#f5cf96"),2.2,false)

func step_hunt(dt:float) -> void:
	var distance:float=city.runner.position.distance_to(hunter.position)
	hunter.step(dt,city.runner.position+Vector3.UP*.88,.88 if city.runner.crouching else 0.)
	echo_tag.visible=echo_left>0. and distance<26. and not hunter.defeated
	echo_tag.position=hunter.position+Vector3.UP*1.72
	if stage!=1: return
	if hunter.defeated:
		checkpoint(2,"Hunter offline. Echo Vision recovered its last transmission. Take the marked ledge.")
	elif echo_left>0. and city.runner.crouching and distance<17. and not hunter.brain.visible:
		survey_time+=dt
		if survey_time>.9: checkpoint(2,"Patrol signature confirmed. Climb to the marked survey deck.")
	else:
		survey_time=0.

func escape_goal() -> Vector3:
	return [COURIER,Vector3(3.25,.1,477.),Vector3(3.25,.1,387.),PUMP][stage]

func escape_heading() -> String:
	return ["Retrieve the courier manifest at the north road.","Board either vehicle and clear the north bridge checkpoint.",
		"Cross Floodline to the south bridge checkpoint.","Park at the Pump Station and hand the manifest to Vale."][stage]

func setup_escape() -> void:
	prop("Prop_Chest",COURIER-Vector3.UP*.22,Vector3(.72,.78,.56))
	placard("VALE / COURIER DROP",COURIER+Vector3.UP*1.,PI)
	var vale:Node3D=load("res://assets/marine.glb").instantiate()
	vale.position=PUMP+Vector3(.74,-.61,-1.23)
	vale.rotation.y=.75
	vale.scale=Vector3.ONE*.92
	add_child(vale)
	var stance:AnimationPlayer=vale.find_children("*","AnimationPlayer",true,false).front()
	stance.play("walk")
	stance.seek(.14,true)
	stance.pause()
	for mesh:MeshInstance3D in vale.find_children("*","MeshInstance3D",true,false):
		var source:=mesh.get_active_material(0) as BaseMaterial3D
		if source!=null:
			var uniform:=source.duplicate() as BaseMaterial3D
			uniform.albedo_color=Color("#c8a579")
			mesh.set_surface_override_material(0,uniform)
	label_at("IMANI VALE",vale.position+Vector3.UP*1.90,Color("#ffe2ab"),20)
	var start:=spawn()
	for key in city.fleet.traffic:
		var ride:CharacterBody3D=city.fleet.traffic[key]
		ride.position=start+Vector3(3.2 if key==&"bike" else 6.15,0.,1.45)
		ride.rotation.y=0.
		ride.energy=maxf(ride.energy,72.)
		ride.condition=maxf(ride.condition,65.)
	var drone:PackedScene=load("res://assets/watcher.glb") if ResourceLoader.exists("res://assets/watcher.glb") else load("res://assets/blackout/sentinel.glb")
	chase=drone.instantiate()
	add_child(chase)
	chase.scale=Vector3.ONE*.85
	chase.hide()
	var flight:AnimationPlayer=chase.find_children("*","AnimationPlayer",true,false).front()
	flight.play("Idle")
	pursuit_timer=3.5

func step_escape(dt:float) -> void:
	if stage<1: return
	if not city.mounted():
		chase.hide()
		return
	var ride:CharacterBody3D=city.fleet.current
	var at:=ride.position
	if not chase.visible:
		chase.position=at+ride.global_basis.z*14.+Vector3.UP*3.2
		chase.show()
	var chase_at:=at+ride.global_basis.z*4.+Vector3.UP*2.85
	chase.position=chase.position.move_toward(chase_at,dt*clampf(absf(ride.speed)+3.8,9.,31.))
	var view_target:=ride.position+Vector3.UP*1.4
	if chase.position.distance_to(view_target)>.8: chase.look_at(view_target)
	pursuit_timer-=dt
	if pursuit_timer<1.1 and pursuit_timer+dt>=1.1: city.hud.flash("PURSUIT LOCK / Keep moving to evade the strike.")
	if pursuit_timer<=0.:
		var sight:=PhysicsRayQueryParameters3D.create(chase.position,view_target,1,[ride.get_rid()])
		if absf(ride.speed)<9. and chase.position.distance_to(view_target)<12. and get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			ride.take_damage(7.)
			city.audio.play_at(&"vehicle_impact",at)
		pursuit_timer=4.3
	if ride.condition<=10. or ride.energy<=1.:
		city.fleet.recover()
		ride.position=spawn()+Vector3(4.1,.02,2.1)
		ride.rotation.y=0.
		ride.energy=75.
		ride.condition=68.
		city.hud.flash("VALE / Signal recovered. Continue from the last checkpoint.")
	if stage<3 and Vector2(at.x,at.z).distance_to(Vector2(3.25,477. if stage==1 else 387.))<6.:
		checkpoint(stage+1,"Bridge checkpoint recorded." if stage==1 else "South bank clear. Park at the Pump Station.")

const RAIL_START:=Vector3(-61.,-7.37,354.6)
const RAIL_END:=Vector3(-61.,-7.95,357.6)
const VAULT_SWITCH:=Vector3(-58.8,-7.32,358.3)
const CORE:=Vector3(-54.,-7.30,369.)
const LIFT_BACK:=Vector3(-61.,-7.33,352.)
const POWER_ROUTE:=[1,0,2]
const ARCHIVE_ROUTE:=[2,1,3,0]

var signal_sequence:Array=[]
var signal_title:Label
var signal_success:Callable
var interior_bounds:=Rect2()

func vault_goal() -> Vector3:
	match stage:
		0: return VAULT_LIFT
		1: return RAIL_START if city.runner.position.z<356.8 else VAULT_SWITCH
		2: return CORE
		3: return LIFT_BACK
	return Vector3.ZERO

func vault_heading() -> String:
	return ["Find the maintenance lift down the south culvert ramp.",
		"Vault the rail and route the power. Read the emergency sequence on the wall.",
		"The false wall slid aside. Recover the sample in the sealed chamber.",
		"Return the sample to the surface lift."][stage]

func build_vault() -> void:
	interior_bounds=Rect2(-66.,349.,18.,24.)
	solid(Vector3(-57.,-8.22,361.),Vector3(18.,.44,24.),"steel")
	solid(Vector3(-57.,-4.72,361.),Vector3(18.,.28,24.),"conduit")
	for x in [-65.9,-48.1]: solid(Vector3(x,-6.37,361.),Vector3(.26,3.3,24.),"conduit")
	for z in [349.,373.]: solid(Vector3(-57.,-6.37,z),Vector3(18.,3.3,.27),"conduit")
	solid(Vector3(-61.,-7.62,356.),Vector3(9.55,.76,.28),"steel")
	solid(Vector3(-61.,-7.20,356.),Vector3(9.55,.07,.31),"amber",false)
	for data in [Vector3(-64.2,-6.39,361.),Vector3(-53.95,-6.39,361.)]:
		solid(data,Vector3(5.55 if data.x<-60. else 11.6,3.22,.30),"plaster")
	passage=AnimatableBody3D.new()
	passage.sync_to_physics=false
	passage.position=Vector3(-60.15,-6.60,361.)
	add_child(passage)
	city.collider(passage,Vector3(2.45,2.80,.25))
	city.kit("Door_DarkMetal",Vector3.ZERO,Vector3(2.45,2.80,.25),0.,passage)
	passage.visible=stage<2
	passage.collision_layer=1 if stage<2 else 0
	prop("Prop_Computer",VAULT_SWITCH+Vector3(.62,.11,.30),Vector3(.58,1.10,.48))
	prop("signal_terminal",LIFT_BACK+Vector3(-.82,.05,-.25),Vector3(.64,1.34,.55))
	prop("signal_terminal",VAULT_LIFT+Vector3(-.60,.04,.0),Vector3(.58,1.16,.50))
	prop("safehouse_relay",CORE+Vector3(.38,.21,-.68),Vector3(1.38,1.56,.79),PI)
	prop("Prop_Chest",CORE-Vector3.UP*.32,Vector3(1.08,.63,.79))
	sample_visual=Node3D.new()
	add_child(sample_visual)
	sample_visual.position=CORE+Vector3.UP*.26
	for index in range(3):
		var trace:=TorusMesh.new()
		trace.inner_radius=.19
		trace.outer_radius=.237
		trace.rings=16
		trace.ring_segments=8
		trace.material=city.materials.cyan
		var coil:=MeshInstance3D.new()
		coil.mesh=trace
		coil.rotation.z=index*TAU/3.
		sample_visual.add_child(coil)
	sample_visual.visible=stage<3
	prop("Prop_Computer",Vector3(-63.34,-7.20,364.15),Vector3(.75,1.28,.59))
	placard("NIGHT SHIFT LOG",Vector3(-63.34,-5.72,364.15),PI)
	placard("MAINTENANCE LIFT",VAULT_LIFT+Vector3.UP*1.12,PI)
	placard("EMERGENCY ORDER: COOLANT / RETURN / CELL",Vector3(-59.60,-5.15,360.78),PI)
	placard("SERVICE LOG / CREW STILL BELOW",Vector3(-54.,-5.47,372.78),PI)
	placard("LIFT TO CULVERT",LIFT_BACK+Vector3.UP*1.18,0.)
	for z in [352.,358.6,366.2,371.]:
		solid(Vector3(-60.7,-4.88,z),Vector3(4.2,.064,.13),"cyan",false)
		city.lamp(Vector3(-60.7,-4.97,z),Vector3(-58.8,-7.9,z+1.2),Color("#85c9f3"),2.05,false)
	for at in [Vector3(-49.2,-7.32,354.),Vector3(-49.2,-7.32,359.8),Vector3(-49.3,-7.32,368.)]:
		city.solid_kit("Prop_PipeHolder",at,Vector3(.82,1.4,.67),0.,self)

func vault_prompt(at:Vector3) -> String:
	if stage==0 and near(at,VAULT_LIFT): return "Take the service lift"
	if stage==1:
		if near(at,RAIL_START,1.6): return "Vault the maintenance rail"
		if near(at,VAULT_SWITCH): return "Route emergency power"
	if stage==2 and near(at,Vector3(-63.34,-7.37,363.45)): return "Read the night shift log"
	if stage==2 and near(at,CORE): return "Recover the energy sample"
	if stage==3 and near(at,LIFT_BACK): return "Extract via the surface lift"
	return ""

func use_vault() -> void:
	match stage:
		0:
			move_player(VAULT_ENTRY)
			checkpoint(1,"VALE / Jump the maintenance rail. The emergency route is etched above the console.")
		1:
			if near(city.runner.position+Vector3.UP*.60,RAIL_START,1.6):
				city.runner.begin_traverse(RAIL_END,true)
			else:
				open_route(["RETURN","COOLANT","CELL"],POWER_ROUTE,"Vault emergency power",func():
					city.audio.play_at(&"door",passage.position)
					var lift:=create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
					lift.tween_property(passage,"position:y",-3.72,.52)
					lift.tween_callback(func():
						passage.set_deferred("collision_layer",0)
						passage.hide())
					checkpoint(2,"Power stable. The concealed service passage is opening."))
		2:
			if city.runner.position.distance_to(CORE)>1.6:
				city.hud.flash("NIGHT SHIFT / The transfer schedule predates the shutdown. Every order carries a city clearance code.")
			else:
				sample_visual.hide()
				checkpoint(3,"Sample contained. Return to the lift.")
		3:
			move_player(VAULT_LIFT-Vector3.UP*.60+Vector3(1.3,0,0))
			session.finish()

func setup_archive() -> void:
	city.wide.build_hub(&"glassline")
	prop("Prop_AccessPoint",ARCHIVE+Vector3(.8,.14,.3),Vector3(.66,1.28,.64))
	placard("ISOLATED ARCHIVE",ARCHIVE+Vector3(0,1.12,.28),PI)

func use_archive() -> void:
	match stage:
		0: checkpoint(1,"LOG / Route OPTIC → BUFFER → KEY → ARCHIVE. A wrong connection clears the chain.")
		1:
			open_route(["ARCHIVE","BUFFER","OPTIC","KEY"],ARCHIVE_ROUTE,"Glassline isolated archive",func():
				checkpoint(2,"Isolated archive unlocked. Read the file and recover the access key."))
		2: session.finish()

func open_route(names:Array,sequence:Array,title:String,successful:Callable) -> void:
	if is_instance_valid(panel): return
	signal_sequence=sequence.duplicate()
	cue=0
	signal_success=successful
	panel=ConfirmationDialog.new()
	panel.title=title
	panel.ok_button_text="Close"
	panel.cancel_button_text="Cancel"
	panel.confirmed.connect(close_route)
	panel.canceled.connect(close_route)
	panel.close_requested.connect(close_route)
	city.hud.add_child(panel)
	var rows:=VBoxContainer.new()
	panel.add_child(rows)
	signal_title=Label.new()
	var required:PackedStringArray=[]
	for index:int in sequence: required.append(names[index])
	signal_title.text="Route copied from the console: "+" → ".join(required)
	rows.add_child(signal_title)
	for index in range(names.size()):
		var button:=Button.new()
		button.text=names[index]
		button.custom_minimum_size.y=37.
		button.pressed.connect(route_signal.bind(index))
		rows.add_child(button)
	city.runner.set_physics_process(false)
	panel.popup_centered(Vector2i(515,310))
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func route_signal(index:int) -> void:
	if not is_instance_valid(panel) or not panel.visible: return
	if index!=signal_sequence[cue]:
		cue=0
		signal_title.text="Connection rejected. Start the route again."
		city.audio.play_at(&"warning",city.runner.position)
		return
	cue+=1
	if cue==signal_sequence.size():
		var success:=signal_success
		close_route()
		success.call()
		return
	signal_title.text="Signal stable · %d of %d nodes connected" % [cue,signal_sequence.size()]
	city.audio.play_at(&"servo",city.runner.position)

func close_route() -> void:
	if not is_instance_valid(panel): return
	panel.hide()
	panel.queue_free()
	panel=null
	city.runner.set_physics_process(true)
	if not OS.has_feature("mobile") and DisplayServer.get_name()!="headless": Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func paused() -> bool:
	return is_instance_valid(panel) and panel.visible

func move_player(point:Vector3) -> void:
	city.runner.position=point
	city.runner.velocity=Vector3.ZERO
	city.runner.command=Vector2.ZERO
	city.runner.traverse_points.clear()

func contains(at:Vector3) -> bool:
	return at.y>-8.65 and at.y<0. and interior_bounds.has_point(Vector2(at.x,at.z))

const GUARDIAN=preload("res://enemies/guardian.gd")
const BOSS_STATION:=Vector3(-86.,-7.38,531.5)
const BOSS_LOG:=Vector3(-83.,-7.36,551.4)
var shield_fx:MeshInstance3D

func guardian_goal() -> Vector3:
	if stage==0: return GUARDIAN_LIFT
	if stage==1: return boss.position if is_instance_valid(boss) else BOSS_ENTRY
	return BOSS_LOG

func guardian_heading() -> String:
	if stage==0: return "Use the keyed Guardian lift beside the Glassline Annex."
	if stage==1 and is_instance_valid(boss):
		return "GUARDIAN · %d%%    Q / PULSE exposes core    G / SHIELD absorbs a strike" % roundi(boss.health*100./boss.maximum_health)
	return "Recover the command log and transmit it to Vale."

func guardian_prompt(at:Vector3) -> String:
	if stage==0 and near(at,GUARDIAN_LIFT): return "Enter the Guardian facility"
	if stage==1 and near(at,BOSS_STATION): return "Recharge pulse and ammunition"
	if stage==2 and near(at,BOSS_LOG): return "Transmit the Guardian command log"
	return ""

func use_guardian() -> void:
	if stage==0:
		move_player(BOSS_ENTRY)
		city.armory.practice_refill()
		city.inventory.reward()
		city.hud.announce("GUARDIAN   /   CONTAINMENT BREACH")
		checkpoint(1,"VALE / Pulse at close range, then shoot the cyan core. Recharge by the entrance.")
	elif stage==1:
		city.armory.refill()
		city.inventory.reward()
		city.audio.play_at(&"reward",BOSS_STATION)
		city.hud.flash("Emergency station / ammunition and pulse cells restored.")
	else:
		session.finish()

func build_chamber() -> void:
	interior_bounds=Rect2(-94.,529.,22.,27.)
	solid(Vector3(-83.,-8.22,542.5),Vector3(22.,.44,27.),"steel")
	for x in [-93.9,-72.1]:
		solid(Vector3(x,-5.92,542.5),Vector3(.24,4.15,27.),"conduit")
		for z in [531.5,537.,543.,549.,554.]:
			prop("Column_Astra",Vector3(x-signf(x+83.)*.25,-6.07,z),Vector3(.62,3.76,.61))
			solid(Vector3(x-signf(x+83.)*.40,-5.11,z),Vector3(.07,1.8,.08),"amber",false)
	for z in [529.10,555.90]: solid(Vector3(-83.,-5.92,z),Vector3(22.,4.15,.24),"conduit")
	solid(Vector3(-83.,-3.78,542.5),Vector3(22.,.25,27.),"conduit")
	for x in [-90.,-76.]:
		for z in [537.,548.]:
			city.solid_kit("containers_C",Vector3(x,-7.40,z),Vector3(1.75,1.2,1.5),.1,self)
		solid(Vector3(x,-7.962,542.5),Vector3(.085,.04,25.),"amber",false)
	prop("signal_terminal",BOSS_STATION+Vector3(0.,.23,-.55),Vector3(.63,1.28,.55))
	placard("EMERGENCY RECHARGE",BOSS_STATION+Vector3.UP*1.10,0.)
	prop("Prop_Computer",BOSS_LOG+Vector3(.76,.25,0),Vector3(.65,1.22,.57))
	prop("Prop_AccessPoint",GUARDIAN_LIFT+Vector3(.67,.14,-.28),Vector3(.62,1.24,.65))
	placard("GUARDIAN CONTAINMENT",GUARDIAN_LIFT+Vector3.UP*1.13,PI)
	placard("PULSE TO OPEN CORE   /   MOVE ON WARNING",Vector3(-83.,-4.85,530.),0.)
	for z in [534.,542.5,551.]:
		city.lamp(Vector3(-83.,-4.04,z),Vector3(-83.,-8.,z+2.),Color("#95c3ef") if z!=542.5 else Color("#ffbe82"),3.10,false)
	boss=GUARDIAN.new()
	boss.position=Vector3(-83.,-8.,545.)
	boss.rotation.y=PI
	add_child(boss)
	boss.assemble(city)
	boss.defeated_core.connect(func(): checkpoint(2,"Guardian offline. Recover the command log at the far terminal."))
	if stage>=2:
		boss.hide()
		boss.target.collision_layer=0

func pulse_target() -> Node3D:
	return boss if id==10 and stage==1 and is_instance_valid(boss) and not boss.defeated else null

func recovery() -> void:
	if id==10 and stage==1:
		boss.reset_attempt()
		city.armory.practice_refill()
		city.inventory.reward()

func setup_suit_fx() -> void:
	for index in range(5):
		var tag:=label_at("◆",Vector3.ZERO,Color("#9defff"),20)
		tag.no_depth_test=true
		tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		tag.hide()
		scan_tags.append(tag)
	shield_fx=MeshInstance3D.new()
	var field:=SphereMesh.new()
	field.radius=.57
	field.height=1.8
	field.radial_segments=14
	field.rings=8
	var finish:=StandardMaterial3D.new()
	finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.albedo_color=Color("#5af0fb44")
	field.material=finish
	shield_fx.mesh=field
	shield_fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_fx.position.y=.88
	shield_fx.hide()
	city.runner.add_child(shield_fx)


func update_scan_tags() -> void:
	for tag in scan_tags: tag.hide()
	if echo_left<=0.: return
	var origin:Vector3=city.runner.position
	var visible:Array[Node]=[]
	for robot:Node3D in get_tree().get_nodes_in_group(&"city_robot"):
		if robot!=hunter and city.active_robot(robot) and origin.distance_squared_to(robot.position)<576.:
			visible.append(robot)
	visible.sort_custom(func(a:Node3D,b:Node3D): return origin.distance_squared_to(a.position)<origin.distance_squared_to(b.position))
	for index in range(mini(4,visible.size())):
		var robot:Node3D=visible[index]
		var tag:=scan_tags[index]
		tag.position=robot.position+Vector3.UP*(1.92 if robot.ground else .78)
		tag.text="◆  %s" % ("SENTINEL" if robot.ground else "WATCHER")
		tag.show()
	var point:Vector3=city.map_goal()
	if point!=Vector3.ZERO and origin.distance_squared_to(point)<625.:
		scan_tags[4].position=point+Vector3.UP*.92
		scan_tags[4].text="◆  OBJECTIVE SIGNAL"
		scan_tags[4].show()
