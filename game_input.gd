extends RefCounted

const ACTIONS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"crouch": [KEY_S, KEY_DOWN],
	"interact": [KEY_E],
	"respawn": [KEY_R],
	"sprint": [KEY_SHIFT],
	"bite": [KEY_F],
	"toggle_hero_model": [KEY_F3],
	"toggle_world_volume": [KEY_F4],
	"toggle_audio": [KEY_M],
	"shop_close": [KEY_ESCAPE],
	"shop_1": [KEY_1],
	"shop_2": [KEY_2],
	"shop_3": [KEY_3],
	"shop_4": [KEY_4],
	"roar": [KEY_Q]
}

const PAD_BUTTONS := {
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"jump": [JOY_BUTTON_A],
	"crouch": [JOY_BUTTON_DPAD_DOWN],
	"interact": [JOY_BUTTON_Y],
	"respawn": [JOY_BUTTON_BACK],
	"sprint": [JOY_BUTTON_RIGHT_SHOULDER],
	"bite": [JOY_BUTTON_X],
	"roar": [JOY_BUTTON_LEFT_SHOULDER],
	"shop_close": [JOY_BUTTON_B],
	"ui_accept": [JOY_BUTTON_A],
	"ui_up": [JOY_BUTTON_DPAD_UP],
	"ui_down": [JOY_BUTTON_DPAD_DOWN]
}

const PAD_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"crouch": [JOY_AXIS_LEFT_Y, 1.0],
	"sprint": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"ui_up": [JOY_AXIS_LEFT_Y, -1.0],
	"ui_down": [JOY_AXIS_LEFT_Y, 1.0]
}

static func register() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.30)
		for key in ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)

	for action in PAD_BUTTONS:
		for button in PAD_BUTTONS[action]:
			var event := InputEventJoypadButton.new()
			event.device = -1
			event.button_index = button
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	for action in PAD_AXES:
		var event := InputEventJoypadMotion.new()
		event.device = -1
		event.axis = PAD_AXES[action][0]
		event.axis_value = PAD_AXES[action][1]
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)