extends Node2D

const RouteSign = preload("res://route_sign.gd")

const Fennec = preload("res://fennec.gd")
const RoomSound = preload("res://room_sound.gd")
const Controls = preload("res://game_input.gd")
const Ground = preload("res://woodland_ground.gd")
const RoomTrials = preload("res://room_trials.gd")
const TrialLayouts = preload("res://room_trial_layouts.gd")
const HALL = preload("res://art/factory-hall.png")
const PUMP = preload("res://art/factory-pump.png")
const BEAM = preload("res://art/cable-gantry.png")
const SAVE_PATH := "user://factory.cfg"
const START := Vector2(92, 438)
const SWITCHES := [Vector2(502, 174), Vector2(840, 438)]
const PUMP_CONTROL := Vector2(1406, 438)
const WORLD_END := 1580.0

var fennec: Fennec
var soundscape: RoomSound
var forest_sign: RouteSign
var camera: Camera2D
var backdrop: Sprite2D
var pump_art: Sprite2D
var vapor: Polygon2D
var lights: Array[Polygon2D] = []
var status: Label
var hint: Label
var checkpoint := START
var opened := [false, false]
var stopped := false
var clock := 0.0
var leaving := false
var trials: RoomTrials
var entry_grate: StaticBody2D
var channel_bridge := false
var steam: Polygon2D
var steam_active := false
var steam_dispersed := 0.0

func _ready() -> void:
	Controls.register()
	_load_progress()
	_build_hall()
	trials = RoomTrials.new()
	add_child(trials)
	trials.setup(TrialLayouts.factory())
	trials.action_taken.connect(_trial_action)
	if trials.completed["factory_entry"]:
		_open_grate()
	if trials.completed["factory_channel"]:
		_lower_bridge()
	for index in SWITCHES.size():
		if opened[index]:
			trials.award(_switch_trial(index), SWITCHES[index])
	if stopped:
		trials.award("factory_pump", PUMP_CONTROL)
	fennec = Fennec.new()
	add_child(fennec)
	soundscape = RoomSound.attach(self, fennec, "quiet" if stopped else "factory") as RoomSound
	fennec.roared.connect(_disperse_steam)
	fennec.respawn(START)
	var skills := ConfigFile.new()
	if skills.load("user://owl-room.cfg") == OK:
		fennec.jump_limit = 3 if skills.get_value("room", "triple_jump", false) else (2 if skills.get_value("room", "learned", false) else 1)
		fennec.sprint_unlocked = bool(skills.get_value("room", "sprint", false))

	camera = Camera2D.new()
	camera.position = Vector2(480, 270)
	add_child(camera)
	camera.make_current()
	RouteSign.place(self, fennec, START, "←", "Канатна станція", "E · Повернутися")
	forest_sign = RouteSign.place(self, fennec, PUMP_CONTROL, "→", "Затоплена балка", "E · Повернутися до лісу", 105.0)
	var interface := CanvasLayer.new()
	add_child(interface)
	status = _label(interface, Vector2(140, 19))
	hint = _label(interface, Vector2(20, 488))
	_update_indicators()

func _label(parent: CanvasLayer, at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label

func _sprite(art: Texture2D, box: Rect2, order := 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.position = box.get_center()
	sprite.scale = box.size / art.get_size()
	sprite.z_index = order
	add_child(sprite)
	return sprite

func _build_hall() -> void:
	backdrop = _sprite(HALL, Rect2(-125, -26, 1420, 596), -20)
	for span: Vector2 in [Vector2(0, 538), Vector2(706, 960), Vector2(1002, WORLD_END)]:
		var x := span.x
		var end := span.y
		Ground.build(self, PackedVector2Array([Vector2(x, 438), Vector2(x + 135, 438),
			Vector2(end - 38, 438), Vector2(end, 438)]), Color("#888884"), "metal")

	_deck(Rect2(355, 371, 206, 19))
	_deck(Rect2(392, 174, 218, 19))
	var scaffold := _sprite(BEAM, Rect2(349, 142, 288, 312), -2)
	scaffold.modulate = Color("#89877e")
	pump_art = _sprite(PUMP, Rect2(1096, 211, 330, 228), -1)
	var grate_origin := Vector2(335, 438)
	entry_grate = StaticBody2D.new()
	entry_grate.position = grate_origin
	add_child(entry_grate)
	var gate_shape := RectangleShape2D.new()
	gate_shape.size = Vector2(19, 105)
	var gate_collider := CollisionShape2D.new()
	gate_collider.position = Vector2(0, -52.5)
	gate_collider.shape = gate_shape
	entry_grate.add_child(gate_collider)
	for x in [-8.0, 0.0, 8.0]:
		var bar := Line2D.new()
		bar.points = PackedVector2Array([Vector2(x, -105), Vector2(x, 0)])
		bar.width = 3.5
		bar.default_color = Color("#70625b")
		entry_grate.add_child(bar)
	steam = _poly(PackedVector2Array([Vector2(779, 438), Vector2(770, 402),
		Vector2(789, 361), Vector2(811, 408), Vector2(806, 438)]), Color(0.75, 0.88, 0.83, 0.47), 1)
	vapor = _poly(PackedVector2Array([Vector2(541, 460), Vector2(704, 460), Vector2(704, 620), Vector2(541, 620)]),
		Color(0.39, 0.55, 0.12, 0.36), -8)
	for at in SWITCHES:
		_console(at)
	_console(PUMP_CONTROL)

func _switch_trial(index: int) -> String:
	return "factory_upper" if index == 0 else "factory_steam"

func _trial_action(id: String, _step: int) -> void:
	if id == "factory_entry":
		_open_grate()
	elif id == "factory_channel":
		_lower_bridge()

func _open_grate() -> void:
	entry_grate.collision_layer = 0
	create_tween().tween_property(entry_grate, "position:y", 329.0, 0.52)

func _lower_bridge() -> void:
	if not channel_bridge:
		channel_bridge = true
		_deck(Rect2(535, 437, 175, 17))

func _deck(rect: Rect2) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = BEAM
	atlas.region = Rect2(290, 130, 270, 99)
	atlas.filter_clip = true
	_sprite(atlas, rect)
	var body := StaticBody2D.new()
	body.set_meta("footstep_surface", "metal")
	body.position = rect.get_center()
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collision.shape = shape
	collision.one_way_collision = true
	body.add_child(collision)
	add_child(body)

func _poly(points: PackedVector2Array, tint: Color, order: int) -> Polygon2D:
	var graphic := Polygon2D.new()
	graphic.polygon = points
	graphic.color = tint
	graphic.z_index = order
	add_child(graphic)
	return graphic

func _console(at: Vector2) -> void:
	_poly(PackedVector2Array([at + Vector2(-14, 0), at + Vector2(-14, -33),
		at + Vector2(-8, -43), at + Vector2(15, -43), at + Vector2(15, 0)]), Color("#57453b"), 1)
	var indicator := _poly(PackedVector2Array([at + Vector2(0, -37), at + Vector2(6, -31),
		at + Vector2(0, -25), at + Vector2(-6, -31)]), Color("#e6b170"), 2)
	lights.append(indicator)

func _update_indicators() -> void:
	for index in SWITCHES.size():
		lights[index].color = Color("#a7c7ae") if opened[index] else Color("#ffb061")
	lights[-1].color = Color("#b4dbbd") if stopped else Color("#e4c18b") if not opened.has(false) else Color("#a47e6c")
	status.text = "Завод · Скиди зупинено" if stopped else "Завод · Перемикачі %d/2" % opened.count(true)

func _physics_process(_delta: float) -> void:
	fennec.position.x = clampf(fennec.position.x, 12.0, WORLD_END - 12.0)
	if fennec.position.y > 485.0:
		fennec.respawn(checkpoint)
	if steam_active and absf(fennec.position.x - 793.0) < 14.0 and fennec.position.y > 392.0:
		fennec.respawn(checkpoint)
	if fennec.is_on_floor() and fennec.position.x > 815.0 and fennec.position.distance_to(SWITCHES[1]) < 88.0:
		checkpoint = SWITCHES[1]

func _process(delta: float) -> void:
	clock += delta
	trials.update(fennec, delta)
	forest_sign.set_access(stopped, "Потрібно зупинити скиди")
	steam_dispersed = maxf(0.0, steam_dispersed - delta)
	var steam_phase := fposmod(clock, 3.4)
	steam_active = not opened[1] and steam_dispersed <= 0.0 and steam_phase >= 1.95 and steam_phase < 3.05
	steam.visible = not opened[1] and steam_dispersed <= 0.0 and steam_phase >= 1.50 and steam_phase < 3.20
	steam.modulate.a = 0.9 if steam_active else 0.19
	camera.position.x = lerpf(camera.position.x, clampf(fennec.position.x + 60.0, 480.0, WORLD_END - 480.0), minf(delta * 6.0, 1.0))
	backdrop.position.x = 568.0 + (camera.position.x - 480.0) * 0.57
	vapor.modulate.a = move_toward(vapor.modulate.a, 0.0 if stopped else 0.69 + sin(clock * 2.4) * 0.21, delta)
	pump_art.modulate = pump_art.modulate.lerp(Color("#68726f") if stopped else Color.WHITE, minf(delta * 2.0, 1.0))
	var action := "Знайди два перемикачі, щоб відкрити головний пульт."
	if fennec.position.distance_to(START) < 70.0:
		action = "E · Повернутися на станцію"
	elif fennec.position.distance_to(PUMP_CONTROL) < 62.0:
		if stopped:
			action = "E · Повернутися до лісу"
		else:
			action = "E · Зупинити скиди" if not opened.has(false) else "Спочатку активуй обидва перемикачі."
	else:
		for index in SWITCHES.size():
			if fennec.position.distance_to(SWITCHES[index]) < 60.0:
				action = "Перемикач активовано." if opened[index] else "E · Активувати перемикач"
	var roar_hint := "    Q · рев" if fennec.roar_unlocked else ""
	hint.text = action + "\nA/D або ←/→ · рух    Пробіл · стрибок    Shift · розгін" + roar_hint + "    R · до входу"

func _disperse_steam(origin: Vector2) -> void:
	if origin.distance_to(Vector2(792, 421)) < 155.0:
		steam_dispersed = 2.2
		steam_active = false

func _unhandled_input(event: InputEvent) -> void:
	if leaving or event.is_echo():
		return
	if event.is_action_pressed("respawn"):
		fennec.respawn(START)
	elif event.is_action_pressed("interact"):
		_interact()

func _interact() -> void:
	if fennec.position.distance_to(START) < 70.0:
		leaving = true
		get_viewport().set_input_as_handled()
		get_tree().set_meta("return_from_factory", true)
		get_tree().change_scene_to_file("res://station.tscn")
		return
	if fennec.position.distance_to(PUMP_CONTROL) < 62.0:
		if stopped:
			leaving = true
			get_viewport().set_input_as_handled()
			get_tree().set_meta("factory_epilogue", true)
			get_tree().change_scene_to_file("res://basin.tscn")
		elif not opened.has(false):
			stopped = true
			soundscape.play_event("latch", 1.15)
			soundscape.quiet_factory()
			_save()
			_update_indicators()
			trials.award("factory_pump", PUMP_CONTROL)
		return
	for index in SWITCHES.size():
		if not opened[index] and fennec.position.distance_to(SWITCHES[index]) < 60.0:
			opened[index] = true
			soundscape.play_event("latch", 0.81)
			_save()
			_update_indicators()
			trials.award(_switch_trial(index), SWITCHES[index])
			return
	trials.interact(fennec)

func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("factory", "first", opened[0])
	file.set_value("factory", "second", opened[1])
	file.set_value("factory", "stopped", stopped)
	var result := file.save(SAVE_PATH)
	if result != OK:
		push_warning("Не вдалося записати стан заводу: %s" % error_string(result))

func _load_progress() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		opened = [bool(file.get_value("factory", "first", false)), bool(file.get_value("factory", "second", false))]
		stopped = bool(file.get_value("factory", "stopped", false))
