extends RefCounted

const SOURCE=preload("res://assets/marine.glb")

# Supplemental stances sampled from the licensed skeleton's own locomotion.
static func install(player:AnimationPlayer,skeleton:Skeleton3D=null,adapt_axes:=false) -> void:
	var corrections:Dictionary={}
	if adapt_axes:
		var reference:=SOURCE.instantiate()
		var original:Skeleton3D=reference.find_children("*","Skeleton3D",true,false).front()
		for index in skeleton.get_bone_count():
			var name:=skeleton.get_bone_name(index)
			var source:=original.find_bone(name)
			if source<0: continue
			var native_axes:=skeleton.get_bone_global_rest(index).basis.orthonormalized()
			var original_axes:=original.get_bone_global_rest(source).basis.orthonormalized()
			corrections[name]=native_axes.transposed()*original_axes
		reference.free()
	var clips := AnimationLibrary.new()
	var walk := player.get_animation("walk")
	for name in ["idle","crouch","airborne","land","dodge","hit","aim","hold","fire","reload","turn","pickup","slide","climb","vault","cloak","melee"]:
		var pose := Animation.new()
		pose.length=2.5 if name=="idle" else .38 if name=="melee" else 1.0
		pose.loop_mode=Animation.LOOP_LINEAR
		for source in range(walk.get_track_count()):
			var type := walk.track_get_type(source)
			if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D: continue
			var dst := pose.add_track(type)
			pose.track_set_path(dst,walk.track_get_path(source))
			var samples:Dictionary={"idle":.14,"crouch":.08,"airborne":.34,"land":.29,"dodge":.41,"hit":.20,"aim":.14,"hold":.14,"fire":.14,"reload":.14,"turn":.05,"pickup":.14,"slide":.41,"climb":.34,"vault":.29,"cloak":.14,"melee":.14}
			var time:float=samples[name]
			if type == Animation.TYPE_ROTATION_3D:
				var rotation := walk.rotation_track_interpolate(source,time)
				var bone:=String(walk.track_get_path(source)).get_slice(":",1)
				var axes:Basis=corrections.get(bone,Basis.IDENTITY)
				if name in ["aim","hold","fire","reload","pickup"] and bone=="RightArm":
					rotation*=Quaternion(axes*Vector3.FORWARD,-.37 if name=="hold" else -.48)
				if name in ["aim","hold","fire","reload","pickup"] and bone=="RightForeArm":
					rotation*=Quaternion(axes*Vector3.UP,-.48)
				pose.rotation_track_insert_key(dst,0.,rotation)
				if name=="melee" and bone in ["RightArm","RightForeArm","Spine"]:
					var swing:float=.86 if bone=="RightArm" else .54 if bone=="RightForeArm" else .26
					pose.rotation_track_insert_key(dst,.10,rotation*Quaternion(axes*Vector3.UP,-swing*.55))
					pose.rotation_track_insert_key(dst,.19,rotation*Quaternion(axes*Vector3.UP,swing))
					pose.rotation_track_insert_key(dst,.30,rotation*Quaternion(axes*Vector3.UP,swing*.18))
				if name=="cloak" and bone in ["LeftForeArm","LeftArm"]:
					pose.rotation_track_insert_key(dst,.20,rotation*Quaternion(axes*Vector3.RIGHT,.37))
					pose.rotation_track_insert_key(dst,.48,rotation*Quaternion(axes*Vector3.RIGHT,.24))
				if bone=="Spine02" and name=="crouch":
					pose.rotation_track_insert_key(dst,.50,rotation*Quaternion(axes*Vector3.RIGHT,.17))
				if bone in ["RightArm","Spine"] and name=="pickup":
					pose.rotation_track_insert_key(dst,.19,rotation*Quaternion(axes*Vector3.RIGHT,.26))
					pose.rotation_track_insert_key(dst,.44,rotation)
				if bone=="LeftArm" and name in ["aim","reload"]:
					pose.rotation_track_insert_key(dst,.12,rotation*Quaternion(axes*Vector3.FORWARD,.34))
					pose.rotation_track_insert_key(dst,.68,rotation*Quaternion(axes*Vector3.FORWARD,.34))
				if name=="fire" and bone in ["Spine","RightForeArm","LeftShoulder"]:
					var impulse:float=.08 if bone=="Spine" else -.19
					pose.rotation_track_insert_key(dst,.055,rotation*Quaternion(axes*Vector3.RIGHT,impulse))
					pose.rotation_track_insert_key(dst,.19,rotation)
				if name=="reload" and bone in ["RightForeArm","LeftForeArm","LeftHand","Spine"]:
					var bend:float=.24 if bone=="Spine" else .54 if bone=="RightForeArm" else -.36
					pose.rotation_track_insert_key(dst,.17,rotation*Quaternion(axes*Vector3.RIGHT,bend*.68))
					pose.rotation_track_insert_key(dst,.40,rotation*Quaternion(axes*Vector3.RIGHT,bend))
					pose.rotation_track_insert_key(dst,.63,rotation*Quaternion(axes*Vector3.RIGHT,bend*.84))
					pose.rotation_track_insert_key(dst,.85,rotation*Quaternion(axes*Vector3.RIGHT,bend*.18))
				if bone.contains("Spine") and name=="turn":
					pose.rotation_track_insert_key(dst,.22,rotation*Quaternion(axes*Vector3.UP,.14))
				if bone.contains("Spine") and name in ["land","dodge","hit"]:
					var lean:float={"land":.22,"dodge":.28,"hit":-.20}[name]
					pose.rotation_track_insert_key(dst,.14,rotation*Quaternion(axes*Vector3.RIGHT,lean))
					pose.rotation_track_insert_key(dst,.33,rotation)
				if name in ["slide","climb","vault"]:
					if bone=="Spine02":
						var lean:float={"slide":-.34,"climb":.30,"vault":.48}[name]
						pose.rotation_track_insert_key(dst,.29,rotation*Quaternion(axes*Vector3.RIGHT,lean))
					if name!="slide" and bone in ["LeftArm","RightArm"]:
						pose.rotation_track_insert_key(dst,.28,rotation*Quaternion(axes*Vector3.RIGHT,-.57))
				if name=="idle" and String(walk.track_get_path(source)).get_slice(":",1).contains("Spine"):
					pose.rotation_track_insert_key(dst,1.25,rotation*Quaternion(axes*Vector3.RIGHT,.018))
				pose.rotation_track_insert_key(dst,pose.length,rotation)
			else:
				var offset := walk.position_track_interpolate(source,time)
				pose.position_track_insert_key(dst,0.,offset)
				pose.position_track_insert_key(dst,pose.length,offset)
		clips.add_animation(name,pose)
	var sprint:Animation=player.get_animation("run").duplicate()
	clips.add_animation("sprint",sprint)
	clips.add_animation("aim_walk",armed_gait(walk,clips.get_animation("aim"),false))
	clips.add_animation("aim_back",reverse_gait(clips.get_animation("aim_walk")))
	clips.add_animation("reload_walk",armed_gait(walk,clips.get_animation("reload"),true))
	player.add_animation_library("stance",clips)

static func armed_gait(walk:Animation,upper:Animation,committed:bool) -> Animation:
	var blended:=walk.duplicate() as Animation
	var palette:Dictionary={}
	for index in upper.get_track_count():
		if upper.track_get_type(index)==Animation.TYPE_ROTATION_3D:
			palette[upper.track_get_path(index)]=index
	for track in blended.get_track_count():
		var target:=blended.track_get_path(track)
		var bone:=str(target).get_slice(":",1)
		if not palette.has(target) or not (bone.contains("Arm") or bone.contains("Hand") or bone.contains("Shoulder") or bone.contains("Spine")):
			continue
		if blended.track_get_type(track)!=Animation.TYPE_ROTATION_3D: continue
		var upper_track:int=palette[target]
		var count:=blended.track_get_key_count(track)
		for index in count:
			var at:=blended.track_get_key_time(track,index)
			var source:Quaternion=blended.track_get_key_value(track,index)
			var aim:=upper.rotation_track_interpolate(upper_track,at/blended.length*upper.length)
			var weight:=.36 if bone.contains("Spine") else 1. if committed else .90
			blended.track_set_key_value(track,index,source.slerp(aim,weight))
	return blended


static func reverse_gait(source:Animation) -> Animation:
	var clip:=source.duplicate() as Animation
	for track in clip.get_track_count():
		var count:=clip.track_get_key_count(track)
		for index in floori(count*.5):
			var other:=count-1-index
			var first:Variant=clip.track_get_key_value(track,index)
			clip.track_set_key_value(track,index,clip.track_get_key_value(track,other))
			clip.track_set_key_value(track,other,first)
	return clip
