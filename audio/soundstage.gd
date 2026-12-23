extends Node

const CLIPS := {
	&"melee_swing":"melee_swing",
	&"stalker":"stalker_servo", &"titan":"titan_servo", &"memory":"echo_memory",
	&"boss_score":"guardian_score", &"robot_fire":"robot_fire", &"robot_hit":"robot_hit", &"robot_offline":"robot_offline",
	&"guardian_warning":"guardian_warning", &"guardian_impact":"guardian_impact",
	&"tension":"blackout_rhythm", &"shot_echo":"echo_x1", &"shot_plasma":"inferno",
	&"shot_thunder":"thunder", &"reload":"reload", &"servo":"servo",
	&"vehicle_latch":"vehicle_latch", &"vehicle_brake":"vehicle_brake",
	&"vehicle_impact":"vehicle_impact", &"vehicle_soft_hit":"vehicle_soft_hit", &"vehicle_suspension":"vehicle_suspension", &"vehicle_recover":"vehicle_recover",
	&"music": "night_signal", &"ambience": "air_exchange", &"footstep": "boot",
	&"drone_scan":"drone_scan", &"robot_alert":"robot_alert", &"metal_step":"metal_walk", &"door": "shutter", &"warning": "watcher", &"pulse": "pulse", &"reward": "restored",
}
var streams := {}
var voices: Array[AudioStreamPlayer3D] = []
var next_voice := 0
var events_sent := 0
var can_play := false
var suspended:=false
var score: Dictionary={}
var intensity:=0.
var boss_intensity:=0.
var motor:AudioStreamPlayer
var motors:Dictionary={}
var tire:AudioStreamPlayer
var world_mix:Dictionary={}
const WORLD_CLIPS:={
	&"rain":"meridian_rain", &"interior":"duct_room",
	&"market":"market_transformer", &"residential":"court_wind",
}

func _ready() -> void:
	can_play=DisplayServer.get_name()!="headless"
	for bus in [&"Music",&"Ambience",&"Effects"]:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	for cue in CLIPS:
		streams[cue]=load("res://assets/audio/"+CLIPS[cue]+".wav")
		if can_play and cue in [&"music",&"ambience",&"tension",&"boss_score"]:
			var wav: AudioStreamWAV=streams[cue].duplicate()
			wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
			wav.loop_end=int(wav.get_length()*wav.mix_rate)
			var player:=AudioStreamPlayer.new()
			player.stream=wav
			player.bus=&"Ambience" if cue==&"ambience" else &"Music"
			if cue!=&"ambience": score[cue]=player
			if cue in [&"tension",&"boss_score"]: player.volume_db=-70.
			add_child(player)
			player.play()
	if can_play:
		for cue in WORLD_CLIPS:
			var bed:=AudioStreamPlayer.new()
			var loop:AudioStreamWAV=load("res://assets/audio/"+WORLD_CLIPS[cue]+".wav")
			loop=loop.duplicate()
			loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
			loop.loop_end=int(loop.get_length()*loop.mix_rate)
			bed.stream=loop
			bed.bus=&"Ambience"
			bed.volume_linear=.0001
			add_child(bed)
			bed.play()
			world_mix[cue]=bed
	if can_play:
		motor=AudioStreamPlayer.new()
		for id in [&"bike",&"suv"]:
			var path:="res://assets/audio/vehicle_motor.wav" if id==&"bike" else "res://assets/audio/vehicle_motor_suv.wav"
			var loop:AudioStreamWAV=load(path).duplicate()
			loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
			loop.loop_end=int(loop.get_length()*loop.mix_rate)
			motors[id]=loop
		motor.bus=&"Effects"
		add_child(motor)
		tire=AudioStreamPlayer.new()
		var road_noise:AudioStreamWAV=load("res://assets/audio/vehicle_tire.wav")
		road_noise=road_noise.duplicate()
		road_noise.loop_mode=AudioStreamWAV.LOOP_FORWARD
		road_noise.loop_end=int(road_noise.get_length()*road_noise.mix_rate)
		tire.stream=road_noise
		tire.bus=&"Effects"
		add_child(tire)
	for index in range((6 if OS.has_feature("mobile") else 8) if can_play else 0):
		var voice:=AudioStreamPlayer3D.new()
		voice.bus=&"Effects"
		voice.unit_size=2.2
		voice.max_distance=23.
		add_child(voice)
		voices.append(voice)

func volume(bus: StringName,value: float) -> void:
	var index:=AudioServer.get_bus_index(bus)
	if index<0: return
	AudioServer.set_bus_mute(index,value<=0.)
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(.001,value)))

func play_at(cue: StringName, at: Vector3) -> void:
	if not streams.has(cue): return
	events_sent+=1
	if suspended or voices.is_empty(): return
	var voice:=voices[next_voice]
	next_voice=(next_voice+1)%voices.size()
	voice.stop()
	voice.stream=streams[cue]
	voice.global_position=at
	voice.play()


func set_suspended(paused:bool) -> void:
	if suspended==paused: return
	suspended=paused
	for node in get_children():
		if node is AudioStreamPlayer: node.stream_paused=paused
		elif node is AudioStreamPlayer3D and paused: node.stop()
	if paused: update_motor(0.,0.,false)

func set_combat(active:bool,dt:float,boss:=false) -> void:
	intensity=move_toward(intensity,1. if active else 0.,dt*.64)
	boss_intensity=move_toward(boss_intensity,1. if boss else 0.,dt*.74)
	if score.has(&"music"):
		score[&"music"].volume_db=linear_to_db(maxf(.0004,(1.-intensity)*(1.-boss_intensity)))
		score[&"tension"].volume_db=linear_to_db(maxf(.0004,intensity*(1.-boss_intensity)))
		score[&"boss_score"].volume_db=linear_to_db(maxf(.0004,boss_intensity))


func set_world(zone:StringName, weather:int, indoors:bool, dt:float) -> void:
	for cue in world_mix:
		var bed:AudioStreamPlayer=world_mix[cue]
		var gain:=0.
		match cue:
			&"rain": gain=.65 if weather==1 and not indoors else 0.
			&"interior": gain=.43 if indoors else 0.
			_: gain=.51 if zone==cue and not indoors else 0.
		bed.volume_linear=move_toward(bed.volume_linear,gain,dt*.42)


func update_motor(kph:float,throttle:float,running:bool,vehicle:=&"bike")->void:
	if motor==null: return
	if not running:
		motor.stop()
		tire.stop()
		return
	if motor.stream!=motors[vehicle]: motor.stream=motors[vehicle]
	if not motor.playing: motor.play()
	if not tire.playing: tire.play()
	tire.pitch_scale=.65+kph*.009
	tire.volume_db=linear_to_db(maxf(.0001,minf(.23,kph*.0022)))
	var bike:=vehicle==&"bike"
	motor.pitch_scale=(.81 if bike else .56)+kph*(.0125 if bike else .0082)+throttle*(.29 if bike else .19)
	motor.volume_db=linear_to_db((.078 if bike else .086)+kph*.0011+throttle*.075)
