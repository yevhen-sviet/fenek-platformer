extends Node2D

const Fennec = preload("res://fennec.gd")
const SAVE_PATH := "user://owl-room.cfg"
const SPAWN := Vector2(85, 456)
const SHOP := Vector2(405, 456)
const LOOKOUT := Vector2(865, 176)
const SISTER_EXIT := Vector2(908, 176)
const TRAIL_MARKER := Vector2(1195, 394)
const COST := 3
const RESCUE_REWARD := 4
const ADVANCED_COST := 2
const EAST_START := Vector2(1450, 452)
const HIGH_BRANCH := Vector2(1535, 253)
const GAP_START := 1710.0
const FAR_BANK := 2310.0
const EAST_END := 2610.0
const SHOP_SKILLS := ["Подвійний стрибок", "Потрійний стрибок", "Надшвидкість"]

@export var ledges: Array[Rect2] = [
	Rect2(0, 456, 1120, 78), Rect2(500, 385, 126, 28),
	Rect2(642, 317, 117, 28), Rect2(792, 176, 134, 28),
	Rect2(952, 258, 124, 28), Rect2(1155, 394, 188, 42),
	Rect2(1390, 452, 320, 60), Rect2(1475, 253, 120, 26),
	Rect2(2310, 452, 300, 70)
]
@export var finds: PackedVector2Array = [
	Vector2(193, 434), Vector2(556, 358), Vector2(698, 289)
]

var fennec: Fennec
var camera: Camera2D
var backdrop: Sprite2D
var middle: Node2D
var foreground: Node2D
var lanterns: Array[Sprite2D] = []
var motes: Array[Sprite2D] = []
var fog_ribbon: Sprite2D
var hero_light: Sprite2D
var found: Array[int] = []
var tokens: Array[Polygon2D] = []
var wallet := 0
var learned := false
var triple_jump := false
var sprint := false
var reached := false
var reached_high_branch := false
var crossed_gap := false
var sister_rescued := false
var sister: Sprite2D
var cage: Node2D
var pointing_texture: AtlasTexture
var rescue_in_progress := false
var hint_time := 0.0
var time := 0.0
var status: Label
var prompt: Label
var catalogue: PanelContainer
var skill_buttons: Array[Button] = []
var message := ""
var last_camera_x := 480.0

func _ready() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("jump", [KEY_SPACE])
	_bind("interact", [KEY_E])
	_bind("respawn", [KEY_R])
	_bind("sprint", [KEY_SHIFT])
	_bind("shop_close", [KEY_ESCAPE])
	_bind("shop_1", [KEY_1])
	_bind("shop_2", [KEY_2])
	_bind("shop_3", [KEY_3])
	_load_progress()
	_build_layers()

	var platform_texture := _art("platform")
	var branch_texture := _art("canopy-branch")
	for rect in ledges:
		_build_ledge(rect, platform_texture if rect.size.x > 300 else branch_texture)
	_build_rescue()
	_build_eastern_markers()
	for index in finds.size():
		var marker := _polygon(self, [
			Vector2(0, -9), Vector2(6, 0), Vector2(0, 9), Vector2(-6, 0)
		], Color("#ffe4a0"))
		marker.position = finds[index]
		marker.visible = index not in found
		tokens.append(marker)

	fennec = Fennec.new()
	add_child(fennec)
	fennec.respawn(SPAWN)
	_apply_skills()
	camera = Camera2D.new()
	add_child(camera)
	camera.position = Vector2(480, 270)
	camera.make_current()
	_build_hud()
	if sister_rescued:
		message = "Сестру врятовано."
	elif learned:
		message = "До клітки на верхній гілці веде подвійний стрибок."
	else:
		message = "Збери три знахідки й відвідай сову."

func _bind(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var input := InputEventKey.new()
		input.physical_keycode = key
		InputMap.action_add_event(action, input)

func _art(name: String) -> Texture2D:
	var texture: Texture2D = load("res://art/%s.png" % name)
	var image := texture.get_image()
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(12, 170, 2150, 390) if name == "platform" else image.get_used_rect()
	atlas.filter_clip = true
	return atlas

func _image(parent: Node, texture: Texture2D, box: Rect2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = box.get_center()
	sprite.scale = box.size / texture.get_size()
	parent.add_child(sprite)
	return sprite

func _polygon(parent: Node, points: PackedVector2Array, color: Color) -> Polygon2D:
	var polygon := Polygon2D.new()
	polygon.polygon = points
	polygon.color = color
	parent.add_child(polygon)
	return polygon

func _build_layers() -> void:
	backdrop = _image(self, _art("twilight-forest"), Rect2(-90, -34, 1910, 614))
	backdrop.z_index = -20
	middle = Node2D.new()
	middle.z_index = -10
	add_child(middle)
	var mist_ramp := Gradient.new()
	mist_ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	mist_ramp.colors = PackedColorArray([Color(0.68, 0.82, 0.75, 0.0),
		Color(0.47, 0.77, 0.70, 0.16), Color(0.68, 0.82, 0.75, 0.0)])
	var mist := GradientTexture2D.new()
	mist.width = 512
	mist.height = 128
	mist.gradient = mist_ramp
	mist.fill_to = Vector2(0, 1)
	fog_ribbon = _image(middle, mist, Rect2(-100, 240, 2110, 155))
	var tree := _art("oak")
	var tree_size := Vector2(455, 455) * tree.get_size() / maxf(tree.get_width(), tree.get_height())
	var oak := _image(self, tree, Rect2(Vector2(SHOP.x - tree_size.x * 0.56, 461 - tree_size.y), tree_size))
	oak.z_index = -2
	oak.modulate = Color("#d3af94")
	var amber := _radial_glow(Color(1.0, 0.61, 0.20, 0.46))
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for anchor in [Vector2(289, 321), Vector2(473, 321)]:
		var lantern := _image(self, amber, Rect2(anchor - Vector2(63, 63), Vector2(126, 126)))
		lantern.z_index = -1
		lantern.material = additive
		lanterns.append(lantern)
	hero_light = _image(self, amber, Rect2(Vector2.ZERO, Vector2(120, 94)))
	hero_light.z_index = -1
	hero_light.material = additive
	hero_light.modulate.a = 0.23

	var cool := _radial_glow(Color(0.65, 0.91, 0.72, 0.49))
	for index in 40:
		var mote := _image(middle, cool, Rect2(Vector2.ZERO, Vector2(9, 9)))
		mote.material = additive
		motes.append(mote)

	foreground = Node2D.new()
	foreground.z_index = 5
	add_child(foreground)
	var ferns := _art("fern-framing")
	_image(foreground, ferns, Rect2(-118, 379, 265, 171))
	_image(foreground, ferns, Rect2(248, 483, 283, 77)).flip_h = true
	_image(foreground, ferns, Rect2(653, 455, 262, 106))
	_image(foreground, ferns, Rect2(1038, 449, 237, 111)).flip_h = true
	_image(foreground, ferns, Rect2(1510, 403, 251, 157))
	_image(foreground, ferns, Rect2(2330, 437, 315, 124)).flip_h = true

func _radial_glow(color: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([color, Color(color, 0.0)])
	var glow := GradientTexture2D.new()
	glow.width = 160
	glow.height = 160
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(0.5, 0.0)
	return glow

func _build_ledge(rect: Rect2, texture: Texture2D) -> void:
	if rect.size.x > 300:
		_polygon(self, [Vector2(rect.position.x, rect.position.y + 32),
			Vector2(rect.end.x - 12, rect.position.y + 32),
			Vector2(rect.end.x - 55, 574), Vector2(rect.position.x, 574)], Color("#211d24"))
		var tile_width := rect.size.x / 4.0
		for index in 4:
			var start := rect.position.x + tile_width * index - 7.0
			var ground := _image(self, texture, Rect2(start, rect.position.y - 5.0, tile_width + 14.0, rect.size.y))
			ground.modulate = Color("#c4ab90")
			ground.flip_h = index % 2 == 1
	else:
		var branch := _image(self, texture, Rect2(rect.position.x, rect.position.y - 12.0, rect.size.x, 48))
		branch.flip_h = int(rect.position.x) % 4 == 2
		branch.modulate = Color("#debf91")
	var body := StaticBody2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = rect.get_center()
	collider.one_way_collision = true
	body.add_child(collider)
	add_child(body)

func _build_eastern_markers() -> void:
	_polygon(self, [Vector2(1519, 235), Vector2(1535, 222), Vector2(1551, 235),
		Vector2(1535, 230)], Color("#f1ce86"))
	var launch := Vector2(GAP_START - 36.0, EAST_START.y - 16.0)
	_polygon(self, [launch + Vector2(-14, -3), launch + Vector2(2, -3),
		launch + Vector2(2, -8), launch + Vector2(15, 0), launch + Vector2(2, 8),
		launch + Vector2(2, 3), launch + Vector2(-14, 3)], Color("#f1ce86"))
	_image(self, _radial_glow(Color(0.7, 0.88, 0.52, 0.40)),
		Rect2(FAR_BANK + 58.0, EAST_START.y - 110, 144, 130)).z_index = -1

func _sister_frame(region: Rect2) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = preload("res://art/sister.png")
	frame.region = region
	frame.filter_clip = true
	return frame

func _build_rescue() -> void:
	var seated := _sister_frame(Rect2(67, 200, 708, 490))
	pointing_texture = _sister_frame(Rect2(1175, 40, 985, 625))
	sister = _image(self, seated, Rect2(LOOKOUT.x - 20, LOOKOUT.y - 44, 58, 40))
	sister.z_index = 1
	cage = Node2D.new()
	cage.position = LOOKOUT + Vector2(-32, 0)
	cage.z_index = 2
	add_child(cage)
	_image(cage, _art("cage"), Rect2(0, -72, 81, 72))
	var marker := Node2D.new()
	marker.position = TRAIL_MARKER
	add_child(marker)
	_polygon(marker, [Vector2(-3, 0), Vector2(-2, -40), Vector2(4, -40), Vector2(4, 0)], Color("#60432f"))
	_polygon(marker, [Vector2(1, -35), Vector2(25, -30), Vector2(18, -25),
		Vector2(25, -20), Vector2(1, -23)], Color("#ca934d"))
	if sister_rescued:
		cage.scale.x = 0.14
		_show_pointing_pose()

func _show_pointing_pose() -> void:
	sister.texture = pointing_texture
	sister.scale = Vector2(76, 48) / pointing_texture.get_size()
	sister.position = SISTER_EXIT + Vector2(0, -24)

func _rescue_sister() -> void:
	sister_rescued = true
	rescue_in_progress = true
	wallet += RESCUE_REWARD
	_save()
	var scene := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	scene.tween_property(cage, "scale:x", 0.14, 0.35)
	scene.tween_property(sister, "position:x", SISTER_EXIT.x, 0.30)
	scene.tween_callback(_show_pointing_pose)
	scene.tween_callback(_point_east)

func _point_east() -> void:
	rescue_in_progress = false
	hint_time = 2.4
	message = "Сестру врятовано."

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 16)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.13, 0.10, 0.88)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	status = Label.new()
	panel.add_child(status)
	prompt = Label.new()
	prompt.position = Vector2(21, 488)
	prompt.add_theme_color_override("font_shadow_color", Color.BLACK)
	prompt.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(prompt)
	catalogue = PanelContainer.new()
	catalogue.position = Vector2(20, 64)
	catalogue.add_theme_stylebox_override("panel", style)
	layer.add_child(catalogue)
	var entries := VBoxContainer.new()
	catalogue.add_child(entries)
	var heading := Label.new()
	heading.text = "Дупло сови"
	entries.add_child(heading)
	for index in SHOP_SKILLS.size():
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_buy_skill.bind(index))
		entries.add_child(button)
		skill_buttons.append(button)
	var close := Button.new()
	close.text = "Закрити · E / Esc"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_set_catalogue.bind(false))
	entries.add_child(close)
	catalogue.hide()

func _set_catalogue(open: bool) -> void:
	catalogue.visible = open
	fennec.set_physics_process(not open)
	fennec.set_process_unhandled_input(not open)
	if open:
		fennec.velocity = Vector2.ZERO
		fennec.jump_buffer = 0.0
		_refresh_catalogue()

func _refresh_catalogue() -> void:
	var owned := [learned, triple_jump, sprint]
	for index in skill_buttons.size():
		var cost := COST if index == 0 else ADVANCED_COST
		var prerequisite := index == 0 or sister_rescued
		var detail := "%d зн." % cost
		if owned[index]:
			detail = "вивчено"
		elif not prerequisite:
			detail = "після порятунку сестри"
		skill_buttons[index].text = "%d · %s · %s" % [index + 1, SHOP_SKILLS[index], detail]
		skill_buttons[index].disabled = owned[index] or not prerequisite or wallet < cost

func _process(delta: float) -> void:
	time += delta
	hint_time = maxf(hint_time - delta, 0.0)
	var camera_target := fennec.position.x + 45.0
	if hint_time > 0.0:
		camera_target = lerpf(camera_target, TRAIL_MARKER.x, 0.64)
	last_camera_x = lerpf(last_camera_x, clampf(camera_target, 480.0, EAST_END - 480.0), minf(delta * 6.0, 1.0))
	camera.position.x = last_camera_x
	backdrop.position.x = 680.0 + (last_camera_x - 480.0) * 0.60
	middle.position.x = (last_camera_x - 480.0) * 0.43
	foreground.position.x = -(last_camera_x - 480.0) * 0.14
	fog_ribbon.position.y = 315.0 + sin(time * 0.54) * 19.0
	hero_light.position = fennec.position + Vector2(0, -26)
	hero_light.modulate.a = 0.23 + clampf((absf(fennec.velocity.x) - 255.0) / 435.0, 0.0, 1.0) * 0.38
	for index in lanterns.size():
		lanterns[index].modulate.a = 0.85 + sin(time * 3.1 + index) * 0.10
	for index in motes.size():
		var phase := index * 2.399
		motes[index].position = Vector2(fposmod(index * 151.7 + time * 8.0, 2300.0),
			44.0 + fposmod(index * 73.1, 396.0) + sin(time * 0.8 + phase) * 20.0)
		motes[index].modulate.a = 0.29 + sin(time * 1.6 + phase) * 0.19

	for index in tokens.size():
		var token := tokens[index]
		token.position.y = finds[index].y + sin(time * 4.0 + index) * 3.0
		if token.visible and fennec.position.distance_to(finds[index] + Vector2(0, 16)) < 25.0:
			token.hide()
			found.append(index)
			wallet += 1
			_save()
	if not reached and fennec.is_on_floor() and fennec.position.distance_to(LOOKOUT) < 70.0:
		reached = true
		_save()
	if fennec.position.y > 595.0:
		fennec.respawn(EAST_START if fennec.position.x >= EAST_START.x else SPAWN)
	if fennec.is_on_floor() and not reached_high_branch and fennec.position.distance_to(HIGH_BRANCH) < 61.0:
		reached_high_branch = true
		message = "Верхню гілку досягнуто."
		_save()
	if fennec.is_on_floor() and not crossed_gap and fennec.position.x >= FAR_BANK:
		crossed_gap = true
		message = "Яр позаду. Тут починатиметься затоплена балка."
		_save()
	fennec.position.x = clampf(fennec.position.x, 12.0, EAST_END - 12.0)
	status.text = "Знахідки %d   ·   Стрибок ×%d" % [wallet, fennec.jump_limit]
	var action_hint := ""
	if fennec.position.distance_to(SHOP) < 66.0:
		action_hint = "E · Дупло сови    "
	elif not sister_rescued and fennec.position.distance_to(LOOKOUT) < 55.0:
		action_hint = "E · Відкрити клітку    "
	elif sister_rescued and not rescue_in_progress and fennec.position.distance_to(SISTER_EXIT) < 55.0:
		action_hint = "E · Подивитися, куди вказує сестра    "
	elif not crossed_gap and fennec.position.x > EAST_START.x and fennec.position.x < FAR_BANK:
		action_hint = "Набери швидкість до краю яру. " if sprint else "Надшвидкість можна вивчити в сови. "
	var sprint_hint := "    Shift · розгін" if sprint else ""
	prompt.text = action_hint + message + "\nA/D або ←/→ · рух    Пробіл · стрибок" + sprint_hint + "    R · повернутися"

func _unhandled_input(event: InputEvent) -> void:
	if fennec == null or event.is_echo():
		return
	if catalogue.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("shop_close"):
			_set_catalogue(false)
		for index in SHOP_SKILLS.size():
			if event.is_action_pressed("shop_%d" % (index + 1)):
				_buy_skill(index)
		return
	if event.is_action_pressed("respawn"):
		fennec.respawn(SPAWN)
	if event.is_action_pressed("interact"):
		if fennec.position.distance_to(SHOP) < 66.0:
			_set_catalogue(true)
		elif not sister_rescued and fennec.position.distance_to(LOOKOUT) < 55.0:
			_rescue_sister()
		elif sister_rescued and not rescue_in_progress and fennec.position.distance_to(SISTER_EXIT) < 55.0:
			_point_east()

func _buy_skill(index: int) -> void:
	if not catalogue.visible or skill_buttons[index].disabled:
		return
	wallet -= COST if index == 0 else ADVANCED_COST
	match index:
		0:
			learned = true
			message = "Натисни Пробіл ще раз у повітрі."
		1:
			triple_jump = true
			message = "Використай третій стрибок під високою гілкою."
		2:
			sprint = true
			message = "Затисни Shift на землі, щоб розігнатися перед яром."
	_apply_skills()
	_save()
	_refresh_catalogue()

func _apply_skills() -> void:
	fennec.jump_limit = 3 if triple_jump else (2 if learned else 1)
	fennec.sprint_unlocked = sprint

func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("room", "wallet", wallet)
	config.set_value("room", "found", found)
	config.set_value("room", "learned", learned)
	config.set_value("room", "triple_jump", triple_jump)
	config.set_value("room", "sprint", sprint)
	config.set_value("room", "reached", reached)
	config.set_value("room", "sister_rescued", sister_rescued)
	config.set_value("room", "reached_high_branch", reached_high_branch)
	config.set_value("room", "crossed_gap", crossed_gap)
	var result := config.save(SAVE_PATH)
	if result != OK:
		push_warning("Не вдалося записати прогрес: %s" % error_string(result))

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	wallet = maxi(0, int(config.get_value("room", "wallet", 0)))
	learned = bool(config.get_value("room", "learned", false))
	triple_jump = bool(config.get_value("room", "triple_jump", false))
	sprint = bool(config.get_value("room", "sprint", false))
	reached = bool(config.get_value("room", "reached", false))
	sister_rescued = bool(config.get_value("room", "sister_rescued", false))
	reached_high_branch = bool(config.get_value("room", "reached_high_branch", false))
	crossed_gap = bool(config.get_value("room", "crossed_gap", false))
	var stored: Array = config.get_value("room", "found", [])
	for index in stored:
		if typeof(index) == TYPE_INT and index >= 0 and index < finds.size() and index not in found:
			found.append(index)
