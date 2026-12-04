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

static func register() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
