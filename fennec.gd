extends CharacterBody2D

const RUN_SPEED := 255.0
const ACCELERATION := 2000.0
const GRAVITY := 1120.0
const JUMP_SPEED := 425.0
const BUFFER_TIME := 0.12
const COYOTE_TIME := 0.095

var jump_limit := 1
var jumps_used := 0
var facing := 1.0
var jump_buffer := 0.0
var coyote := 0.0
var motion_time := 0.0
var sprite: Sprite2D

func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(20, 32)
	var body_shape := CollisionShape2D.new()
	body_shape.shape = shape
	body_shape.position = Vector2(0, -16)
	add_child(body_shape)
	floor_snap_length = 1.0

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump") and not event.is_echo():
		jump_buffer = BUFFER_TIME
	if event.is_action_released("jump") and velocity.y < -200.0:
		velocity.y = -200.0

func _physics_process(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right")
	if not is_zero_approx(direction):
		facing = signf(direction)
	velocity.x = move_toward(velocity.x, direction * RUN_SPEED, ACCELERATION * delta)
	if is_on_floor():
		jumps_used = 0
		coyote = COYOTE_TIME
	else:
		coyote = maxf(coyote - delta, 0.0)

	if jump_buffer > 0.0:
		var ground_jump := is_on_floor() or (coyote > 0.0 and jumps_used == 0)
		var counted_jumps := maxi(jumps_used, 1)
		if ground_jump or counted_jumps < jump_limit:
			jumps_used = 1 if ground_jump else counted_jumps + 1
			velocity.y = -JUMP_SPEED
			coyote = 0.0
			jump_buffer = 0.0
	jump_buffer = maxf(jump_buffer - delta, 0.0)
	velocity.y += GRAVITY * delta
	move_and_slide()

	motion_time += delta
	if sprite != null:
		var moving := is_on_floor() and absf(velocity.x) > 30.0
		var bob := absf(sin(motion_time * 21.0)) * 2.0 if moving else 0.0
		sprite.scale.x = absf(sprite.scale.x) * facing
		sprite.position = Vector2(-14.0 * facing, -30.0 - bob)
		sprite.rotation = clampf(velocity.y / 3500.0, -0.13, 0.13) * facing if not is_on_floor() else 0.0

func respawn(at: Vector2) -> void:
	position = at
	velocity = Vector2.ZERO
	jumps_used = 0
	jump_buffer = 0.0
	coyote = 0.0
