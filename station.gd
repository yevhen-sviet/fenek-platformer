extends Node2D

const RouteSign = preload("res://route_sign.gd")

const Fennec = preload("res://fennec.gd")
const RoomSound = preload("res://room_sound.gd")
const Controls = preload("res://game_input.gd")
const Ground = preload("res://woodland_ground.gd")
const RoomTrials = preload("res://room_trials.gd")
const TrialLayouts = preload("res://room_trial_layouts.gd")
const PANORAMA = preload("res://art/cable-station.png")
const GANTRY = preload("res://art/cable-gantry.png")
const FOX = preload("res://art/sister.png")
const CAGE = preload("res://art/cage.png")
const START := Vector2(108, 446)
const HOLDING := Vector2(815, 177)
const EXIT := Vector2(883, 177)
const FACTORY_ENTRY := Vector2(1164, 456)
const LIMIT := 1250.0
const SAVE_PATH := "user://cable-station.cfg"

var fennec: Fennec
var soundscape: RoomSound
var factory_sign: RouteSign
var camera: Camera2D
var backdrop: Sprite2D
var mother: Sprite2D
var cage: Node2D
var caption: Label
var rescued := false
var trials: RoomTrials
var freight: Sprite2D
var counterweight: AnimatableBody2D
var counterweight_time := -1.0
var ramp_open := false

func _ready() -> void:
	Controls.register()
	var progress := ConfigFile.new()
	if progress.load(SAVE_PATH) == OK:
		rescued = bool(progress.get_value("station", "rescued", false))
	_build_station()
	trials = RoomTrials.new()
	add_child(trials)
	trials.setup(TrialLayouts.station())
	trials.action_taken.connect(_trial_action)
	if trials.completed["station_ramp"]:
		_open_ramp()
	if trials.completed["station_deck"]:
		freight.position.x = 690.0
	if trials.completed["station_counterweight"]:
		counterweight_time = 0.0
	if rescued:
		trials.award("station_mother", HOLDING)
	fennec = Fennec.new()
	add_child(fennec)
	soundscape = RoomSound.attach(self, fennec, "station") as RoomSound
	var spawn := START
	if get_tree().get_meta("return_from_factory", false):
		get_tree().remove_meta("return_from_factory")
		spawn = FACTORY_ENTRY
	fennec.respawn(spawn)
	var skills := ConfigFile.new()
	if skills.load("user://owl-room.cfg") == OK:
		fennec.jump_limit = 3 if skills.get_value("room", "triple_jump", false) else (2 if skills.get_value("room", "learned", false) else 1)
		fennec.sprint_unlocked = bool(skills.get_value("room", "sprint", false))

	camera = Camera2D.new()
	camera.position = Vector2(clampf(spawn.x + 55.0, 480.0, LIMIT - 480.0), 270)
	add_child(camera)
	camera.make_current()
	RouteSign.place(self, fennec, START, "←", "Затоплена балка", "E · Повернутися")
	factory_sign = RouteSign.place(self, fennec, FACTORY_ENTRY, "→", "Завод", "E · Піти до заводу")
	var hud := CanvasLayer.new()
	add_child(hud)
	var title := Label.new()
	title.text = "Канатна станція"
	title.position = Vector2(140, 19)
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(title)
	caption = Label.new()
	caption.position = Vector2(22, 489)
	caption.add_theme_color_override("font_shadow_color", Color.BLACK)
	caption.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(caption)

func _build_station() -> void:
	backdrop = _sprite(self, PANORAMA, Rect2(-125, -36, 1550, 596))
	backdrop.z_index = -20
	var far_gantry := _sprite(self, GANTRY, Rect2(26, 192, 283, 258))
	far_gantry.modulate = Color("#626970")
	far_gantry.z_index = -4
	var gantry := _sprite(self, GANTRY, Rect2(530, 133, 506, 306))
	gantry.z_index = -2
	Ground.build(self, PackedVector2Array([
		Vector2(0, 455), Vector2(66, 446), Vector2(155, 446), Vector2(239, 459),
		Vector2(328, 449), Vector2(401, 434), Vector2(549, 433), Vector2(676, 445),
		Vector2(755, 450), Vector2(852, 437), Vector2(960, 431), Vector2(1080, 443),
		Vector2(1179, 459), Vector2(1250, 449)
	]), Color("#a3a29d"))
	for x in [486.0, 727.0]:
		var beam := Line2D.new()
		beam.points = PackedVector2Array([Vector2(x, 388), Vector2(606, 438)])
		beam.width = 7.0
		beam.default_color = Color("#60594e")
		add_child(beam)
	_deck(Rect2(473, 374, 272, 19))
	_deck(Rect2(575, 177, 420, 22))
	freight = _sprite(self, _atlas(GANTRY, Rect2(290, 130, 270, 99)), Rect2(563, 353, 72, 21))
	var pulley := _sprite(self, GANTRY, Rect2(941, 232, 171, 209))
	pulley.z_index = -3
	counterweight = AnimatableBody2D.new()
	counterweight.position = Vector2(997, 363)
	add_child(counterweight)
	_deck(Rect2(-47, -7, 94, 14), counterweight)

	mother = _sprite(self, _atlas(FOX, Rect2(67, 200, 708, 490)),
		Rect2(HOLDING + Vector2(-32, -61), Vector2(77, 59)))
	mother.modulate = Color("#c2a38e")
	mother.z_index = 1
	cage = Node2D.new()
	cage.position = HOLDING + Vector2(-47, 0)
	cage.z_index = 2
	add_child(cage)
	_sprite(cage, _atlas(CAGE, Rect2(118, 49, 1294, 943)), Rect2(0, -89, 107, 89))
	if rescued:
		cage.scale.x = 0.14
		_show_mother()

func _deck(rect: Rect2, parent: StaticBody2D = null) -> void:
	var body := StaticBody2D.new() if parent == null else parent
	body.set_meta("footstep_surface", "wood")
	if parent == null:
		add_child(body)
	var board_art := _sprite(self, _atlas(GANTRY, Rect2(290, 130, 270, 99)), rect)
	board_art.reparent(body, false)
	var board := RectangleShape2D.new()
	board.size = rect.size
	var collider := CollisionShape2D.new()
	collider.shape = board
	collider.position = rect.get_center()
	collider.one_way_collision = true
	body.add_child(collider)

func _trial_action(id: String, step_index: int) -> void:
	if id == "station_ramp":
		soundscape.play_event("latch", 0.73)
		_open_ramp()
	elif id == "station_deck" and step_index == 0:
		create_tween().tween_property(freight, "position:x", 690.0, 0.44)
	elif id == "station_counterweight" and step_index == 0:
		soundscape.play_event("latch", 0.83)
		counterweight_time = 0.0

func _open_ramp() -> void:
	if ramp_open:
		return
	ramp_open = true
	var ramp := StaticBody2D.new()
	ramp.position = Vector2(367, 418)
	ramp.rotation = -0.21
	add_child(ramp)
	_deck(Rect2(-65, -7, 130, 14), ramp)

func _atlas(art: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = art
	texture.region = region
	texture.filter_clip = true
	return texture

func _sprite(parent: Node, art: Texture2D, rect: Rect2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.position = rect.get_center()
	sprite.scale = rect.size / art.get_size()
	parent.add_child(sprite)
	return sprite

func _physics_process(delta: float) -> void:
	if counterweight_time >= 0.0:
		counterweight_time += delta
		counterweight.position.y = 315.0 + cos(counterweight_time * 1.8) * 48.0
	fennec.position.x = clampf(fennec.position.x, 12.0, LIMIT - 12.0)
	if fennec.position.y > 595.0:
		fennec.respawn(START)

func _process(delta: float) -> void:
	trials.update(fennec, delta)
	factory_sign.set_access(rescued, "Потрібно врятувати маму")
	camera.position.x = lerpf(camera.position.x, clampf(fennec.position.x + 55.0, 480.0, LIMIT - 480.0), minf(delta * 6.0, 1.0))
	backdrop.position.x = 650.0 + (camera.position.x - 480.0) * 0.63
	var hint := "Піднімися з нижнього настилу на верхню галерею."
	if fennec.position.distance_to(START) < 70.0:
		hint = "E · Повернутися до балки"
	elif rescued and fennec.position.distance_to(FACTORY_ENTRY) < 76.0:
		hint = "E · Піти до заводу"
	elif rescued:
		hint = "Маму врятовано. Стежка до заводу йде праворуч."
	elif fennec.position.distance_to(HOLDING) < 64.0:
		hint = "E · Відкрити клітку" if trials.progress["station_mother"] > 0 else "Спершу підніми засув ліворуч."
	caption.text = hint + "\nA/D або ←/→ · рух    Пробіл · стрибок    R · повернутися до входу"

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("respawn"):
		fennec.respawn(START)
	elif event.is_action_pressed("interact") and fennec.position.distance_to(START) < 70.0:
		get_viewport().set_input_as_handled()
		get_tree().set_meta("return_from_station", true)
		get_tree().change_scene_to_file("res://basin.tscn")
	elif event.is_action_pressed("interact") and not rescued and fennec.position.distance_to(HOLDING) < 64.0:
		if trials.progress["station_mother"] > 0:
			_rescue()
	elif event.is_action_pressed("interact") and rescued and fennec.position.distance_to(FACTORY_ENTRY) < 76.0:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://factory.tscn")
	elif event.is_action_pressed("interact"):
		trials.interact(fennec)

func _rescue() -> void:
	soundscape.play_event("latch")
	rescued = true
	var save := ConfigFile.new()
	save.set_value("station", "rescued", true)
	var result := save.save(SAVE_PATH)
	if result != OK:
		push_warning("Не вдалося записати порятунок: %s" % error_string(result))
	trials.award("station_mother", HOLDING)
	var sequence := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sequence.tween_property(cage, "scale:x", 0.14, 0.36)
	sequence.tween_property(mother, "position:x", EXIT.x, 0.32)
	sequence.tween_callback(_show_mother)

func _show_mother() -> void:
	mother.position = EXIT + Vector2(0, -30)
	mother.flip_h = true
