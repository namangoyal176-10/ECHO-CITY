extends RefCounted

# Supplemental stances sampled from the licensed skeleton's own locomotion.
static func install(player: AnimationPlayer) -> void:
	var clips := AnimationLibrary.new()
	var walk := player.get_animation("walk")
	for name in ["idle","crouch","airborne","land","dodge","hit","aim","hold","fire","reload","turn","pickup","slide","climb","vault"]:
		var pose := Animation.new()
		pose.length=2.5 if name=="idle" else 1.0
		pose.loop_mode=Animation.LOOP_LINEAR
		for source in range(walk.get_track_count()):
			var type := walk.track_get_type(source)
			if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D: continue
			var dst := pose.add_track(type)
			pose.track_set_path(dst,walk.track_get_path(source))
			var samples:Dictionary={"idle":.14,"crouch":.08,"airborne":.34,"land":.29,"dodge":.41,"hit":.20,"aim":.14,"hold":.14,"fire":.14,"reload":.14,"turn":.05,"pickup":.14,"slide":.41,"climb":.34,"vault":.29}
			var time:float=samples[name]
			if type == Animation.TYPE_ROTATION_3D:
				var rotation := walk.rotation_track_interpolate(source,time)
				var bone:=String(walk.track_get_path(source)).get_slice(":",1)
				if name in ["aim","hold","fire","reload","pickup"] and bone=="RightArm":
					rotation*=Quaternion(Vector3.FORWARD,-.37 if name=="hold" else -.48)
				if name in ["aim","hold","fire","reload","pickup"] and bone=="RightForeArm":
					rotation*=Quaternion(Vector3.UP,-.48)
				pose.rotation_track_insert_key(dst,0.,rotation)
				if bone in ["RightArm","Spine"] and name=="pickup":
					pose.rotation_track_insert_key(dst,.19,rotation*Quaternion(Vector3.RIGHT,.26))
					pose.rotation_track_insert_key(dst,.44,rotation)
				if bone=="LeftArm" and name in ["aim","reload"]:
					pose.rotation_track_insert_key(dst,.12,rotation*Quaternion(Vector3.FORWARD,.34))
					pose.rotation_track_insert_key(dst,.68,rotation*Quaternion(Vector3.FORWARD,.34))
				if bone=="RightForeArm" and name in ["fire","reload"]:
					pose.rotation_track_insert_key(dst,.12,rotation*Quaternion(Vector3.RIGHT,.30 if name=="reload" else -.12))
					pose.rotation_track_insert_key(dst,.31,rotation)
				if bone.contains("Spine") and name=="turn":
					pose.rotation_track_insert_key(dst,.22,rotation*Quaternion(Vector3.UP,.14))
				if bone.contains("Spine") and name in ["land","dodge","hit"]:
					var lean:float={"land":.22,"dodge":.28,"hit":-.20}[name]
					pose.rotation_track_insert_key(dst,.14,rotation*Quaternion(Vector3.RIGHT,lean))
					pose.rotation_track_insert_key(dst,.33,rotation)
				if name in ["slide","climb","vault"]:
					if bone=="Spine02":
						var lean:float={"slide":-.34,"climb":.30,"vault":.48}[name]
						pose.rotation_track_insert_key(dst,.29,rotation*Quaternion(Vector3.RIGHT,lean))
					if name!="slide" and bone in ["LeftArm","RightArm"]:
						pose.rotation_track_insert_key(dst,.28,rotation*Quaternion(Vector3.RIGHT,-.57))
				if name=="idle" and String(walk.track_get_path(source)).get_slice(":",1).contains("Spine"):
					pose.rotation_track_insert_key(dst,1.25,rotation*Quaternion(Vector3.RIGHT,.018))
				pose.rotation_track_insert_key(dst,pose.length,rotation)
			else:
				var offset := walk.position_track_interpolate(source,time)
				pose.position_track_insert_key(dst,0.,offset)
				pose.position_track_insert_key(dst,pose.length,offset)
		clips.add_animation(name,pose)
	var sprint:Animation=player.get_animation("run").duplicate()
	clips.add_animation("sprint",sprint)
	player.add_animation_library("stance",clips)
