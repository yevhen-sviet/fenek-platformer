extends Node2D

const OWL_ART = preload("res://art/shop-owl.png")
const WAKE_RADIUS := 118.0
const SLEEP_RADIUS := 153.0
const SLEEP_DELAY := 0.85
const REST_COLOR := Color(0.35, 0.31, 0.29)
const AWAKE_COLOR := Color(0.81, 0.73, 0.60)
const EYE_CENTRES := [Vector2(-7.4, 0.45), Vector2(8.95, 0.45)]

var asleep: Sprite2D
var awake: Node2D
var head: Node2D
var pupils: Array[Polygon2D] = []
var wants_awake := false
var visible_awake := 0.0
var away_time := 0.0
var breathing := 0.0
var gaze := Vector2.ZERO

func _ready() -> void:
	asleep = _part(self, Rect2(46, 39, 614, 653), Vector2(41, 43), Vector2(7, -21))
	asleep.modulate = REST_COLOR
	awake = Node2D.new()
	awake.modulate = Color(AWAKE_COLOR, 0.0)
	add_child(awake)
	_part(awake, Rect2(800, 140, 592, 565), Vector2(40, 37), Vector2(0, -18))
	head = Node2D.new()
	awake.add_child(head)
	head.position = Vector2(0, -35)
	_part(head, Rect2(1504, 94, 630, 550), Vector2(47, 41), Vector2.ZERO)
	for centre in EYE_CENTRES:
		var iris_patch := _disc(head, 1.15, Color("#cfa34d"))
		iris_patch.position = centre
		var pupil := _disc(head, 1.65, Color("#211611"))
		pupil.position = centre
		_disc(pupil, 0.47, Color("#f1ddb1")).position = Vector2(-0.49, -0.57)
		pupils.append(pupil)

func follow_fennec(target_feet: Vector2, shop_entrance: Vector2, delta: float, point_east := false) -> void:
	var distance := target_feet.distance_to(shop_entrance)
	if distance < WAKE_RADIUS:
		wants_awake = true
		away_time = 0.0
	elif distance > SLEEP_RADIUS:
		away_time += delta
		if away_time >= SLEEP_DELAY:
			wants_awake = false
	else:
		away_time = 0.0

	visible_awake = move_toward(visible_awake, 1.0 if wants_awake else 0.0, delta * 2.8)
	var blend := smoothstep(0.0, 1.0, visible_awake)
	breathing += delta * 2.0
	asleep.modulate.a = 1.0 - blend
	asleep.position.y = -21.0 + sin(breathing) * 0.75
	awake.modulate.a = blend
	awake.position.y = lerpf(5.0, 0.0, blend)

	var direction := target_feet + Vector2(0, -28) - (global_position + Vector2(0, -35))
	var desired := Vector2(clampf(direction.x / 96.0, -1.0, 1.0),
		clampf(direction.y / 115.0, -0.75, 0.75)) if wants_awake else Vector2.ZERO
	if point_east and wants_awake:
		desired = Vector2(1.0, 0.12)
	gaze = gaze.lerp(desired, minf(delta * 9.0, 1.0))
	head.position = Vector2(gaze.x * 5.5, -35.0 + gaze.y * 2.0)
	head.rotation = gaze.x * 0.15
	head.scale.x = 1.0 - absf(gaze.x) * 0.10
	for index in pupils.size():
		pupils[index].position = EYE_CENTRES[index] + Vector2(gaze.x * 2.0, gaze.y * 1.7)

func _part(parent: Node, region: Rect2, size: Vector2, centre: Vector2) -> Sprite2D:
	var texture := AtlasTexture.new()
	texture.atlas = OWL_ART
	texture.region = region
	texture.filter_clip = true
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.scale = size / region.size
	sprite.position = centre
	parent.add_child(sprite)
	return sprite

func _disc(parent: Node, radius: float, color: Color) -> Polygon2D:
	var disk := Polygon2D.new()
	var perimeter := PackedVector2Array()
	for step in 12:
		perimeter.append(Vector2.from_angle(TAU * step / 12.0) * radius)
	disk.polygon = perimeter
	disk.color = color
	parent.add_child(disk)
	return disk
