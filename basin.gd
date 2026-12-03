extends Node2D

const Fennec = preload("res://fennec.gd")
const Controls = preload("res://game_input.gd")
const WoodlandDepth = preload("res://woodland_depth.gd")
const WoodlandGround = preload("res://woodland_ground.gd")
const DISTANCE = preload("res://art/flooded-basin.png")
const DRIFTWOOD = preload("res://art/driftwood.png")
const WATER_EFFECT = preload("res://basin_water.gdshader")
const FOREST_PATH := "res://forest.tscn"
const SKILLS_PATH := "user://owl-room.cfg"
const SAVE_PATH := "user://flooded-basin.cfg"
const START := Vector2(106, 412)
const MIDPOINT := Vector2(958, 408)
const TRACKS := Vector2(1978, 422)
const WORLD_END := 2130.0
const WATERLINE := 462.0

var fennec: Fennec
var camera: Camera2D
var backdrop: Sprite2D
var depth: WoodlandDepth
var moving_log: AnimatableBody2D
var instructions: Label
var track_light: Polygon2D
var checkpoint := START
var track_found := false
var scene_changing := false
var seconds := 0.0
var splash_left := 0.0
var splash_x := 0.0
var screen_x := 480.0
var message := ""

func _ready() -> void:
	Controls.register()
	_load_progress()
	_build_landscape()
	fennec = Fennec.new()
	add_child(fennec)
	fennec.respawn(checkpoint)
	var skills := ConfigFile.new()
	if skills.load(SKILLS_PATH) == OK:
		var double_jump := bool(skills.get_value("room", "learned", false))
		fennec.jump_limit = 3 if skills.get_value("room", "triple_jump", false) else (2 if double_jump else 1)
		fennec.sprint_unlocked = bool(skills.get_value("room", "sprint", false))

	camera = Camera2D.new()
	add_child(camera)
	screen_x = clampf(checkpoint.x + 45.0, 480.0, WORLD_END - 480.0)
	camera.position = Vector2(screen_x, 270)
	camera.make_current()
	_build_hud()

func _sprite(parent: Node, texture: Texture2D, box: Rect2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = box.get_center()
	sprite.scale = box.size / texture.get_size()
	parent.add_child(sprite)
	return sprite

func _build_landscape() -> void:
	backdrop = _sprite(self, DISTANCE, Rect2(-160, -45, 2020, 640))
	backdrop.z_index = -20
	depth = WoodlandDepth.new()
	add_child(depth)
	depth.build(true, WORLD_END)

	var surface := Polygon2D.new()
	surface.polygon = PackedVector2Array([Vector2(-30, WATERLINE), Vector2(WORLD_END + 30.0, WATERLINE),
		Vector2(WORLD_END + 30.0, 560), Vector2(-30, 560)])
	surface.uv = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)])
	var reflection := ShaderMaterial.new()
	reflection.shader = WATER_EFFECT
	surface.material = reflection
	surface.z_index = -10
	add_child(surface)

	WoodlandGround.build(self, PackedVector2Array([
		Vector2(0, 385), Vector2(45, 391), Vector2(81, 412), Vector2(136, 412),
		Vector2(192, 420), Vector2(234, 426), Vector2(270, 412), Vector2(327, 412)
	]), Color("#a3a69b"))
	_add_log(Rect2(398, 432, 138, 46))
	_add_log(Rect2(629, 415, 163, 46), true)
	_add_log(Rect2(889, 408, 344, 78))
	WoodlandGround.build(self, PackedVector2Array([
		Vector2(1828, 422), Vector2(1889, 422), Vector2(1924, 413), Vector2(1951, 418),
		Vector2(1965, 422), Vector2(1995, 422), Vector2(2041, 408), Vector2(2076, 389),
		Vector2(2130, 383)
	]), Color("#a2a59a"))

	var trail_origin := TRACKS + Vector2(-47, -1)
	for index in 5:
		var offset := Vector2(index * 16.0, -4.0 if index % 2 == 0 else 0.0)
		var print_shape := Polygon2D.new()
		print_shape.polygon = PackedVector2Array([Vector2(-4, 0), Vector2(-2, -4), Vector2(0, -3),
			Vector2(2, -5), Vector2(5, -2), Vector2(4, 1), Vector2(1, 2)])
		print_shape.color = Color("#d3b792")
		print_shape.position = trail_origin + offset
		print_shape.z_index = 1
		add_child(print_shape)
		if index == 4:
			track_light = print_shape

func _add_log(rect: Rect2, drifts := false) -> void:
	var body: StaticBody2D
	if drifts:
		moving_log = AnimatableBody2D.new()
		body = moving_log
	else:
		body = StaticBody2D.new()
	body.position = rect.position
	var board := RectangleShape2D.new()
	board.size = Vector2(rect.size.x, 20)
	var collider := CollisionShape2D.new()
	collider.shape = board
	collider.position = Vector2(rect.size.x * 0.5, 10.0)
	collider.one_way_collision = true
	body.add_child(collider)
	var art := AtlasTexture.new()
	art.atlas = DRIFTWOOD
	art.region = Rect2(28, 60, 2095, 630)
	art.filter_clip = true
	_sprite(body, art, Rect2(-4, -rect.size.y * 0.28, rect.size.x + 8.0, rect.size.y))
	add_child(body)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 16)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.12, 0.13, 0.89)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var title := Label.new()
	title.text = "Затоплена балка"
	panel.add_child(title)
	instructions = Label.new()
	instructions.position = Vector2(22, 488)
	instructions.add_theme_color_override("font_shadow_color", Color.BLACK)
	instructions.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(instructions)

func _physics_process(delta: float) -> void:
	seconds += delta
	moving_log.position = Vector2(629, 415 + sin(seconds * 1.45) * 13.0)
	if fennec.position.y > WATERLINE + 13.0:
		splash_left = 0.48
		splash_x = fennec.position.x
		fennec.respawn(checkpoint)
	fennec.position.x = clampf(fennec.position.x, 12.0, WORLD_END - 12.0)
	if not fennec.is_on_floor():
		return
	if checkpoint == START and fennec.position.distance_to(MIDPOINT) < 70.0:
		checkpoint = MIDPOINT
		message = "Біля цього кореня можна відновитися."
		_save_progress()

func _process(delta: float) -> void:
	screen_x = lerpf(screen_x, clampf(fennec.position.x + 65.0, 480.0, WORLD_END - 480.0), minf(delta * 6.5, 1.0))
	camera.position.x = screen_x
	backdrop.position.x = 850.0 + (screen_x - 480.0) * 0.56
	depth.follow(screen_x, seconds)
	track_light.modulate.a = 0.82 + sin(seconds * 3.0) * 0.18
	if splash_left > 0.0:
		splash_left = maxf(splash_left - delta, 0.0)
		queue_redraw()
	var hint := "Дістанься до слідів на протилежному березі."
	if fennec.position.distance_to(START) < 70.0:
		hint = "E · Повернутися на узлісся"
	elif fennec.position.distance_to(TRACKS) < 75.0:
		hint = "E · Оглянути сліди" if not track_found else "Сліди другої сестри ведуть далі вздовж води."
	elif fennec.position.x > MIDPOINT.x and fennec.position.x < 1233.0:
		hint = "Shift · Розженися до краю, потім стрибни й повтори стрибок над водою."
	instructions.text = hint + ("    " + message if not message.is_empty() else "") + "\nA/D або ←/→ · рух    Пробіл · стрибок    Shift · розгін    R · повернутися до входу"

func _draw() -> void:
	if splash_left > 0.0:
		var strength := splash_left / 0.48
		var radius := 8.0 + (1.0 - strength) * 39.0
		draw_set_transform(Vector2(splash_x, WATERLINE + 3.0), 0.0, Vector2(1.0, 0.2))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 22, Color(0.7, 0.89, 0.85, strength * 0.8), 2.0, true)
		draw_set_transform(Vector2.ZERO)

func _unhandled_input(event: InputEvent) -> void:
	if scene_changing or fennec == null or event.is_echo():
		return
	if event.is_action_pressed("respawn"):
		fennec.respawn(START)
		message = ""
	elif event.is_action_pressed("interact") and fennec.position.distance_to(START) < 70.0:
		scene_changing = true
		get_tree().set_meta("return_from_basin", true)
		get_tree().change_scene_to_file(FOREST_PATH)
	elif event.is_action_pressed("interact") and fennec.position.distance_to(TRACKS) < 75.0:
		track_found = true
		message = ""
		_save_progress()

func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("basin", "midpoint", checkpoint == MIDPOINT)
	config.set_value("basin", "track_found", track_found)
	var result := config.save(SAVE_PATH)
	if result != OK:
		push_warning("Не вдалося записати прогрес: %s" % error_string(result))

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		if config.get_value("basin", "midpoint", false):
			checkpoint = MIDPOINT
		track_found = bool(config.get_value("basin", "track_found", false))
