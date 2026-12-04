extends Node2D

const RouteSign = preload("res://route_sign.gd")

const RestSpot = preload("res://rest_spot.gd")
const Trail = preload("res://trail_transition.gd")

const Fennec = preload("res://fennec.gd")
const RoomSound = preload("res://room_sound.gd")
const SisterReaction = preload("res://sister_reaction.gd")
const BasinEncounter = preload("res://basin_encounter.gd")
const RoomTrials = preload("res://room_trials.gd")
const TrialLayouts = preload("res://room_trial_layouts.gd")
const Controls = preload("res://game_input.gd")
const WoodlandDepth = preload("res://woodland_depth.gd")
const WoodlandVolume = preload("res://woodland_volume.gd")
const WoodlandGround = preload("res://woodland_ground.gd")
const DISTANCE = preload("res://art/flooded-basin.png")
const DRIFTWOOD = preload("res://art/driftwood.png")
const SISTER_ART = preload("res://art/sister.png")
const CAGE_ART = preload("res://art/cage.png")
const TRUNK_ART = preload("res://art/canopy-trunk.png")
const WATER_EFFECT = preload("res://basin_water.gdshader")
const FOREST_PATH := "res://forest.tscn"
const STATION_PATH := "res://station.tscn"
const ROOTS_PATH := "res://understory.tscn"
const SKILLS_PATH := "user://owl-room.cfg"
const SAVE_PATH := "user://flooded-basin.cfg"
const START := Vector2(106, 412)
const MIDPOINT := Vector2(958, 408)
const TRACKS := Vector2(1978, 422)
const ROOTS_EXIT := Vector2(1876, 422)
const SHELTER := Vector2(2470, 381)
const SISTER_EXIT := Vector2(2520, 382)
const CABLE_POST := Vector2(2693, 374)
const WORLD_END := 2790.0
const WATERLINE := 462.0

var fennec: Fennec
var encounters: BasinEncounter
var soundscape: RoomSound
var station_sign: RouteSign
var camera: Camera2D
var backdrop: Sprite2D
var depth: WoodlandDepth
var volume: WoodlandVolume
var moving_log: AnimatableBody2D
var instructions: Label
var track_light: Polygon2D
var checkpoint := START
var rest_spot: RestSpot
var midpoint_unlocked := false
var return_point := START
var channel_origin_reached := false
var roots_open := false
var track_found := false
var trials: RoomTrials
var return_log_added := false
var sister_rescued := false
var rescue_in_progress := false
var hint_time := 0.0
var recovering := false
var sister: Sprite2D
var sister_reaction: SisterReaction
var cage: Node2D
var pointing_pose: AtlasTexture
var scene_changing := false
var seconds := 0.0
var splash_left := 0.0
var splash_x := 0.0
var screen_x := 480.0
var message := ""

func _ready() -> void:
	Controls.register()
	_load_progress()
	var route_progress := ConfigFile.new()
	if route_progress.load(RoomTrials.SAVE_PATH) == OK:
		roots_open = bool(route_progress.get_value("trials", "roots_gate", false))
	var factory_progress := ConfigFile.new()
	if factory_progress.load("user://factory.cfg") == OK:
		recovering = bool(factory_progress.get_value("factory", "stopped", false))
	_build_landscape()
	trials = RoomTrials.new()
	add_child(trials)
	trials.action_taken.connect(_trial_action)
	trials.setup(TrialLayouts.basin())
	if trials.completed["basin_mooring"]:
		_release_return_log()
	if sister_rescued:
		trials.award("basin_cage", SHELTER)
	fennec = Fennec.new()
	add_child(fennec)
	soundscape = RoomSound.attach(self, fennec, "basin") as RoomSound
	var spawn := checkpoint
	if get_tree().get_meta("return_from_station", false):
		get_tree().remove_meta("return_from_station")
		spawn = CABLE_POST
	if get_tree().get_meta("factory_epilogue", false):
		get_tree().remove_meta("factory_epilogue")
		spawn = TRACKS
	if get_tree().get_meta("enter_from_understory", false):
		get_tree().remove_meta("enter_from_understory")
		spawn = ROOTS_EXIT
		return_point = ROOTS_EXIT
		checkpoint = ROOTS_EXIT
	channel_origin_reached = spawn.x < 1233.0
	fennec.respawn(spawn)
	if not recovering:
		encounters = BasinEncounter.new()
		add_child(encounters)
		encounters.configure(fennec, trials, soundscape)
		fennec.exhausted.connect(_combat_checkpoint)
	var skills := ConfigFile.new()
	if skills.load(SKILLS_PATH) == OK:
		var double_jump := bool(skills.get_value("room", "learned", false))
		fennec.jump_limit = 3 if skills.get_value("room", "triple_jump", false) else (2 if double_jump else 1)
		fennec.sprint_unlocked = bool(skills.get_value("room", "sprint", false))

	camera = Camera2D.new()
	add_child(camera)
	screen_x = clampf(spawn.x + 45.0, 480.0, WORLD_END - 480.0)
	camera.position = Vector2(screen_x, 270)
	camera.make_current()
	rest_spot = RestSpot.new()
	rest_spot.position = MIDPOINT + Vector2(26, 0)
	add_child(rest_spot)
	RouteSign.place(self, fennec, START, "←", "Узлісся", "Йди стежкою ліворуч")
	if roots_open:
		RouteSign.place(self, fennec, ROOTS_EXIT, "←", "Підлісок", "E · Стежка під коріння")
	station_sign = RouteSign.place(self, fennec, CABLE_POST, "↑", "Канатна станція", "E · Піднятися на станцію", 108.0)
	_build_hud()
	get_tree().remove_meta(&"enter_from_forest")
	Trail.enter(self)

func _sprite(parent: Node, texture: Texture2D, box: Rect2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = box.get_center()
	sprite.scale = box.size / texture.get_size()
	parent.add_child(sprite)
	return sprite

func _build_landscape() -> void:
	backdrop = _sprite(self, DISTANCE, Rect2(-160, -45, 2330, 640))
	backdrop.z_index = -20
	if recovering:
		backdrop.modulate = Color("#fff1d2")
	depth = WoodlandDepth.new()
	add_child(depth)
	depth.build(true, WORLD_END)
	volume = WoodlandVolume.new()
	add_child(volume)
	volume.build(true)

	var surface := Polygon2D.new()
	surface.polygon = PackedVector2Array([Vector2(-30, WATERLINE), Vector2(WORLD_END + 30.0, WATERLINE),
		Vector2(WORLD_END + 30.0, 560), Vector2(-30, 560)])
	surface.uv = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)])
	var reflection := ShaderMaterial.new()
	reflection.shader = WATER_EFFECT
	reflection.set_shader_parameter("recovering", recovering)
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
		Vector2(2130, 383), Vector2(2198, 406), Vector2(2251, 414), Vector2(2314, 400),
		Vector2(2380, 381), Vector2(2530, 381), Vector2(2582, 396), Vector2(2637, 393),
		Vector2(2684, 374), Vector2(2720, 374), Vector2(2790, 398)
	]), Color("#a2a59a"))
	_build_shelter()
	if roots_open:
		var arch := _sprite(self, preload("res://art/parallax-roots.png"), Rect2(1787, 348, 182, 83))
		arch.z_index = -2
		arch.modulate = Color("#92a597")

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

func _atlas(art: Texture2D, region: Rect2) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = art
	frame.region = region
	frame.filter_clip = true
	return frame

func _build_shelter() -> void:
	var trunk := _sprite(self, TRUNK_ART, Rect2(2290, -115, 290, 505))
	trunk.modulate = Color("#98a39e")
	trunk.z_index = -2
	var waiting := _atlas(SISTER_ART, Rect2(67, 200, 708, 490))
	pointing_pose = _atlas(SISTER_ART, Rect2(1175, 40, 985, 625))
	sister = _sprite(self, waiting, Rect2(SHELTER + Vector2(-22, -42), Vector2(58, 40)))
	sister.modulate = Color("#dbbcb1")
	sister.z_index = 1
	sister_reaction = SisterReaction.new(sister, waiting, pointing_pose, 2.0)
	cage = Node2D.new()
	cage.position = SHELTER + Vector2(-34, 0)
	cage.z_index = 2
	add_child(cage)
	_sprite(cage, _atlas(CAGE_ART, Rect2(118, 49, 1294, 943)), Rect2(0, -71, 83, 71))

	var structure := Line2D.new()
	structure.points = PackedVector2Array([CABLE_POST + Vector2(-26, 0), CABLE_POST + Vector2(-12, -108),
		CABLE_POST + Vector2(23, -108), CABLE_POST + Vector2(37, 0)])
	structure.width = 8.0
	structure.default_color = Color("#473d38")
	add_child(structure)
	var cable := Line2D.new()
	cable.points = PackedVector2Array([CABLE_POST + Vector2(3, -107),
		CABLE_POST + Vector2(53, -117), CABLE_POST + Vector2(112, -146)])
	cable.width = 3.0
	cable.default_color = Color("#837e70")
	add_child(cable)
	if sister_rescued:
		cage.scale.x = 0.14
		sister.position = SISTER_EXIT + Vector2(0, -20)

func _rescue_sister() -> void:
	soundscape.play_event("latch")
	sister_rescued = true
	track_found = true
	rescue_in_progress = true
	message = ""
	_save_progress()
	trials.award("basin_cage", SHELTER)
	var sequence := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sequence.tween_property(cage, "scale:x", 0.14, 0.34)
	sequence.tween_property(sister, "position:x", SISTER_EXIT.x, 0.33)
	sequence.tween_callback(_point_to_cable)

func _point_to_cable() -> void:
	rescue_in_progress = false
	hint_time = 2.6
	sister_reaction.point(hint_time)

func _trial_action(id: String, _step: int) -> void:
	if id == "basin_mooring":
		soundscape.play_event("splash", 0.64)
		_release_return_log()
	elif id == "basin_tracks":
		track_found = true
		message = ""
		_save_progress()

func _release_return_log() -> void:
	if return_log_added:
		return
	return_log_added = true
	_add_log(Rect2(789, 418, 99, 34))

func _add_log(rect: Rect2, drifts := false) -> void:
	var body: StaticBody2D
	if drifts:
		moving_log = AnimatableBody2D.new()
		body = moving_log
	else:
		body = StaticBody2D.new()
	body.position = rect.position
	body.set_meta("footstep_surface", "wood")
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
	panel.position = Vector2(136, 14)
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
	if not scene_changing and fennec.is_on_floor() and fennec.velocity.x < 0.0:
		if fennec.position.x < 59.0:
			_walk_out(FOREST_PATH, &"return_from_basin")
		elif roots_open and return_point == ROOTS_EXIT and fennec.position.x > 1828.0 and fennec.position.x < ROOTS_EXIT.x - 26.0:
			_walk_out(ROOTS_PATH, &"return_from_basin_roots")
	seconds += delta
	moving_log.position = Vector2(629, 415 + sin(seconds * 1.45) * 13.0)
	if fennec.position.y > WATERLINE + 13.0:
		soundscape.play_event("splash")
		splash_left = 0.48
		splash_x = fennec.position.x
		fennec.respawn(checkpoint)
		if encounters != null:
			encounters.reset_contact()
	fennec.position.x = clampf(fennec.position.x, 12.0, WORLD_END - 12.0)
	if not fennec.is_on_floor():
		return
	if checkpoint != MIDPOINT and fennec.position.distance_to(MIDPOINT) < 70.0:
		checkpoint = MIDPOINT
		if not midpoint_unlocked:
			midpoint_unlocked = true
			message = "Біля цього кореня можна відновитися."
			_save_progress()

func _process(delta: float) -> void:
	trials.update(fennec, delta)
	var station_condition := "Потрібен потрійний стрибок" if sister_rescued else "Спершу знайди сестру"
	station_sign.set_access(sister_rescued and fennec.jump_limit >= 3, station_condition)
	if fennec.is_on_floor():
		if fennec.position.x < 1233.0:
			channel_origin_reached = true
		elif fennec.position.x >= 1828.0 and channel_origin_reached:
			trials.award("basin_channel", fennec.position)
	if not rescue_in_progress:
		var sister_home := SISTER_EXIT if sister_rescued else SHELTER + Vector2(7, -2)
		sister_reaction.update(delta, fennec.position, sister_home, sister_rescued, CABLE_POST)
	hint_time = maxf(hint_time - delta, 0.0)
	var target := fennec.position.x + 65.0
	if hint_time > 0.0:
		target = lerpf(target, CABLE_POST.x, 0.65)
	screen_x = lerpf(screen_x, clampf(target, 480.0, WORLD_END - 480.0), minf(delta * 6.5, 1.0))
	camera.position.x = screen_x
	camera.position.y = lerpf(camera.position.y, 244.0 if hint_time > 0.0 else 270.0, minf(delta * 5.0, 1.0))
	backdrop.position.x = 1000.0 + (screen_x - 480.0) * 0.56
	depth.follow(screen_x, seconds)
	volume.follow(camera.position)
	if encounters != null:
		var crawler := encounters.enemies[0]
		crawler.art.visible = not volume.follow_snail(crawler.position, crawler.facing, seconds,
			crawler.state != crawler.State.RETREATED)
	track_light.modulate.a = 0.82 + sin(seconds * 3.0) * 0.18
	if splash_left > 0.0:
		splash_left = maxf(splash_left - delta, 0.0)
		queue_redraw()
	var hint := "Дістанься до слідів на протилежному березі."
	if rest_spot.can_rest(fennec):
		hint = "E · Відпочити й відновити життя"
	elif rest_spot.glow_time > 0.0:
		hint = "Життя відновлено."
	elif fennec.position.distance_to(START) < 70.0:
		hint = "Стежка ліворуч виводить на узлісся"
	elif roots_open and fennec.position.distance_to(ROOTS_EXIT) < 59.0:
		hint = "Стежка під коріння веде до Підліску"
	elif fennec.webbed:
		hint = "Павутина сповільнює рух."
	elif fennec.position.distance_to(TRACKS) < 75.0:
		if recovering:
			hint = "Скиди зупинено. На воді знову видно світлі відблиски."
		else:
			hint = "E · Оглянути сліди" if not track_found else "Сліди другої сестри ведуть далі вздовж води."
	elif not sister_rescued and fennec.position.distance_to(SHELTER) < 63.0:
		hint = "E · Відкрити клітку" if trials.progress["basin_cage"] > 0 else "Засув на сухому боці, ліворуч від клітки."
	elif sister_rescued and not rescue_in_progress and fennec.position.distance_to(SISTER_EXIT) < 66.0:
		hint = "E · Подивитися, куди вказує сестра"
	elif sister_rescued and fennec.position.distance_to(CABLE_POST) < 72.0:
		hint = "E · Піти до канатної станції" if fennec.jump_limit >= 3 else "Для верхньої галереї вивчи потрійний стрибок у сови."
	elif sister_rescued:
		hint = "Другу сестру врятовано."
	elif fennec.position.x > TRACKS.x:
		hint = "Пройди далі вздовж берега."
	elif fennec.position.x > MIDPOINT.x and fennec.position.x < 1233.0:
		hint = "Shift · Розженися до краю, потім стрибни й повтори стрибок над водою."
	var combat_controls := "    F · укус" if encounters != null else ""
	if encounters != null and fennec.roar_unlocked:
		combat_controls += "    Q · рев"
	instructions.text = hint + ("    " + message if not message.is_empty() else "") + "\nA/D або ←/→ · рух    Пробіл · стрибок    Shift · розгін до 2 с" + combat_controls + "    R · до входу"

func _combat_checkpoint() -> void:
	fennec.respawn(checkpoint)
	encounters.reset_contact()
	message = "Фенек відновився біля останньої безпечної точки."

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
		fennec.respawn(return_point)
		if encounters != null:
			encounters.reset_contact()
		message = ""
	elif event.is_action_pressed("interact") and rest_spot.can_rest(fennec):
		rest_spot.rest(fennec)
		soundscape.play_event("leaves", 0.65)
	elif event.is_action_pressed("interact") and fennec.position.distance_to(START) < 70.0:
		_walk_out(FOREST_PATH, &"return_from_basin")
	elif event.is_action_pressed("interact") and roots_open and fennec.position.distance_to(ROOTS_EXIT) < 59.0:
		_walk_out(ROOTS_PATH, &"return_from_basin_roots")
	elif event.is_action_pressed("interact") and not sister_rescued and fennec.position.distance_to(SHELTER) < 63.0:
		if trials.progress["basin_cage"] > 0:
			_rescue_sister()
	elif event.is_action_pressed("interact") and sister_rescued and not rescue_in_progress and fennec.position.distance_to(SISTER_EXIT) < 66.0:
		_point_to_cable()
	elif event.is_action_pressed("interact") and sister_rescued and fennec.jump_limit >= 3 and fennec.position.distance_to(CABLE_POST) < 72.0:
		scene_changing = true
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(STATION_PATH)
	elif event.is_action_pressed("interact"):
		trials.interact(fennec)

func _walk_out(scene: String, arrival: StringName) -> void:
	scene_changing = true
	get_viewport().set_input_as_handled()
	Trail.travel(self, scene, arrival)

func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("basin", "midpoint", midpoint_unlocked)
	config.set_value("basin", "track_found", track_found)
	config.set_value("basin", "sister_rescued", sister_rescued)
	var result := config.save(SAVE_PATH)
	if result != OK:
		push_warning("Не вдалося записати прогрес: %s" % error_string(result))

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		midpoint_unlocked = bool(config.get_value("basin", "midpoint", false))
		if midpoint_unlocked:
			checkpoint = MIDPOINT
		track_found = bool(config.get_value("basin", "track_found", false))
		sister_rescued = bool(config.get_value("basin", "sister_rescued", false))
