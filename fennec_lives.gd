extends Node2D

const FACE := [
	Vector2(-12, -3), Vector2(-14, -17), Vector2(-11, -20), Vector2(-4, -11),
	Vector2(4, -11), Vector2(11, -20), Vector2(14, -17), Vector2(12, -3),
	Vector2(10, 4), Vector2(0, 10), Vector2(-10, 4)
]
const EAR := [Vector2(7, -11), Vector2(11, -16), Vector2(10, -6)]
const CHEEKS := [Vector2(-10, 1), Vector2(-4, 1), Vector2(0, 4), Vector2(4, 1),
	Vector2(10, 1), Vector2(8, 5), Vector2(0, 10), Vector2(-8, 5)]

var lives := 3

func show_lives(count: int) -> void:
	lives = count
	queue_redraw()

func _draw() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#152524eb")
	panel.set_corner_radius_all(8)
	draw_style_box(panel, Rect2(18, 12, 108, 38))
	for index in 3:
		draw_set_transform(Vector2(38 + index * 34, 36), 0.0, Vector2.ONE * 0.88)
		_draw_head(index < lives)
	draw_set_transform(Vector2.ZERO)

func _draw_head(full: bool) -> void:
	var outline := PackedVector2Array(FACE)
	outline.append(FACE[0])
	draw_colored_polygon(PackedVector2Array(FACE), Color("#e38645") if full else Color("#374545"))
	draw_polyline(outline, Color("#f3b474") if full else Color("#657575"), 1.25, true)
	var inner := Color("#a24c33") if full else Color("#546262")
	for side: float in [-1.0, 1.0]:
		var ear := PackedVector2Array()
		for vertex in EAR:
			ear.append(Vector2(vertex.x * side, vertex.y))
		draw_colored_polygon(ear, inner)
		draw_circle(Vector2(4.5 * side, -1.0), 1.3, Color("#2a211e"), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array(CHEEKS), Color("#fff1da") if full else Color("#576565"))
	draw_circle(Vector2(0, 4), 1.9, Color("#362927"), true, -1.0, true)
