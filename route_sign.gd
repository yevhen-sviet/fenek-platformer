extends Node2D

const OPEN := Color("#ebd29c")
const LOCKED := Color("#d49f7b")
const PANEL := Color("#172a29e8")

var actor: Node2D
var direction := Vector2.RIGHT
var lift := 80.0
var available := true
var interact := false

static func place(room: Node, player: Node2D, at: Vector2, heading: Vector2,
		press := false, rise := 80.0) -> Node2D:
	var sign := new()
	sign.actor = player
	sign.position = at
	sign.direction = heading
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
	var tone := OPEN if available else LOCKED
	var origin := Vector2(0, -9)
	for step in 5:
		var along := -48.0 + step * 23.0 if direction.y == 0.0 else -35.0 + step * 16.0
		var sway := -5.0 if step % 2 == 0 else 5.0
		var at := origin + direction * along + direction.orthogonal() * sway
		var opacity := lerpf(0.43, 0.93, float(step) / 4.0)
		_draw_paw(at, Color(tone, opacity))
	draw_set_transform(Vector2.ZERO)

	if not available or interact:
		var center := Vector2(0, -lift)
		draw_circle(center, 16, PANEL, true, -1.0, true)
		draw_arc(center, 15.5, 0, TAU, 30, tone, 1.2, true)
		if available:
			draw_hand(self, center, tone)
		else:
			draw_lock(self, center, tone)

func _draw_paw(at: Vector2, tone: Color) -> void:
	draw_set_transform(at, direction.angle() + PI * 0.5)
	draw_colored_polygon(PackedVector2Array([Vector2(-5, 4), Vector2(-4, 0), Vector2(0, -2),
		Vector2(4, 0), Vector2(5, 4), Vector2(3, 5), Vector2(-3, 5)]), tone)
	for toe in [Vector2(-5, -3), Vector2(-2, -6), Vector2(2, -6), Vector2(5, -3)]:
		draw_circle(toe, 1.55, tone, true, -1.0, true)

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
