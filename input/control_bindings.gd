extends RefCounted

static func install() -> void:
	var keys := {
		&"move_left": KEY_A, &"move_right": KEY_D, &"move_up": KEY_W, &"move_down": KEY_S,
		&"sprint": KEY_SHIFT, &"walk": KEY_ALT, &"jump": KEY_SPACE, &"crouch": KEY_C, &"pause": KEY_ESCAPE,
		&"melee": KEY_F, &"pulse": KEY_Q, &"interact": KEY_E, &"settings": KEY_F2, &"reload": KEY_R, &"scan":KEY_X, &"shield":KEY_G, &"guard_shield":KEY_B, &"dodge": KEY_V, &"fullscreen": KEY_F11, &"enemy":KEY_T, &"log":KEY_J, &"field_cell":KEY_H, &"map":KEY_M, &"weather":KEY_F6,
	}
	for action in keys:
		if InputMap.has_action(action): continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode=keys[action]
		InputMap.action_add_event(action,event)
	for action in [&"fire",&"aim"]:
		if InputMap.has_action(action): continue
		InputMap.add_action(action)
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT if action==&"fire" else MOUSE_BUTTON_RIGHT
		InputMap.action_add_event(action,mouse)
