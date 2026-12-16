extends RefCounted

# Supplemental stances sampled from the licensed skeleton's own locomotion.
static func install(player: AnimationPlayer) -> void:
	var clips := AnimationLibrary.new()
	var walk := player.get_animation("walk")
	for name in ["idle","crouch","airborne"]:
		var pose := Animation.new()
		pose.length=2.5 if name=="idle" else 1.0
		pose.loop_mode=Animation.LOOP_LINEAR
		for source in range(walk.get_track_count()):
			var type := walk.track_get_type(source)
			if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D: continue
			var dst := pose.add_track(type)
			pose.track_set_path(dst,walk.track_get_path(source))
			var time := .14 if name=="idle" else .34 if name=="airborne" else .08
			if type == Animation.TYPE_ROTATION_3D:
				var rotation := walk.rotation_track_interpolate(source,time)
				pose.rotation_track_insert_key(dst,0.,rotation)
				if name=="idle" and String(walk.track_get_path(source)).get_slice(":",1).contains("Spine"):
					pose.rotation_track_insert_key(dst,1.25,rotation*Quaternion(Vector3.RIGHT,.018))
				pose.rotation_track_insert_key(dst,pose.length,rotation)
			else:
				var offset := walk.position_track_interpolate(source,time)
				pose.position_track_insert_key(dst,0.,offset)
				pose.position_track_insert_key(dst,pose.length,offset)
		clips.add_animation(name,pose)
	player.add_animation_library("stance",clips)
