extends RefCounted

const SOIL = preload("res://art/woodland-soil.png")
const EDGE = preload("res://art/woodland-edge.png")
const EDGE_BOTTOM := 620.0

static func build(parent: Node2D, skyline: PackedVector2Array, tint: Color, surface := "ground") -> void:
	var shape := skyline.duplicate()
	shape.append(Vector2(skyline[-1].x - 16.0, EDGE_BOTTOM))
	shape.append(Vector2(skyline[0].x + 16.0, EDGE_BOTTOM))
	var body := StaticBody2D.new()
	body.set_meta("footstep_surface", surface)
	var solid := CollisionPolygon2D.new()
	solid.polygon = shape
	body.add_child(solid)
	parent.add_child(body)

	var earth := Polygon2D.new()
	earth.polygon = shape
	earth.texture = SOIL
	earth.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	earth.color = tint
	var texture_points := PackedVector2Array()
	for point in shape:
		texture_points.append(point * 4.1)
	earth.uv = texture_points
	body.add_child(earth)

	var edge_texture := AtlasTexture.new()
	edge_texture.atlas = EDGE
	edge_texture.region = Rect2(24, 305, 2130, 105)
	edge_texture.filter_clip = true
	for index in range(skyline.size() - 1):
		var a := skyline[index]
		var b := skyline[index + 1]
		var span := b - a
		var lip := Sprite2D.new()
		lip.texture = edge_texture
		lip.position = (a + b) * 0.5 + Vector2(0, -2)
		lip.rotation = span.angle()
		lip.scale = Vector2((span.length() + 10.0) / edge_texture.get_width(),
			14.0 / edge_texture.get_height())
		lip.flip_h = index % 2 == 1
		lip.modulate = tint.lightened(0.16)
		body.add_child(lip)
