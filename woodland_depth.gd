extends Node2D

const CAMERA_Y := 250.0
const TRUNKS = preload("res://art/parallax-trunks.png")
const ROOTS = preload("res://art/parallax-roots.png")
const CANOPY = preload("res://art/parallax-canopy.png")
const FERNS = preload("res://art/fern-framing.png")
const LEAF := [
	Vector2(-7, 0), Vector2(-4, -1), Vector2(-5, -4), Vector2(-2, -3),
	Vector2(0, -6), Vector2(3, -3), Vector2(6, -2), Vector2(8, 0),
	Vector2(5, 2), Vector2(1, 4), Vector2(-2, 2), Vector2(-5, 2)
]

var far_trees: Node2D
var near_roots: Node2D
var front: Node2D
var near_bank: Node2D
var hanging: Array[Sprite2D] = []
var owl_ferns: Array[Sprite2D] = []
var drifters: Array[Polygon2D] = []
var extent := 0.0

func build(flooded: bool, world_width: float) -> void:
	extent = world_width
	far_trees = _layer(-17)
	near_roots = _layer(-12)
	front = _layer(4)
	near_bank = _layer(5)

	if flooded:
		_place(far_trees, TRUNKS, Rect2(85, -123, 435, 618), Color(0.61, 0.79, 0.82, 0.56))
		_place(far_trees, TRUNKS, Rect2(977, -120, 420, 610), Color(0.65, 0.81, 0.83, 0.47), true)
		_place(near_roots, ROOTS, Rect2(-170, 321, 490, 180), Color(0.64, 0.79, 0.78, 0.85))
		_place(near_roots, ROOTS, Rect2(1330, 360, 582, 184), Color(0.57, 0.71, 0.72, 0.69), true)
		_place(front, FERNS, Rect2(-128, 383, 231, 173), Color("#81928a"))
		_place(front, FERNS, Rect2(745, 481, 270, 93), Color("#81928a"), true)
		_place(front, FERNS, Rect2(1510, 490, 257, 82), Color("#798880"))
	else:
		_place(far_trees, TRUNKS, Rect2(-126, -158, 385, 665), Color(0.54, 0.75, 0.78, 0.67))
		_place(far_trees, TRUNKS, Rect2(580, -177, 456, 701), Color(0.62, 0.81, 0.85, 0.55), true)
		_place(far_trees, TRUNKS, Rect2(1470, -147, 465, 685), Color(0.57, 0.77, 0.78, 0.60))
		_place(near_roots, ROOTS, Rect2(570, 391, 553, 181), Color(0.64, 0.79, 0.78, 0.80), true)
		_place(near_roots, ROOTS, Rect2(1580, 342, 670, 231), Color(0.59, 0.75, 0.74, 0.70))
		_place(front, FERNS, Rect2(-146, 418, 240, 161), Color("#829287"))
		owl_ferns.append(_place(front, FERNS, Rect2(226, 493, 250, 103), Color("#687e75"), true))
		owl_ferns.append(_place(front, FERNS, Rect2(507, 500, 198, 83), Color("#788d75")))
		_place(front, FERNS, Rect2(675, 472, 249, 100), Color("#84958b"))
		_place(front, FERNS, Rect2(1190, 486, 236, 93), Color("#829386"), true)
		_place(front, FERNS, Rect2(1715, 489, 273, 88), Color("#7d9084"))
		_place(front, FERNS, Rect2(2353, 481, 275, 97), Color("#829589"), true)

	for index in range(0, int(world_width), 760):
		var x := float(index)
		var y := 470.0 + fposmod(x * 0.183, 41.0)
		var tint := Color("#405f56") if flooded else Color("#4c6251")
		_place(near_bank, ROOTS, Rect2(x - 104, y, 229, 108), Color(tint, 0.88), index % 1520 == 0)
		_place(near_bank, FERNS, Rect2(x + 65, y - 11, 140, 96), Color(tint, 0.82), index % 1520 != 0)

	hanging.append(_place(front, CANOPY, Rect2(-174, -83, 740, 238), Color("#7a8a86")))
	hanging.append(_place(front, CANOPY, Rect2(610, -119, 747, 228), Color("#82928a"), true))
	hanging.append(_place(front, CANOPY, Rect2(1512, -105, 650, 191), Color("#798783")))
	hanging.append(_place(front, CANOPY, Rect2(2260, -104, 650, 205), Color("#819088"), true))
	for index in 12:
		var leaf := Polygon2D.new()
		leaf.polygon = PackedVector2Array(LEAF)
		leaf.color = Color(0.56, 0.34 + 0.02 * (index % 4), 0.19, 0.60)
		front.add_child(leaf)
		drifters.append(leaf)

func follow(camera_x: float, seconds: float) -> void:
	var travel := camera_x - 480.0
	far_trees.position.x = travel * 0.39
	near_roots.position.x = travel * 0.19
	front.position.x = -travel * 0.24
	near_bank.position.x = -travel * 0.38
	for index in owl_ferns.size():
		owl_ferns[index].rotation = sin(seconds * 0.88 + index * 1.8) * 0.035
	for index in hanging.size():
		hanging[index].rotation = sin(seconds * 0.53 + index * 1.7) * 0.013
	for index in drifters.size():
		var age := fposmod(seconds * (0.10 + 0.015 * (index % 3)) + index * 0.271, 1.0)
		var drift := seconds * 0.95 + index * 2.4
		var leaf := drifters[index]
		leaf.position = Vector2(fposmod(index * 271.0 + age * 109.0, extent + 160.0) - 55.0,
			-45.0 + age * 560.0 + sin(drift) * 15.0)
		leaf.rotation = sin(drift) * 0.9 + cos(age * TAU) * 0.35
		leaf.scale = Vector2(0.60 + absf(cos(drift)) * 0.36, 0.76)
		leaf.modulate.a = smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.82, 1.0, age))

func _layer(order: int) -> Node2D:
	var layer := Node2D.new()
	layer.z_index = order
	add_child(layer)
	return layer

func _place(parent: Node2D, art: Texture2D, box: Rect2, tint: Color, mirror := false) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.position = box.get_center()
	sprite.scale = box.size / art.get_size()
	sprite.modulate = tint
	sprite.flip_h = mirror
	parent.add_child(sprite)
	return sprite
