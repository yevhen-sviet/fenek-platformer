extends Node2D

signal retreated(enemy: Node2D)
signal warning_started

enum State { PATROL, WINDUP, CHARGE, RECOVERY, STAGGER, RETREATED }

const SNAIL_ART = preload("res://art/basin-snail.png")
const RAT_ART = preload("res://art/basin-rat.png")

var id := ""
var snail := false
var spider := false
var beetle := false
var state := State.PATROL
var life := 2
var facing := -1.0
var state_time := 0.0
var clock := 0.0
var patrol_min := 0.0
var patrol_max := 0.0
var knockback := 0.0
var invulnerable := 0.0
var art: Sprite2D
var rest: Texture2D
var run: Texture2D

func configure(key: String, is_snail: bool, limits: Vector2, at: Vector2, is_spider := false, is_beetle := false) -> void:
	id = key
	snail = is_snail
	spider = is_spider
	beetle = is_beetle
	if beetle:
		life = 3
	if spider:
		life = 1
	patrol_min = limits.x
	patrol_max = limits.y
	position = at
	z_index = 1

func _ready() -> void:
	if spider or beetle:
		return
	rest = SNAIL_ART if snail else _crop(Rect2(24, 183, 900, 365))
	run = rest if snail else _crop(Rect2(1007, 186, 1158, 345))
	art = Sprite2D.new()
	add_child(art)
	_render_pose()

func _crop(region: Rect2) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = RAT_ART
	frame.region = region
	frame.filter_clip = true
	return frame

func tick(delta: float, fox: CharacterBody2D, concealed := false) -> void:
	if state == State.RETREATED:
		return
	clock += delta
	invulnerable = maxf(0.0, invulnerable - delta)
	state_time = maxf(0.0, state_time - delta)
	match state:
		State.PATROL:
			if not snail and not concealed and absf(fox.position.x - position.x) < (116.0 if spider else 154.0) and absf(fox.position.y - position.y) < 44.0:
				facing = signf(fox.position.x - position.x) if absf(fox.position.x - position.x) > 2.0 else facing
				state = State.WINDUP
				state_time = 0.52
				warning_started.emit()
			else:
				_advance(facing * (24.0 if snail else (53.0 if spider else 42.0)) * delta, true)
		State.WINDUP:
			if state_time <= 0.0:
				state = State.CHARGE
				state_time = 0.41
		State.CHARGE:
			_advance(facing * (218.0 if spider else 267.0) * delta, false)
			if state_time <= 0.0 or is_equal_approx(position.x, patrol_min) or is_equal_approx(position.x, patrol_max):
				state = State.RECOVERY
				state_time = 0.74
		State.STAGGER:
			_advance(knockback * delta, false)
			knockback = move_toward(knockback, 0.0, 435.0 * delta)
			if state_time <= 0.0:
				state = State.RECOVERY
				state_time = 0.40
		State.RECOVERY:
			if state_time <= 0.0:
				state = State.PATROL
	if not snail:
		var ray := PhysicsRayQueryParameters2D.create(position + Vector2(0, -68), position + Vector2(0, 80))
		ray.exclude = [fox.get_rid()]
		var floor_hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if not floor_hit.is_empty():
			position.y = floor_hit.position.y
	if not spider and not beetle:
		_render_pose()
	queue_redraw()

func _advance(distance: float, turn_at_edge: bool) -> void:
	position.x = clampf(position.x + distance, patrol_min, patrol_max)
	if turn_at_edge and (is_equal_approx(position.x, patrol_min) or is_equal_approx(position.x, patrol_max)):
		facing = -facing

func dangerous() -> bool:
	return state == State.CHARGE or (snail and state == State.PATROL)

func hit(amount: int, from_x: float) -> void:
	if state == State.RETREATED or invulnerable > 0.0:
		return
	life -= amount
	if life <= 0:
		state = State.RETREATED
		retreated.emit(self)
		var dip := create_tween().set_parallel(true)
		if spider or beetle:
			dip.tween_property(self, "modulate:a", 0.0, 0.27)
		else:
			dip.tween_property(art, "modulate:a", 0.0, 0.27)
			dip.tween_property(art, "position:y", art.position.y + 7.0, 0.27)
		queue_redraw()
		return
	push_back(from_x, 133.0)
	invulnerable = 0.21

func push_back(from_x: float, force := 202.0) -> void:
	if state == State.RETREATED:
		return
	state = State.STAGGER
	state_time = 0.61
	var away := 1.0 if position.x >= from_x else -1.0
	knockback = away * force

func _render_pose() -> void:
	var charging := state == State.CHARGE
	art.texture = run if charging else rest
	var flutter := sin(clock * (22.0 if charging else 7.0)) * (1.1 if snail else 1.7)
	var height := (34.0 if snail else 29.0) + flutter
	if state == State.WINDUP:
		height -= 4.0
	var width := 63.0 if snail else 75.0 if charging else 65.0
	art.scale = Vector2(width, height) / art.texture.get_size()
	art.position = Vector2(-facing * (3.0 if snail else 9.0), -height * 0.53)
	art.flip_h = facing < 0.0
	art.modulate = Color("#d4cbb0") if state == State.WINDUP else Color.WHITE

func _draw() -> void:
	if beetle:
		_draw_beetle()
	elif spider:
		_draw_spider()
	elif state == State.WINDUP:
		var length := 9.0 + 8.0 * (1.0 - state_time / 0.52)
		for index in 3:
			var at := Vector2(facing * (12.0 + index * 6.0), -2.0)
			draw_line(at, at + Vector2(facing * length, -2.0 - index), Color("#c2a274"), 1.4, true)


func _draw_spider() -> void:
	var running := state == State.PATROL or state == State.CHARGE
	var cycle := clock * (27.0 if state == State.CHARGE else 13.0)
	var crouch := 3.2 if state == State.WINDUP else 0.0
	var shell := Vector2(-4.0 * facing, -13.0 + crouch)
	for side in [1.0, -1.0]:
		for leg in 4:
			var stride := sin(cycle + leg * PI + side * 0.8) * (4.8 if running else 0.0)
			var spread := (leg - 1.5) * 11.8
			var joint := shell + Vector2(spread * 0.82 + stride * 0.35, -7.0 - side * 2.0)
			var paw := Vector2(spread * 1.30 + stride, -1.0 - maxf(0.0, stride * 0.7) - (side + 1.0) * 1.5)
			var color := Color("#4c434c") if side > 0 else Color("#796272")
			draw_polyline(PackedVector2Array([shell, joint, paw]), Color("#26212c"), 3.6, true)
			draw_polyline(PackedVector2Array([shell, joint, paw]), color, 1.7, true)
	draw_set_transform(shell + Vector2(-4.0 * facing, 0.0), facing * -0.14, Vector2(1.38, 0.88))
	draw_circle(Vector2.ZERO, 9.0, Color("#40333f"), true, -1.0, true)
	draw_arc(Vector2(-0.2, 0.0), 6.7, 3.45, 5.61, 14, Color("#856968"), 1.4, true)
	draw_set_transform(Vector2.ZERO)
	var head := shell + Vector2(9.0 * facing, 2.0)
	draw_circle(head, 6.0, Color("#2d2632"), true, -1.0, true)
	var eyes := Color("#f6ac65") if state == State.WINDUP else Color("#cba18c")
	draw_circle(head + Vector2(3.0 * facing, -1.2), 1.15, eyes, true, -1.0, true)
	draw_circle(head + Vector2(0.5 * facing, -2.0), 0.9, eyes, true, -1.0, true)

func _draw_beetle() -> void:
	var shell := Vector2(-4.0 * facing, -13.0)
	var running := state == State.PATROL or state == State.CHARGE
	var cycle := clock * (26.0 if state == State.CHARGE else 11.0)
	for leg in 6:
		var root := shell + Vector2((leg % 3 - 1.0) * 8.0, 3.0)
		var step := sin(cycle + leg * PI) * (4.0 if running else 0.0)
		var paw := Vector2(root.x * 1.65 + step, -1.0 - maxf(step, 0.0))
		draw_polyline(PackedVector2Array([root, root + Vector2(step, 5.0), paw]), Color("#392c28"), 2.4, true)
	draw_set_transform(shell, 0.12 * facing, Vector2(1.50, 0.82))
	draw_circle(Vector2.ZERO, 12.0, Color("#40372a"), true, -1.0, true)
	draw_circle(Vector2(-1, -2), 9.0, Color("#806e49"), true, -1.0, true)
	draw_arc(Vector2(-2, -2), 8.0, 3.55, 5.65, 16, Color("#b7a16b"), 1.3, true)
	draw_line(Vector2(-8, -4), Vector2(10, -1), Color("#514432"), 1.2, true)
	draw_set_transform(Vector2.ZERO)
	var head := Vector2(11.0 * facing, -9.0)
	draw_circle(head, 6.0, Color("#48392e"), true, -1.0, true)
	draw_polyline(PackedVector2Array([head, head + Vector2(9 * facing, -6), head + Vector2(13 * facing, -4)]),
		Color("#ac9168"), 1.3, true)
	draw_circle(head + Vector2(2 * facing, -2), 1.4,
		Color("#ffd475") if state == State.WINDUP else Color("#bc8d67"), true, -1.0, true)