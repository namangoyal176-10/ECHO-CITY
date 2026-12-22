extends Node3D

const MAP=preload("res://world/expanse_layout.gd")
const FOUNDATION=preload("res://world/expanse_foundation.gd")
const CHUNK=preload("res://world/expanse_chunk.gd")
const HUB=preload("res://world/expanse_hub.gd")
const TITAN=preload("res://enemies/titan.gd")
const WATCHER=preload("res://enemies/watcher.gd")
const NAV=preload("res://enemies/patrol_navigation.gd")
const PALETTE:="res://world/expanse_palette.tscn"
const VEGETATION=preload("res://world/expanse_vegetation.gd")

@export_range(32,128,16) var chunk_size:=64.
const ACTIVE_LIMIT:=13
const HUB_UNLOAD_DISTANCE:=144.

var city:Node3D
var progress
var current:Dictionary={}
var hubs:Dictionary={}
var bots:Dictionary={}
var desired:Array[Vector2i]=[]
var staged:Node3D
var palette:PackedScene
var palette_requested:=false
var use_threads:=true
var vegetation = VEGETATION.new()
var tick_left:=0.
var loads:=0
var releases:=0
var peak_active:=0
var build_peak_ms:=0.
var update_peak_ms:=0.
var load_latency_peak_ms:=0.
var first_requested:Dictionary={}
var forward_requests:=0
var visits_dirty:=false

func install(root:Node3D,state)->void:
	city=root
	progress=state
	chunk_size=state.chunk_meters
	use_threads=DisplayServer.get_name()!="headless"
	FOUNDATION.build(city,self)

func prepare_palette()->bool:
	if palette!=null: return true
	if use_threads and not palette_requested:
		palette_requested=ResourceLoader.load_threaded_request(PALETTE,"PackedScene")==OK
	if palette_requested:
		var status:=ResourceLoader.load_threaded_get_status(PALETTE)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
		if status==ResourceLoader.THREAD_LOAD_LOADED: palette=ResourceLoader.load_threaded_get(PALETTE)
		else: palette=load(PALETTE)
	else:
		palette=load(PALETTE)
	if palette!=null: vegetation.prepare()
	return palette!=null

func build_hub(id:StringName)->void:
	if hubs.has(id) or not MAP.HUBS.has(id): return
	var instance:=HUB.new()
	add_child(instance)
	instance.assemble(city,id,MAP.HUBS[id])
	hubs[id]=instance

func update(at:Vector3,dt:float,travel:=Vector3.ZERO)->void:
	var tick_started:=Time.get_ticks_usec()
	tick_left-=dt
	if tick_left<=0.:
		tick_left=.11
		refresh(at,travel)
	if staged!=null:
		var begin:=Time.get_ticks_usec()
		if staged.step_build():
			var key:Vector2i=staged.cell
			current[key]=staged
			peak_active=maxi(peak_active,current.size())
			loads+=1
			load_latency_peak_ms=maxf(load_latency_peak_ms,(Time.get_ticks_usec()-int(first_requested.get(key,begin)))/1000.)
			first_requested.erase(key)
			staged=null
		build_peak_ms=maxf(build_peak_ms,(Time.get_ticks_usec()-begin)/1000.)
	if staged==null and not desired.is_empty() and current.size()<ACTIVE_LIMIT and prepare_palette():
		for key in desired:
			if current.has(key): continue
			staged=CHUNK.new()
			add_child(staged)
			staged.prepare(city,key,chunk_size,vegetation)
			break
	update_robots(at,dt)
	update_peak_ms=maxf(update_peak_ms,(Time.get_ticks_usec()-tick_started)/1000.)

func refresh(at:Vector3,travel:Vector3)->void:
	var point:=Vector2(at.x,at.z)
	var entering:=MAP.BOUNDS.has_point(point) or MAP.WALK.grow(8.).has_point(point) or (absf(point.x-3.25)<22. and point.y>48. and point.y<73.)
	desired.clear()
	if entering:
		var clamped:=point.clamp(MAP.BOUNDS.position+Vector2.ONE,MAP.BOUNDS.end-Vector2.ONE)
		var middle:=MAP.cell_for(clamped,chunk_size)
		for offset_y in range(-1,2):
			for offset_x in range(-1,2):
				var key:=middle+Vector2i(offset_x,offset_y)
				if MAP.cell_rect(key,chunk_size).size!=Vector2.ZERO: desired.append(key)
		var planar:=Vector2(travel.x,travel.z)
		var predicted:=point
		if planar.length()>8.:
			predicted=point+planar*2.9
			var ahead:=MAP.cell_for(predicted.clamp(MAP.BOUNDS.position+Vector2.ONE,MAP.BOUNDS.end-Vector2.ONE),chunk_size)
			if ahead not in desired and MAP.cell_rect(ahead,chunk_size).has_area():
				desired.append(ahead)
				if not current.has(ahead): forward_requests+=1
		desired.sort_custom(func(a:Vector2i,b:Vector2i):
			var pa:=MAP.cell_rect(a,chunk_size).get_center()
			var pb:=MAP.cell_rect(b,chunk_size).get_center()
			return minf(pa.distance_squared_to(point),pa.distance_squared_to(predicted)*1.20)<minf(pb.distance_squared_to(point),pb.distance_squared_to(predicted)*1.20))
		if MAP.BOUNDS.has_point(point):
			var visit:=MAP.cell_name(middle)
			if not progress.visited.has(visit):
				progress.visited[visit]=true
				visits_dirty=true
	if staged!=null and staged.cell not in desired:
		remove_child(staged)
		staged.queue_free()
		staged=null
	for key in first_requested.keys():
		if key not in desired: first_requested.erase(key)
	for key in desired:
		if not current.has(key) and not first_requested.has(key): first_requested[key]=Time.get_ticks_usec()
	for key in current.keys():
		if not entering or (key not in desired and (current.size()>=ACTIVE_LIMIT-3 or MAP.cell_rect(key,chunk_size).get_center().distance_to(point)>chunk_size*1.80)):
			var old:Node3D=current[key]
			remove_child(old)
			old.queue_free()
			current.erase(key)
			releases+=1
	if entering and prepare_palette():
		for id in MAP.HUBS:
			var door:Vector3=MAP.HUBS[id].door
			var distance:=at.distance_to(door)
			if distance<116.: build_hub(id)
			if not hubs.has(id): continue
			var region:Node3D=hubs[id]
			if distance>HUB_UNLOAD_DISTANCE:
				remove_child(region)
				region.queue_free()
				hubs.erase(id)
			else:
				region.update_near(at,int(progress.hubs.get(id,0)))
	update_encounters(at,entering)

func update_encounters(at:Vector3,entering:bool)->void:
	if city.vehicle_practice or not city.city_combat_enabled(): return
	for id in bots.keys():
		var old:Node3D=bots[id]
		if not entering or old.origin.distance_to(at)>89. or old.defeated:
			if old.defeated:
				progress.encounters[id]=true
				visits_dirty=true
			bots.erase(id)
			old.process_mode=Node.PROCESS_MODE_DISABLED
			old.queue_free()
	for id in hubs:
		if bots.has(id) or progress.encounters.get(id,false): continue
		var door:Vector3=MAP.HUBS[id].door
		var sentry:=door+Vector3(0,0,-14.) if id==&"freight" else door+Vector3(16,0,-2.)
		var distance:=at.distance_to(sentry)
		if distance>=21. and distance<63.: spawn_guard(id,sentry,id!=&"floodline")

	for key:Vector2i in current:
		var field:Vector3=current[key].reserve_at
		if not field.is_finite(): continue
		var id:=MAP.field_key(key)
		if bots.has(id) or progress.encounters.get(id,false): continue
		var sentry:Vector3=field+Vector3(-3.0,0,8.0)
		var distance:=at.distance_to(sentry)
		if distance>=24. and distance<61.: spawn_guard(id,sentry,false)

func field_near(at:Vector3)->StringName:
	for key:Vector2i in current:
		var location:Vector3=current[key].reserve_at
		var id:=MAP.field_key(key)
		if location.is_finite() and not progress.fields.get(id,false) and at.distance_to(location+Vector3.UP*.60)<1.38:
			return id
	return &""

func spawn_guard(id:StringName,sentry:Vector3,ground:bool)->Node3D:
	var survey:bool=city.free_roam and id==&"glassline"
	var bot:Node3D=TITAN.new() if city.free_roam and id==&"freight" else WATCHER.new()
	if survey:
		ground=false
		bot.base_health=125
		bot.callsign="WATCHER / GLASSLINE SURVEY"
	bot.ground=ground
	bot.position=sentry+Vector3.UP*(.04 if ground else 1.37)
	bot.route=PackedVector3Array([bot.position,bot.position+Vector3(-4.1,0,-3.8),bot.position+Vector3(4.8,0,-5.5)])
	bot.pursuit_limits=Rect2(sentry.x-8.,sentry.z-12.,16.,14.)
	if ground:
		# A streamed patrol has its own inset, flat navigation patch.
		var region:=NAV.install(self,[Rect2(sentry.x-5.4,sentry.z-10.2,10.8,10.)])
		bot.tree_exiting.connect(func(): region.queue_free())
	add_child(bot)
	if survey:
		bot.brain.profile.hearing_range=16.
		bot.brain.profile.sight_range=18.
		bot.brain.profile.windup=1.12
		bot.brain.profile.attack_cooldown=2.25
		city.hud.flash("Glassline survey Watcher · use the lab exterior as cover")
	city.bind_robot(bot)
	bot.destroyed.connect(func(): city.salvage_patrol(id))
	if city.free_roam and id==&"freight":
		city.hud.flash("Freightworks Titan · flank its shield or use Suit Pulse")
	bots[id]=bot
	return bot

func update_robots(at:Vector3,dt:float)->void:
	for bot:Node3D in bots.values():
		if bot.defeated: continue
		var near:bool=bot.origin.distance_squared_to(at)<54.*54.
		bot.animator.active=near
		if near: bot.step(dt,city.combat_point(),.78 if city.runner.crouching else 0.)

func closest_robot(at:Vector3)->Node3D:
	var nearest:Node3D
	var distance:=26.
	for bot:Node3D in bots.values():
		if bot.defeated: continue
		var length:=at.distance_to(bot.position)
		if length<distance:
			distance=length
			nearest=bot
	return nearest

func is_inside(at:Vector3)->bool:
	if at.y<-.38 and MAP.UNDERPASS.has_point(Vector2(at.x,at.z)): return true
	for hub:Node3D in hubs.values():
		if hub.footprint.has_point(Vector2(at.x,at.z)) and at.y<4.: return true
	return false
