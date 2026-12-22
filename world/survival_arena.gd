extends Node3D

const RIGS={
	&"sentinel":preload("res://enemies/watcher.gd"),
	&"watcher":preload("res://enemies/watcher.gd"),
	&"stalker":preload("res://enemies/stalker.gd"),
	&"titan":preload("res://enemies/titan.gd"),
}
const WAVES=[
	[&"sentinel"],
	[&"watcher",&"sentinel"],
	[&"stalker",&"watcher"],
	[&"titan",&"sentinel"],
	[&"titan",&"stalker",&"watcher"],
]
const ANCHORS=[
	Vector3(-2.12,.05,-3.90),Vector3(2.12,.05,-3.60),
	Vector3(.06,.05,.20),Vector3(-2.10,.05,2.70),Vector3(2.10,.05,2.90),
]
const BOUNDS:=Rect2(-4.25,-6.5,8.5,13.35)
const POINTS={&"sentinel":100,&"watcher":120,&"stalker":170,&"titan":260}

var city:Node3D
var record_path:String
var record:=ConfigFile.new()
var robots:Array[Node3D]=[]
var wave:=0
var score:=0
var left:=5.
var resupplied:=false
var ended:=false
var cleared:=false
var challenge:=1
var high_score:=0
var earned_kit:=false
var current_count:=0

func install(world:Node3D, profile:String) -> void:
	city=world
	record_path=profile.get_base_dir().path_join("survival-"+profile.get_file())
	record=city.save.read(record_path)
	reset()

func reset() -> void:
	for unit in robots:
		unit.process_mode=Node.PROCESS_MODE_DISABLED
		unit.queue_free()
	robots.clear()
	wave=0
	score=0
	left=5.
	resupplied=false
	ended=false
	cleared=false
	current_count=0
	challenge=city.difficulty
	high_score=int(record.get_value(str(challenge),"Best",0))
	earned_kit=bool(record.get_value(str(challenge),"Cleared",false))

func tick(dt:float) -> void:
	if ended: return
	for unit in robots:
		if not unit.defeated:
			unit.step(dt,city.combat_point(),.78 if city.runner.crouching else 0.)
	if current_count>0: return
	left=maxf(0.,left-dt)
	if left>0.: return
	var candidates:=ANCHORS.filter(func(at:Vector3): return city.runner.position.distance_to(at)>2.15)
	if candidates.size()<WAVES[wave].size(): return
	for unit in robots: unit.queue_free()
	robots.clear()
	var roster:Array=WAVES[wave]
	wave+=1
	current_count=roster.size()
	var index:=0
	for kind in roster:
		var unit:Node3D=RIGS[kind].new()
		unit.ground=kind!=&"watcher"
		unit.position=candidates[index]+Vector3.UP*(0. if unit.ground else 1.12)
		unit.rotation.y=PI
		unit.pursuit_limits=BOUNDS
		add_child(unit)
		city.bind_robot(unit)
		robots.append(unit)
		unit.destroyed.connect(defeated_robot.bind(kind))
		index+=1
	city.hud.announce("SURVIVAL  /  WAVE %d OF %d" % [wave,WAVES.size()])
	if wave==3: city.hud.flash("Stalker · dodge after it lowers its chassis")
	if wave==4: city.hud.flash("Titan · shoot from behind or drop its shield with Pulse")

func defeated_robot(kind:StringName) -> void:
	if ended: return
	score+=POINTS[kind]
	current_count-=1
	if current_count>0: return
	if wave==WAVES.size():
		score+=550
		finish(true)
		return
	resupplied=false
	left=8.
	city.hud.announce("WAVE CLEAR  /  USE TO RESUPPLY")

func resupply() -> bool:
	if ended or wave==0 or current_count>0 or resupplied: return false
	resupplied=true
	for slot in city.armory.reserve.size():
		city.armory.reserve[slot]=mini(36,city.armory.reserve[slot]+[12,8,5][slot])
	city.integrity=mini(city.maximum_integrity(),city.integrity+(38 if earned_kit else 26))
	city.inventory.pulse_cells=mini(3,city.inventory.pulse_cells+1)
	city.audio.play_at(&"reward",city.runner.global_position)
	return true

func finish(success:bool) -> void:
	if ended: return
	ended=true
	cleared=success
	high_score=maxi(high_score,score)
	record.set_value(str(challenge),"Best",high_score)
	if cleared: record.set_value(str(challenge),"Cleared",true)
	if city.save.write(record,record_path)!=OK:
		city.hud.flash("Survival record could not be saved.")
	city.enemy_bolts.clear.call_deferred()
	city.hud.announce("ARENA CLEAR  /  TRAUMA KIT UNLOCKED" if cleared else "RUN ENDED  /  OPEN SETTINGS TO RETRY")

func nearest(start:Vector3) -> Node3D:
	var selected:Node3D
	var distance:=INF
	for unit in robots:
		if unit.defeated or unit.disrupted>0. or not unit.clear_line(start,unit.eye()): continue
		var range_to_unit:=start.distance_squared_to(unit.eye())
		if range_to_unit>=distance: continue
		distance=range_to_unit
		selected=unit
	return selected

func heading() -> String:
	var status:="WAVE %d/5 · %d REMAINING" % [wave,current_count]
	if ended: status="CLEARED" if cleared else "RUN ENDED"
	elif current_count==0: status="WAVE %d/5 IN %ds" % [wave+1,ceili(left)]
	return "SURVIVAL  /  %s  ·  SCORE %d  ·  BEST %d" % [status,score,high_score]
