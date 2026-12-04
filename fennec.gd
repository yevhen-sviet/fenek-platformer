extends CharacterBody2D

signal exhausted

signal roared(origin: Vector2)
signal bit(origin: Vector2, facing: float)
signal motion_sound(event: String, strength: float, surface: String)

const ROAR_AIR = preload("res://roar_air.gdshader")
const ROAR_RADIUS := 150.0
const ROAR_TIME := 0.45
const LivesHUD = preload("res://fennec_lives.gd")
const MAX_LIVES := 3
const HIT_PROTECTION := 1.05
const LIVES_META := &"fennec_lives"
const RUN_SPEED := 255.0
const CROUCH_SPEED := 128.0
const BODY_WIDTH := 20.0
const STANDING_HEIGHT := 32.0
const CROUCH_HEIGHT := 17.0
const SPRINT_SPEED := 690.0
const SPRINT_DURATION := 2.0
const SPRINT_RECOVERY := 0.9
const ACCELERATION := 2000.0
const GRAVITY := 1120.0
const JUMP_SPEED := 425.0
const WALL_KICK := Vector2(335, -455)
const WALL_CONTROL_LOCK := 0.14
const WALL_REACH := 18.0
const WALL_PROBE := 39.0
const BUFFER_TIME := 0.12
const COYOTE_TIME := 0.095
const LAND_TIME := 0.095
const ModelPreview = preload("res://fennec_model_preview.gd")
const MOTION_SCALE := 0.166
const IDLE_TEXTURE = preload("res://art/fennec-natural-idle.png")
const MOTION_TEXTURE = preload("res://art/fennec-natural-motion.png")
const GALLOP_TEXTURE = preload("res://art/fennec-gallop.png")
const GROOM_TEXTURE = preload("res://art/fennec-grooming.png")
const IDLE_REGION := Rect2(130, 23, 1345, 951)

# Each motion frame has an atlas region and a pivot measured from that region.
const FRAME_REGIONS := [
	Rect2(23, 33, 665, 431), Rect2(782, 77, 691, 380), Rect2(20, 522, 655, 467),
	Rect2(11, 507, 474, 461), Rect2(526, 599, 488, 318), Rect2(1017, 654, 513, 273),
	Rect2(770, 523, 738, 398)
]
const FRAME_PIVOTS := [
	Vector2(354, 424), Vector2(375, 370), Vector2(365, 459),
	Vector2(255, 452), Vector2(254, 311), Vector2(266, 267), Vector2(416, 405)
]
const STRIDE := [0, 1, 2, 6]
const GALLOP_FRAMES := [0, 1, 2, 6]
const RISE_FRAME := 3
const FALL_FRAME := 4
const LAND_FRAME := 5
const IDLE_POSE := -1
const GROOM_REGIONS := [Rect2(11, 192, 829, 487), Rect2(867, 30, 600, 667), Rect2(1534, 76, 592, 625)]
const GROOM_SIZES := [Vector2(89, 52), Vector2(61, 64), Vector2(61, 63)]
const GROOM_PIVOTS := [Vector2(49, 51), Vector2(32, 63), Vector2(32, 62)]
const GROOM_DURATIONS := [2.3, 2.45, 2.25]

var jump_limit := 1
var sprint_unlocked := false
var sprint_left := 0.0
var sprint_recovery := 0.0
var sprint_armed := true
var threat := 0.0
var ear_alert := 0.0
var webbed := false
var jumps_used := 0
var facing := 1.0
var jump_buffer := 0.0
var coyote := 0.0
var stride_phase := 0.0
var landing_time := 0.0
var pose := IDLE_POSE
var idle: AtlasTexture
var frames: Array[AtlasTexture] = []
var grooming: Array[AtlasTexture] = []
var sprite: Sprite2D
var model_preview: ModelPreview
var roar_unlocked := false
var roar_cooldown := 0.0
var roar_wave := 0.0
var bite_cooldown := 0.0
var bite_wave := 0.0
var hitstun := 0.0
var idle_wait := 0.0
var idle_elapsed := 0.0
var idle_action := -1
var next_idle_action := 0
var step_distance := 0.0
var floor_surface := "ground"
var lives := MAX_LIVES
var lives_hud: LivesHUD
var hurt_protection := 0.0
var recovery_time := 0.0
var wall_hold := 0.0
var wall_pose := 0.0
var last_wall := RID()
var crouched := false
var crouch_pose := 0.0
var body_shape: CollisionShape2D
var stand_clearance := RectangleShape2D.new()

func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(BODY_WIDTH, STANDING_HEIGHT)
	body_shape = CollisionShape2D.new()
	body_shape.shape = shape
	body_shape.position = Vector2(0, -16)
	add_child(body_shape)
	stand_clearance.size = Vector2(BODY_WIDTH - 0.5, STANDING_HEIGHT - CROUCH_HEIGHT - 1.0)
	floor_snap_length = 6.0
	idle = _atlas(IDLE_TEXTURE, IDLE_REGION)
	for index in FRAME_REGIONS.size():
		frames.append(_atlas(GALLOP_TEXTURE if index in GALLOP_FRAMES else MOTION_TEXTURE, FRAME_REGIONS[index]))
	for region in GROOM_REGIONS:
		grooming.append(_atlas(GROOM_TEXTURE, region))
	sprite = Sprite2D.new()
	sprite.centered = false
	add_child(sprite)
	_draw_pose(IDLE_POSE)
	lives = clampi(int(get_tree().get_meta(LIVES_META, MAX_LIVES)), 1, MAX_LIVES)
	var hud := CanvasLayer.new()
	hud.layer = 2
	add_child(hud)
	lives_hud = LivesHUD.new()
	hud.add_child(lives_hud)
	lives_hud.show_lives(lives)
	var progress := ConfigFile.new()
	if progress.load("user://owl-room.cfg") == OK:
		roar_unlocked = bool(progress.get_value("room", "roar", false))
	if get_tree().get_meta("preview_fennec_3d", true):
		set_model_preview(true)

func _unhandled_input(event: InputEvent) -> void:
	if bite_cooldown <= 0.0 and event.is_action_pressed("bite") and not event.is_echo():
		bite_cooldown = 0.36
		bite_wave = 0.17
		var input_direction := Input.get_axis("move_left", "move_right")
		if absf(input_direction) > 0.01:
			facing = signf(input_direction)
		bit.emit(global_position, facing)
		motion_sound.emit("bite", 0.80, floor_surface)
	if roar_unlocked and roar_cooldown <= 0.0 and event.is_action_pressed("roar") and not event.is_echo():
		roar_cooldown = 2.8
		roar_wave = ROAR_TIME
		_disturb_air()
		roared.emit(global_position)
		motion_sound.emit("roar", 1.0, floor_surface)
	if event.is_action_pressed("toggle_hero_model") and not event.is_echo():
		set_model_preview(sprite.visible)
	if event.is_action_pressed("jump") and not event.is_echo():
		jump_buffer = BUFFER_TIME
	if event.is_action_released("jump") and velocity.y < -200.0:
		velocity.y = -200.0

func _physics_process(delta: float) -> void:
	hurt_protection = maxf(hurt_protection - delta, 0.0)
	if recovery_time > 0.0:
		recovery_time = maxf(0.0, recovery_time - delta)
		if recovery_time <= 0.0:
			_set_lives(MAX_LIVES)
	roar_cooldown = maxf(0.0, roar_cooldown - delta)
	bite_cooldown = maxf(0.0, bite_cooldown - delta)
	if bite_wave > 0.0:
		bite_wave = maxf(0.0, bite_wave - delta)
		queue_redraw()
	hitstun = maxf(0.0, hitstun - delta)
	modulate.a = 0.58 + absf(sin(hurt_protection * 33.0)) * 0.42 if hurt_protection > 0.0 else 1.0
	if roar_wave > 0.0:
		roar_wave = maxf(0.0, roar_wave - delta)
	var was_grounded := is_on_floor()
	_update_crouch(was_grounded)
	var direction := Input.get_axis("move_left", "move_right")
	wall_hold = maxf(0.0, wall_hold - delta)
	if was_grounded:
		last_wall = RID()
		wall_hold = 0.0
	if not is_zero_approx(direction) and wall_hold <= 0.0:
		facing = signf(direction)
	var sprint_held := Input.is_action_pressed("sprint")
	_update_sprint(delta, was_grounded and not crouched and not is_zero_approx(direction), sprint_held)
	var sprinting := was_grounded and sprint_left > 0.0 and sprint_held
	var carrying_speed := not was_grounded and not webbed and sprint_left > 0.0 and absf(velocity.x) > RUN_SPEED and (
		is_zero_approx(direction) or signf(velocity.x) == signf(direction))
	if not carrying_speed and hitstun <= 0.0 and wall_hold <= 0.0:
		var target_speed := CROUCH_SPEED if crouched else (SPRINT_SPEED if sprinting else RUN_SPEED)
		var traction := 0.56 if webbed else 1.0
		velocity.x = move_toward(velocity.x, direction * target_speed * traction, ACCELERATION * delta)
	if is_on_floor():
		jumps_used = 0
		coyote = COYOTE_TIME
	else:
		coyote = maxf(coyote - delta, 0.0)

	var wall := _probe_wall(direction if not is_zero_approx(direction) else facing) if not was_grounded and wall_hold <= 0.0 else {}
	var near_wall := not wall.is_empty() and float(wall.distance) <= WALL_REACH
	wall_pose = lerpf(wall_pose, 1.0 - smoothstep(13.0, WALL_PROBE, float(wall.distance)) if not wall.is_empty() else 0.0,
		1.0 - exp(-delta * 24.0))
	if near_wall and velocity.y > 105.0:
		velocity.y = 105.0
	var air_jump_started := false
	if jump_buffer > 0.0 and not crouched:
		var ground_jump := is_on_floor() or (coyote > 0.0 and jumps_used == 0)
		var counted_jumps := maxi(jumps_used, 1)
		if not ground_jump and near_wall and wall.rid != last_wall and hitstun <= 0.0:
			last_wall = wall.rid
			wall_hold = WALL_CONTROL_LOCK
			facing = signf(wall.normal.x)
			velocity = Vector2(facing * WALL_KICK.x, WALL_KICK.y)
			jump_buffer = 0.0
			coyote = 0.0
			air_jump_started = true
			motion_sound.emit("jump", 0.85, "wood")
		elif ground_jump or counted_jumps < jump_limit:
			jumps_used = 1 if ground_jump else counted_jumps + 1
			air_jump_started = not ground_jump
			velocity.y = -JUMP_SPEED
			coyote = 0.0
			jump_buffer = 0.0
			motion_sound.emit("jump", 0.85 if ground_jump else 0.63, floor_surface)
	jump_buffer = maxf(jump_buffer - delta, 0.0)
	velocity.y += GRAVITY * delta
	var impact_speed := velocity.y
	move_and_slide()
	_play_contact_sounds(was_grounded, impact_speed, direction)
	_update_idle(delta, absf(direction) > 0.01 or crouched or threat > 0.0)
	ear_alert = lerpf(ear_alert, threat, 1.0 - exp(-delta * 12.0))
	crouch_pose = move_toward(crouch_pose, 1.0 if crouched else 0.0, delta * 10.0)

	landing_time = maxf(landing_time - delta, 0.0)
	if is_on_floor() and not was_grounded and impact_speed > 110.0:
		landing_time = LAND_TIME
	if not is_on_floor():
		landing_time = 0.0
		stride_phase = 0.0
		if absf(velocity.y) < 44.0 and absf(velocity.x) >= 70.0:
			_draw_pose(6)
		else:
			_draw_pose(RISE_FRAME if velocity.y < 0.0 else FALL_FRAME)
	elif landing_time > 0.0:
		_draw_pose(LAND_FRAME)
	elif absf(velocity.x) > 30.0:
		stride_phase = fposmod(stride_phase + absf(velocity.x) * delta / 26.0, STRIDE.size())
		_draw_pose(STRIDE[int(stride_phase)])
	else:
		stride_phase = 0.0
		_draw_pose(IDLE_POSE)
	if crouch_pose > 0.0:
		sprite.scale.y *= lerpf(1.0, 0.53, crouch_pose)
		sprite.position.y *= lerpf(1.0, 0.53, crouch_pose)
	if model_preview != null and model_preview.visible:
		var floor_normal := get_floor_normal() if is_on_floor() else Vector2.UP
		model_preview.animate(delta, velocity, is_on_floor(), landing_time > 0.0, facing,
			floor_normal, air_jump_started, idle_action, _idle_phase(), crouch_pose, ear_alert, wall_pose)

func _probe_wall(side: float) -> Dictionary:
	for height in [17.0, 26.0]:
		var origin := global_position - Vector2(0, height)
		var ray := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(side * WALL_PROBE, 0), collision_mask, [get_rid()])
		var hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and absf(hit.normal.x) > 0.85 and hit.collider.has_meta("wall_jump"):
			hit.distance = origin.distance_to(hit.position)
			return hit
	return {}

func _update_sprint(delta: float, can_start: bool, held: bool) -> void:
	var was_active := sprint_left > 0.0
	sprint_left = maxf(0.0, sprint_left - delta)
	sprint_recovery = maxf(0.0, sprint_recovery - delta)
	if was_active and (sprint_left <= 0.0 or (is_on_floor() and (not held or crouched))):
		sprint_left = 0.0
		sprint_recovery = SPRINT_RECOVERY
	if not held:
		sprint_armed = true
	if sprint_unlocked and sprint_armed and held and can_start and sprint_left <= 0.0 and sprint_recovery <= 0.0:
		sprint_left = SPRINT_DURATION
		sprint_armed = false
	if was_active or sprint_left > 0.0:
		queue_redraw()

func _update_crouch(grounded: bool) -> void:
	if Input.is_action_pressed("crouch") and grounded:
		_set_crouched(true)
	elif crouched:
		var center := global_position + Vector2(0, -(STANDING_HEIGHT + CROUCH_HEIGHT) * 0.5)
		var probe := PhysicsShapeQueryParameters2D.new()
		probe.shape = stand_clearance
		probe.transform = Transform2D(0.0, center)
		probe.collision_mask = collision_mask
		probe.exclude = [get_rid()]
		if get_world_2d().direct_space_state.intersect_shape(probe, 1).is_empty():
			_set_crouched(false)

func _set_crouched(value: bool) -> void:
	if crouched == value:
		return
	crouched = value
	var height := CROUCH_HEIGHT if value else STANDING_HEIGHT
	var shape := body_shape.shape as RectangleShape2D
	shape.size.y = height
	body_shape.position.y = -height * 0.5

func _update_idle(delta: float, movement_requested: bool) -> void:
	if movement_requested or not is_on_floor() or absf(velocity.x) > 20.0 or bite_wave > 0.0 or roar_wave > 0.0 or hitstun > 0.0:
		_clear_idle()
	elif idle_action < 0:
		idle_wait += delta
		if idle_wait >= 4.1:
			idle_action = next_idle_action
			next_idle_action = (next_idle_action + 1) % GROOM_DURATIONS.size()
			idle_elapsed = 0.0
	else:
		idle_elapsed += delta
		if idle_elapsed >= GROOM_DURATIONS[idle_action]:
			_clear_idle()

func _clear_idle() -> void:
	idle_wait = 0.0
	idle_elapsed = 0.0
	idle_action = -1

func _idle_phase() -> float:
	return idle_elapsed / GROOM_DURATIONS[idle_action] if idle_action >= 0 else 0.0

func _play_contact_sounds(was_grounded: bool, impact_speed: float, direction: float) -> void:
	if not is_on_floor():
		step_distance = 0.0
		return
	for index in get_slide_collision_count():
		var contact := get_slide_collision(index)
		if contact.get_normal().dot(up_direction) > 0.60:
			var collider := contact.get_collider()
			if collider != null:
				floor_surface = str(collider.get_meta("footstep_surface", "ground"))
			break
	if not was_grounded and impact_speed > 135.0:
		motion_sound.emit("land", clampf(impact_speed / 380.0, 0.58, 1.38), floor_surface)
		step_distance = 0.0
	elif absf(direction) > 0.01 and absf(velocity.x) > 55.0:
		step_distance += absf(get_position_delta().x)
		var pace := inverse_lerp(RUN_SPEED, SPRINT_SPEED, absf(velocity.x))
		if step_distance >= lerpf(39.0, 75.0, clampf(pace, 0.0, 1.0)):
			step_distance = 0.0
			motion_sound.emit("step", 0.87 + clampf(pace, 0.0, 1.0) * 0.24, floor_surface)
	else:
		step_distance = 0.0

func set_model_preview(enabled: bool) -> void:
	if enabled and model_preview == null:
		model_preview = ModelPreview.new()
		add_child(model_preview)
	if model_preview != null:
		model_preview.visible = enabled
		model_preview.viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if enabled else SubViewport.UPDATE_DISABLED
	sprite.visible = not enabled
	get_tree().set_meta("preview_fennec_3d", enabled)

func _atlas(texture: Texture2D, region: Rect2) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = texture
	frame.region = region
	frame.filter_clip = true
	return frame

func _draw_pose(frame: int) -> void:
	pose = frame
	sprite.rotation = 0.0
	if frame == IDLE_POSE:
		var phase := _idle_phase()
		if idle_action >= 0 and phase >= 0.10 and phase <= 0.90:
			sprite.texture = grooming[idle_action]
			var pulse := sin(phase * TAU * (8.0 if idle_action == 2 else 4.0))
			sprite.scale = (GROOM_SIZES[idle_action] + Vector2(0, pulse * 1.35)) / sprite.texture.get_size() * Vector2(facing, 1)
			sprite.position = -GROOM_PIVOTS[idle_action] * Vector2(facing, 1) + Vector2(0, -pulse * 1.35)
			sprite.rotation = facing * pulse * (0.023 if idle_action == 2 else 0.017)
		else:
			sprite.texture = idle
			sprite.scale = Vector2(85.0 / IDLE_REGION.size.x * facing, 60.0 / IDLE_REGION.size.y)
			sprite.position = Vector2(-48.0 * facing, -60.0)
	else:
		sprite.texture = frames[frame]
		sprite.scale = Vector2(facing, 1.0) * (0.125 if frame in GALLOP_FRAMES else MOTION_SCALE)
		sprite.position = -FRAME_PIVOTS[frame] * sprite.scale

func respawn(at: Vector2) -> void:
	position = at
	_set_crouched(false)
	crouch_pose = 0.0
	wall_hold = 0.0
	wall_pose = 0.0
	last_wall = RID()
	sprint_left = 0.0
	sprint_recovery = 0.0
	sprint_armed = not Input.is_action_pressed("sprint")
	threat = 0.0
	ear_alert = 0.0
	webbed = false
	queue_redraw()
	velocity = Vector2.ZERO
	jumps_used = 0
	jump_buffer = 0.0
	coyote = 0.0
	stride_phase = 0.0
	landing_time = 0.0
	step_distance = 0.0
	_clear_idle()
	hitstun = 0.0
	_draw_pose(IDLE_POSE)

func bounce_from_stomp() -> void:
	velocity.y = -352.0
	jumps_used = 1
	jump_buffer = 0.0
	motion_sound.emit("land", 0.76, "ground")

func take_hit(from_x: float) -> bool:
	if hurt_protection > 0.0 or lives <= 0:
		return false
	hurt_protection = HIT_PROTECTION
	_set_lives(lives - 1)
	motion_sound.emit("hurt", 1.0, floor_surface)
	if lives == 0:
		recovery_time = 0.45
		exhausted.emit()
	else:
		_stumble_away(from_x)
	return true

func recover_lives() -> void:
	_set_lives(MAX_LIVES)

func _set_lives(count: int) -> void:
	lives = count
	get_tree().set_meta(LIVES_META, MAX_LIVES if lives == 0 else lives)
	lives_hud.show_lives(lives)

func _stumble_away(from_x: float) -> void:
	hitstun = 0.22
	velocity = Vector2((1.0 if position.x >= from_x else -1.0) * 165.0, -184.0)

func _disturb_air() -> void:
	var effect := Node2D.new()
	effect.position = position - Vector2(0, 18)
	effect.z_index = 7
	get_parent().add_child(effect)
	var capture := BackBufferCopy.new()
	capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	effect.add_child(capture)
	var ring := ColorRect.new()
	var reach := ROAR_RADIUS + 22.0
	ring.position = -Vector2.ONE * reach
	ring.size = Vector2.ONE * reach * 2.0
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = ROAR_AIR
	ring.material = material
	effect.add_child(ring)
	var animation := effect.create_tween()
	animation.tween_method(func(phase: float) -> void: material.set_shader_parameter("phase", phase),
		0.0, 1.0, ROAR_TIME)
	animation.tween_callback(effect.queue_free)

func _draw() -> void:
	if sprint_left > 0.0:
		draw_line(Vector2(-12, -54), Vector2(12, -54), Color("#26322e"), 3.0, true)
		draw_line(Vector2(-12, -54), Vector2(-12 + 24 * sprint_left / SPRINT_DURATION, -54),
			Color("#eeb767"), 2.0, true)
	if bite_wave > 0.0:
		var arc_start := -0.75 if facing > 0.0 else PI - 0.75
		draw_arc(Vector2(19.0 * facing, -21.0), 16.0, arc_start, arc_start + 1.5, 14,
			Color(0.95, 0.83, 0.60, bite_wave / 0.17), 2.2, true)
