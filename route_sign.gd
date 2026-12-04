extends Node2D

const OPEN := Color("#ebd29c")
const LOCKED := Color("#d49f7b")
const PANEL := Color("#172a29e8")

var actor: Node2D
var direction := Vector2.RIGHT
var lift := 80.0
var available := true
var interact := false

static func place(room: Node, player: Node2D, at: Vector2, arrow: Vector2,
		press := false, rise := 80.0) -> Node2D:
	var sign := new()
	sign.actor = player
	sign.position = at
	sign.direction = arrow
	sign.interact = press
	sign.lift = rise
	sign.z_index = 8
	room.add_child(sign)
	return sign

func set_access(value: bool) -> void:
	if available != value:
		available = value
		queue_redraw()

func _process(_delta: float) -> void:
	var distance := actor.global_position.distance_to(global_position)
	modulate.a = 1.0 - smoothstep(220.0, 420.0, distance)

func _draw() -> void:
	var center := Vector2(0, -lift)
	var tone := OPEN if available else LOCKED
	draw_circle(center, 18, PANEL, true, -1.0, true)
	draw_arc(center, 17.5, 0, TAU, 30, tone, 1.2, true)
	if not available:
		draw_lock(self, center, tone)
	elif interact:
		draw_hand(self, center, tone)
	else:
		var tip := center + direction * 8.0
		draw_line(center - direction * 8.0, tip, tone, 2.3, true)
		draw_polyline(PackedVector2Array([tip - direction * 6.0 + direction.orthogonal() * 5.0,
			tip, tip - direction * 6.0 - direction.orthogonal() * 5.0]), tone, 2.3, true)
	if interact or not available:
		var tip := center + direction * 26.0
		draw_polyline(PackedVector2Array([tip - direction * 5 + direction.orthogonal() * 4,
			tip, tip - direction * 5 - direction.orthogonal() * 4]), tone, 1.5, true)
	draw_line(center + Vector2(0, 19), center + Vector2(0, 33), Color(tone, 0.6), 1.2, true)

static func draw_hand(item: CanvasItem, at: Vector2, tone: Color) -> void:
	var fingers := PackedVector2Array([Vector2(-7, 1), Vector2(-4, 7), Vector2(5, 7),
		Vector2(8, 2), Vector2(8, -1), Vector2(4, -2), Vector2(1, -2),
		Vector2(1, -9), Vector2(-2, -9), Vector2(-2, 1), Vector2(-5, -2), Vector2(-7, 1)])
	var stroke := PackedVector2Array()
	for point in fingers:
		stroke.append(at + point)
	item.draw_polyline(stroke, tone, 1.6, true)

static func draw_lock(item: CanvasItem, at: Vector2, tone: Color) -> void:
	item.draw_arc(at + Vector2(0, -2), 4, PI, TAU, 14, tone, 1.5, true)
	item.draw_rect(Rect2(at + Vector2(-6, -2), Vector2(12, 9)), tone, false, 1.5)
