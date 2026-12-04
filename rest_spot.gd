extends Node2D

const Sign = preload("res://route_sign.gd")
const Fennec = preload("res://fennec.gd")
const RADIUS := 23.0

var glow_time := 0.0
var show_rest := false

func can_rest(fox: Fennec) -> bool:
	return fox.lives < Fennec.MAX_LIVES and fox.lives > 0 and fox.is_on_floor() and fox.position.distance_to(position) < RADIUS

func rest(fox: Fennec) -> void:
	fox.recover_lives()
	glow_time = 1.4
	queue_redraw()

func point_out(fox: Fennec) -> void:
	var visible_now := fox.lives < Fennec.MAX_LIVES and fox.position.distance_to(position) < 112.0
	if show_rest != visible_now:
		show_rest = visible_now
		queue_redraw()

func _process(delta: float) -> void:
	if glow_time > 0.0:
		glow_time = maxf(0.0, glow_time - delta)
		queue_redraw()

func _draw() -> void:
	var light := Color("#e6bc76")
	var center := Vector2(0, -13)
	if show_rest:
		Sign.draw_hand(self, Vector2(0, -45), light)
	for radius in [24.0, 17.0, 10.0]:
		draw_circle(center, radius, Color(light, 0.056 + glow_time * 0.076), true, -1.0, true)
	draw_arc(Vector2(0, 4), 16.0, PI * 1.12, PI * 1.88, 14, Color("#b5a16b"), 2.0, true)
	for offset in [Vector2(-7, -11), Vector2(4, -18), Vector2(8, -9)]:
		draw_circle(offset, 1.7, light, true, -1.0, true)
