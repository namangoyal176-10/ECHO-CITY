extends SceneTree

const ROBOT=preload("res://enemies/watcher.gd")
const NAV=preload("res://enemies/patrol_navigation.gd")
const ARMORY=preload("res://weapons/energy_armory.gd")
const TICK:=1./60.

var room:Node3D
var bad:=PackedStringArray()

func _initialize() -> void:
	run.call_deferred()

func check(condition:bool, what:String) -> void:
	if not condition: bad.append(what)

func robot(at:Vector3,ground:bool,bounds:Rect2) -> Node3D:
	var enemy:=ROBOT.new()
	enemy.ground=ground
	enemy.position=at
	enemy.route=PackedVector3Array([at])
	enemy.pursuit_limits=bounds
	room.add_child(enemy)
	return enemy

func run() -> void:
	room=Node3D.new()
	root.add_child(room)
	var cover:=StaticBody3D.new()
	var wall:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(1.74,2.6,.77)
	wall.shape=box
	cover.position=Vector3(0,1.29,-3.)
	cover.add_child(wall)
	room.add_child(cover)
	var cells:Array[Rect2]=[]
	var xs:=[-4.,-1.47,1.47,4.]
	var zs:=[-8.,-3.82,-2.19,2.]
	for row in range(3):
		for column in range(3):
			if row!=1 or column!=1:
				cells.append(Rect2(xs[column],zs[row],xs[column+1]-xs[column],zs[row+1]-zs[row]))
	NAV.install(room,cells)
	var sentinel:=robot(Vector3(0,.04,0),true,Rect2(-4.1,-8.1,8.2,10.2))
	var witness:=robot(Vector3(12,1.35,0),false,Rect2(7,-7,10,14))
	for frame in range(9): await physics_frame
	var behind:=Vector3(12,1.2,2.5)
	for frame in range(45):
		witness.step(TICK,behind)
		await physics_frame
	check(witness.brain.suspicion==0. and witness.attack_count==0,"rear vision cone")
	var hidden:=Vector3(0,.94,-5.90)
	for frame in range(62):
		sentinel.step(TICK,hidden)
		await physics_frame
	check(not sentinel.brain.visible and sentinel.brain.suspicion==0. and sentinel.attack_count==0,"wall blocks sight")
	var path:=NavigationServer3D.map_get_path(sentinel.nav.get_navigation_map(),sentinel.position,Vector3(0,.04,-5.90),true)
	check(path.size()>=3,"ground navmesh obstacle path")
	sentinel.hear(hidden,1.45)
	check(sentinel.state==ROBOT.State.INVESTIGATE,"hearing starts investigation")
	var went_around:=false
	var crossed_wall:=false
	for frame in range(380):
		sentinel.step(TICK,hidden)
		await physics_frame
		var at:Vector3=sentinel.position
		went_around=went_around or (absf(at.x)>.99 and at.z< -2.64)
		crossed_wall=crossed_wall or (absf(at.x)<.92 and absf(at.z+3.)<.41)
		if at.z< -4.13: break
	check(went_around and not crossed_wall and sentinel.nav_queries>0,"sentinel navigates around wall")
	var front:=Vector3(12,1.35,-2.80)
	var alerted:=false
	var warnings: Array[bool]=[]
	witness.warning.connect(func(): warnings.append(true))
	for frame in range(178):
		witness.step(TICK,front)
		await physics_frame
		alerted=alerted or witness.state in [ROBOT.State.ALERT,ROBOT.State.PURSUE]
	var attacks:int=witness.attack_count
	check(alerted and attacks>=1 and attacks<=2 and warnings.size()>=attacks,"watcher pursuit, attack and recovery spacing")
	var last:Vector3=witness.brain.memory
	for frame in range(24):
		witness.step(TICK,Vector3(34,1.1,6))
		await physics_frame
	check(witness.state==ROBOT.State.SEARCH and witness.brain.memory.distance_to(last)<.1,"search at last seen position")
	check(witness.attack_count==attacks,"no shots after losing sight and leaving leash")
	witness.apply_pulse(.24)
	for frame in range(9):
		witness.step(TICK,front)
		await physics_frame
	check(witness.state==ROBOT.State.DISRUPTED and witness.attack_count==attacks,"pulse interrupts")
	for frame in range(30):
		witness.step(TICK,front)
		await physics_frame
	check(witness.state==ROBOT.State.RECOVER,"robot reboots")
	var armory:=ARMORY.new()
	room.add_child(armory)
	armory.issue(7,2)
	var muzzle:Vector3=witness.position+Vector3(0,0,3.30)
	var expected:int=witness.health-ARMORY.DAMAGE[2]
	check(armory.launch(muzzle,muzzle.direction_to(witness.position)),"THUNDER launches")
	for frame in range(12):
		armory.tick(TICK)
		await physics_frame
	check(witness.state==ROBOT.State.DISRUPTED and witness.health==expected,"THUNDER projectile damages and disables")
	witness.receive_energy(200,0.)
	await physics_frame
	await physics_frame
	check(witness.defeated and witness.state==ROBOT.State.DEFEATED and witness.hit_volume.collision_layer==0,"defeat disables hitbox")
	var ally:=robot(Vector3(13,1.38,0),false,Rect2(8,-7,11,14))
	ally.share_contact(front)
	check(ally.state==ROBOT.State.INVESTIGATE and ally.brain.memory==front,"relayed alert becomes an investigation")
	print("PHASE3F_AI completed=",bad.is_empty()," nav_points=",path.size()," nav_queries=",sentinel.nav_queries," attacks=",attacks," failed=",bad)
	quit(0 if bad.is_empty() else 21)
