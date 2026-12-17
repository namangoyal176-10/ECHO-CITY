extends Node

const CLIPS := {
	&"tension":"blackout_rhythm", &"shot_echo":"echo_x1", &"shot_plasma":"inferno",
	&"shot_thunder":"thunder", &"reload":"reload", &"servo":"servo",
	&"music": "night_signal", &"ambience": "air_exchange", &"footstep": "boot",
	&"drone_scan":"drone_scan", &"robot_alert":"robot_alert", &"metal_step":"metal_walk", &"door": "shutter", &"warning": "watcher", &"pulse": "pulse", &"reward": "restored",
}
var streams := {}
var voices: Array[AudioStreamPlayer3D] = []
var next_voice := 0
var events_sent := 0
var can_play := false
var score: Dictionary={}
var intensity:=0.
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
		if can_play and cue in [&"music",&"ambience",&"tension"]:
			var wav: AudioStreamWAV=streams[cue].duplicate()
			wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
			wav.loop_end=int(wav.get_length()*wav.mix_rate)
			var player:=AudioStreamPlayer.new()
			player.stream=wav
			player.bus=&"Ambience" if cue==&"ambience" else &"Music"
			if cue!=&"ambience": score[cue]=player
			if cue==&"tension": player.volume_db=-70.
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
	for index in range(8 if can_play else 0):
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
	if voices.is_empty(): return
	var voice:=voices[next_voice]
	next_voice=(next_voice+1)%voices.size()
	voice.stop()
	voice.stream=streams[cue]
	voice.global_position=at
	voice.play()


func set_combat(active:bool,dt:float) -> void:
	intensity=move_toward(intensity,1. if active else 0.,dt*.64)
	if score.has(&"music"):
		score[&"music"].volume_db=linear_to_db(maxf(.0004,1.-intensity))
		score[&"tension"].volume_db=linear_to_db(maxf(.0004,intensity))


func set_world(zone:StringName, weather:int, indoors:bool, dt:float) -> void:
	for cue in world_mix:
		var bed:AudioStreamPlayer=world_mix[cue]
		var gain:=0.
		match cue:
			&"rain": gain=.65 if weather==1 and not indoors else 0.
			&"interior": gain=.43 if indoors else 0.
			_: gain=.51 if zone==cue and not indoors else 0.
		bed.volume_linear=move_toward(bed.volume_linear,gain,dt*.42)
