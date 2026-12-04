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

static func drop(room: Node, destination: String, velocity: Vector2, facing: float) -> void:
	var tree := room.get_tree()
	tree.set_meta(&"trail_drop_velocity", Vector2(clampf(velocity.x, -135.0, 135.0), clampf(velocity.y, 240.0, 640.0)))
	tree.set_meta(&"trail_drop_facing", facing)
	tree.call_deferred("change_scene_to_file", destination)

static func arrive_below(fox: CharacterBody2D, spawn: Vector2) -> void:
	var tree := fox.get_tree()
	if not tree.has_meta(&"trail_drop_velocity"):
		return
	var velocity: Vector2 = tree.get_meta(&"trail_drop_velocity")
	var facing: float = tree.get_meta(&"trail_drop_facing")
	tree.remove_meta(&"trail_drop_velocity")
	tree.remove_meta(&"trail_drop_facing")
	fox.respawn(Vector2(spawn.x, -34))
	fox.facing = facing
	fox.velocity = velocity

static func mark_shaft(room: Node, center: Vector2, floor_y: float) -> Node2D:
	var marks := Node2D.new()
	marks.position = center
	marks.z_index = -1
	room.add_child(marks)
	var rock := Polygon2D.new()
	rock.polygon = PackedVector2Array([Vector2(-32, 1), Vector2(-14, 14), Vector2(17, 8),
		Vector2(33, 0), Vector2(28, floor_y), Vector2(-22, floor_y)])
	rock.color = Color("#132b2c")
	marks.add_child(rock)
	for index in 5:
		var spark := Polygon2D.new()
		var at := Vector2(-18 + fposmod(index * 19.0, 39.0), 13 + index * 17)
		spark.polygon = PackedVector2Array([at + Vector2(0, -2), at + Vector2(2, 0),
			at + Vector2(0, 2), at + Vector2(-2, 0)])
		spark.color = Color(0.68, 0.83, 0.61, 0.72 - index * 0.1)
		marks.add_child(spark)
	return marks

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
