extends RefCounted

const FADE_TIME := 0.21
const FADE_COLOR := Color("#172728")
const FADE_META := &"trail_fade_in"

static func enter(room: Node) -> void:
	if not room.get_tree().has_meta(FADE_META):
		return
	room.get_tree().remove_meta(FADE_META)
	var veil := _veil(room, 1.0)
	var fade := room.create_tween()
	fade.tween_property(veil, "color:a", 0.0, FADE_TIME)
	fade.tween_callback(veil.get_parent().queue_free)

static func travel(room: Node, destination: String, arrival: StringName) -> void:
	var veil := _veil(room, 0.0)
	var fade := room.create_tween()
	fade.tween_property(veil, "color:a", 1.0, FADE_TIME)
	await fade.finished
	var tree := room.get_tree()
	tree.set_meta(arrival, true)
	tree.set_meta(FADE_META, true)
	var result := tree.change_scene_to_file(destination)
	if result != OK:
		tree.remove_meta(arrival)
		tree.remove_meta(FADE_META)
		veil.get_parent().queue_free()
		push_error("Trail could not load %s: %s" % [destination, error_string(result)])

static func _veil(room: Node, opacity: float) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.layer = 20
	room.add_child(layer)
	var veil := ColorRect.new()
	veil.color = Color(FADE_COLOR, opacity)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return veil
