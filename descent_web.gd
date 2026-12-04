extends Node2D

const Fox = preload("res://fennec.gd")
const DURATION := 0.53
const SILK := Color("#bfd5c9")
const SPOKES := 9

var shredded := false
var decay := 0.0
var span := Vector2(30, 25)

static func place(room: Node2D, actor: Fox, at: Vector2, width: float) -> Node2D:
	var web := new()
	web.position = at
	web.span.x = width * 0.5
	web.z_index = 2
	room.add_child(web)
	actor.roared.connect(web._on_roar)
	return web

func _on_roar(origin: Vector2) -> void:
	if shredded or origin.distance_to(global_position) > Fox.ROAR_RADIUS:
		return
	shredded = true
	decay = DURATION
	set_process(true)
	queue_redraw()

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	decay = maxf(0.0, decay - delta)
	if decay <= 0.0:
		hide()
		set_process(false)
	queue_redraw()

func _draw() -> void:
	var age := 1.0 - decay / DURATION if shredded else 0.0
	var color := Color(SILK, 0.73 * (1.0 - age))
	var ring := PackedVector2Array()
	for index in SPOKES:
		var angle := TAU * index / SPOKES
		var point := Vector2.from_angle(angle) * span
		point *= 0.83 + 0.17 * sin(index * 2.9)
		var drift := point.normalized() * age * 29.0 + Vector2(0, age * age * 23.0)
		if shredded:
			draw_line(point * 0.48 + drift, point * 0.95 + drift, color, 1.1, true)
		else:
			draw_line(Vector2.ZERO, point, color, 1.0, true)
		ring.append(point)
	if not shredded:
		for ratio in [0.30, 0.58, 0.84]:
			var closed := PackedVector2Array()
			for index in SPOKES + 1:
				closed.append(ring[index % SPOKES] * ratio)
			draw_polyline(closed, color, 1.0, true)
