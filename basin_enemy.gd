extends Node2D

signal retreated(enemy: Node2D)
signal warning_started

enum State { PATROL, WINDUP, CHARGE, RECOVERY, STAGGER, RETREATED }

const SNAIL_ART = preload("res://art/basin-snail.png")
const RAT_ART = preload("res://art/basin-rat.png")

var id := ""
var snail := false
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

func configure(key: String, is_snail: bool, limits: Vector2, at: Vector2) -> void:
	id = key
	snail = is_snail
	patrol_min = limits.x
	patrol_max = limits.y
	position = at
	z_index = 1

func _ready() -> void:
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

func tick(delta: float, fox: CharacterBody2D) -> void:
	if state == State.RETREATED:
		return
	clock += delta
	invulnerable = maxf(0.0, invulnerable - delta)
	state_time = maxf(0.0, state_time - delta)
	match state:
		State.PATROL:
			if not snail and absf(fox.position.x - position.x) < 154.0 and absf(fox.position.y - position.y) < 44.0:
				facing = signf(fox.position.x - position.x) if absf(fox.position.x - position.x) > 2.0 else facing
				state = State.WINDUP
				state_time = 0.52
				warning_started.emit()
			else:
				_advance(facing * (24.0 if snail else 42.0) * delta, true)
		State.WINDUP:
			if state_time <= 0.0:
				state = State.CHARGE
				state_time = 0.41
		State.CHARGE:
			_advance(facing * 267.0 * delta, false)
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
	if state == State.WINDUP:
		var length := 9.0 + 8.0 * (1.0 - state_time / 0.52)
		for index in 3:
			var at := Vector2(facing * (12.0 + index * 6.0), -2.0)
			draw_line(at, at + Vector2(facing * length, -2.0 - index), Color("#c2a274"), 1.4, true)
