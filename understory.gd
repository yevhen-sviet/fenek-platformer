extends Node2D

const RouteSign = preload("res://route_sign.gd")

const RestSpot = preload("res://rest_spot.gd")
const Trail = preload("res://trail_transition.gd")

const Fennec = preload("res://fennec.gd")
const Controls = preload("res://game_input.gd")
const RoomSound = preload("res://room_sound.gd")
const Trials = preload("res://room_trials.gd")
const Layouts = preload("res://room_trial_layouts.gd")
const Ground = preload("res://woodland_ground.gd")
const Depth = preload("res://woodland_depth.gd")
const Volume = preload("res://woodland_volume.gd")
const Encounters = preload("res://basin_encounter.gd")
const PANORAMA = preload("res://art/understory.png")
const ARCH = preload("res://art/root-arch.png")
const BRANCH = preload("res://art/canopy-branch.png")
const THORNS = preload("res://art/basin-thorns.png")
const FERNS = preload("res://art/fern-framing.png")
const START := Vector2(108, 431)
const BRAMBLE_CHECKPOINT := Vector2(819, 431)
const CREEK_RETURN := Vector2(508, 368)
const CREEK_DROP := Vector2(720, 442)
const EAST_GATE := Vector2(1860, 407)
const BASIN_GATE := Vector2(1997, 420)
const WORLD_END := 2100.0

var fennec: Fennec
var trials: Trials
var soundscape: RoomSound
var encounters: Encounters
var camera: Camera2D
var backdrop: Sprite2D
var exit_sign: RouteSign
var depth: Depth
var volume: Volume
var branch_sprites: Array[Sprite2D] = []
var cover: Sprite2D
var east_gate: Node2D
var east_gate_collider: CollisionShape2D
var first_bridge: StaticBody2D
var ridge_bridge: StaticBody2D
var checkpoint := START
var rest_spot: RestSpot
var caption: Label
var warning := 0.0
var time := 0.0
var leaving := false

func _ready() -> void:
	Controls.register()
	_build_landscape()
	trials = Trials.new()
	add_child(trials)
	trials.setup(Layouts.understory())
	trials.action_taken.connect(_trial_action)
	if trials.completed["roots_loose"]:
		first_bridge = _branch(Rect2(249, 346, 154, 36))
	if trials.completed["roots_fork"]:
		cover.rotation = -0.62
	if trials.completed["roots_upper"]:
		ridge_bridge = _branch(Rect2(1450, 380, 156, 37))
	if trials.completed["roots_gate"]:
		_open_east(false)
	fennec = Fennec.new()
	add_child(fennec)
	soundscape = RoomSound.attach(self, fennec, "forest") as RoomSound
	var skills := ConfigFile.new()
	if skills.load(Trials.SAVE_PATH) == OK:
		fennec.jump_limit = 3 if skills.get_value("room", "triple_jump", false) else (2 if skills.get_value("room", "learned", false) else 1)
		fennec.sprint_unlocked = bool(skills.get_value("room", "sprint", false))

	if get_tree().get_meta("return_from_basin_roots", false):
		get_tree().remove_meta("return_from_basin_roots")
		checkpoint = BASIN_GATE
	if get_tree().has_meta(&"return_from_moss_creek"):
		get_tree().remove_meta(&"return_from_moss_creek")
		checkpoint = CREEK_RETURN
	fennec.respawn(checkpoint)
	Trail.arrive_below(fennec, START)
	encounters = Encounters.new()
	add_child(encounters)
	encounters.configure(fennec, trials, soundscape, "roots")
	fennec.exhausted.connect(_combat_checkpoint)
	camera = Camera2D.new()
	camera.position = Vector2(clampf(checkpoint.x + 55.0, 480.0, WORLD_END - 480.0), 270)
	add_child(camera)
	camera.make_current()
	rest_spot = RestSpot.new()
	rest_spot.position = BRAMBLE_CHECKPOINT
	add_child(rest_spot)
	RouteSign.place(self, fennec, START, "←", "Узлісся", "Йди стежкою ліворуч")
	RouteSign.place(self, fennec, CREEK_DROP, "↓", "Моховий струмок", "Ступи у провал", 115.0)
	exit_sign = RouteSign.place(self, fennec, BASIN_GATE, "→", "Дальній берег балки", "Йди стежкою праворуч")
	_build_hud()
	Trail.enter(self)

func _sprite(parent: Node, art: Texture2D, box: Rect2, order := 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.position = box.get_center()
	sprite.scale = box.size / art.get_size()
	sprite.z_index = order
	parent.add_child(sprite)
	return sprite

func _build_landscape() -> void:
	backdrop = _sprite(self, PANORAMA, Rect2(-125, -23, 1890, 565), -20)
	depth = Depth.new()
	add_child(depth)
	depth.build(true, WORLD_END)
	volume = Volume.new()
	add_child(volume)
	volume.build(false, true, false)
	volume.tint_timber(Vector3(0.57, 0.69, 0.73))
	volume.build_root_support(Vector2(235, 423), 23.0, Vector2(249, 349))
	volume.build_root_support(Vector2(628, 445), 28.0, Vector2(615, 373))
	volume.build_root_support(Vector2(1424, 436), 43.0, Vector2(1377, 276))
	volume.build_root_support(Vector2(1438, 436), 24.0, Vector2(1450, 383))
	_sprite(self, FERNS, Rect2(-47, 385, 166, 69), 1)
	_sprite(self, ARCH, Rect2(442, 280, 341, 170), -4)
	_sprite(self, ARCH, Rect2(1124, 223, 463, 213), -3).flip_h = true
	_sprite(self, FERNS, Rect2(1940, 372, 191, 68), 1)
	var inlet := _sprite(self, FERNS, Rect2(558, 404, 135, 61), 3)
	inlet.modulate = Color("#b4ad91")
	Ground.build(self, PackedVector2Array([
		Vector2(0, 428), Vector2(70, 431), Vector2(143, 431), Vector2(211, 410),
		Vector2(286, 410), Vector2(342, 425), Vector2(423, 442), Vector2(490, 458),
		Vector2(540, 461), Vector2(600, 450), Vector2(650, 435), Vector2(684, 435)
	]), Color("#aaa493"))
	Ground.build(self, PackedVector2Array([
		Vector2(756, 443), Vector2(793, 431), Vector2(851, 431), Vector2(899, 426),
		Vector2(992, 426), Vector2(1082, 426), Vector2(1133, 411), Vector2(1343, 410),
		Vector2(1414, 429), Vector2(1510, 429)
	]), Color("#a3a698"))
	Ground.build(self, PackedVector2Array([
		Vector2(1660, 420), Vector2(1715, 429), Vector2(1759, 416), Vector2(1808, 407),
		Vector2(1892, 407), Vector2(1934, 420), Vector2(2050, 420), Vector2(2100, 414)
	]), Color("#a5aa97"))
	_branch(Rect2(455, 368, 163, 38), true)
	_branch(Rect2(1157, 271, 222, 42), true)
	_sprite(self, THORNS, Rect2(902, 382, 89, 49), 1)
	_sprite(self, FERNS, Rect2(1210, 390, 177, 42), 1).modulate = Color(0.54, 0.64, 0.51, 0.68)
	cover = _sprite(self, BRANCH, Rect2(603, 427, 70, 23), -1)
	Trail.mark_shaft(self, CREEK_DROP, 188.0)
	_build_low_root()
	_build_east_gate()

func _build_low_root() -> void:
	var beam := StaticBody2D.new()
	beam.position = Vector2(598, 413)
	add_child(beam)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(47, 14)
	collider.shape = shape
	beam.add_child(collider)
	var root := _sprite(beam, BRANCH, Rect2(-44, -25, 88, 34), 2)
	root.modulate = Color("#bcb096")

func _branch(rect: Rect2, root_on_right := false) -> StaticBody2D:
	volume.build_playable_branch(rect, root_on_right)
	var art := AtlasTexture.new()
	art.atlas = BRANCH
	art.region = Rect2(12, 72, 2144, 611)
	art.filter_clip = true
	var body := StaticBody2D.new()
	body.position = rect.position
	body.set_meta("footstep_surface", "wood")
	add_child(body)
	var flat_branch := _sprite(body, art, Rect2(0, -9, rect.size.x, rect.size.y))
	flat_branch.flip_h = root_on_right
	branch_sprites.append(flat_branch)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(rect.size.x, 20)
	collider.shape = shape
	collider.position = Vector2(rect.size.x * 0.5, 10)
	collider.one_way_collision = true
	body.add_child(collider)
	return body

func _build_east_gate() -> void:
	var body := StaticBody2D.new()
	body.position = Vector2(1911, 396)
	east_gate = body
	add_child(body)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(21, 129)
	east_gate_collider = CollisionShape2D.new()
	east_gate_collider.shape = shape
	east_gate_collider.position = Vector2(0, -35)
	body.add_child(east_gate_collider)
	var rail := _sprite(body, BRANCH, Rect2(-77, -57, 153, 27), 2)
	rail.rotation = PI * 0.5
	var cross := Line2D.new()
	cross.points = PackedVector2Array([Vector2(-20, -44), Vector2(20, -44)])
	cross.default_color = Color("#867759")
	cross.width = 3.5
	cross.z_index = 2
	body.add_child(cross)

func _trial_action(id: String, step_index: int) -> void:
	match id:
		"roots_loose":
			if step_index == 0 and first_bridge == null:
				first_bridge = _branch(Rect2(249, 346, 154, 36))
				soundscape.play_event("leaves")
		"roots_fork":
			if step_index == 1:
				create_tween().tween_property(cover, "rotation", -0.62, 0.38)
				soundscape.play_event("latch", 0.6)
		"roots_upper":
			if ridge_bridge == null:
				ridge_bridge = _branch(Rect2(1450, 380, 156, 37))
				soundscape.play_event("latch", 0.85)
		"roots_gate":
			_open_east(true)

func _open_east(animate: bool) -> void:
	east_gate_collider.set_deferred("disabled", true)
	if animate:
		soundscape.play_event("latch", 0.85)
		create_tween().tween_property(east_gate, "position:y", 257.0, 0.55)
	else:
		east_gate.position.y = 257.0

func _build_hud() -> void:
	var overlay := CanvasLayer.new()
	add_child(overlay)
	var title := Label.new()
	title.text = "Підлісок під корінням"
	title.position = Vector2(140, 19)
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_y", 2)
	overlay.add_child(title)
	caption = Label.new()
	caption.position = Vector2(20, 489)
	caption.add_theme_color_override("font_shadow_color", Color.BLACK)
	caption.add_theme_constant_override("shadow_offset_y", 2)
	overlay.add_child(caption)

func _physics_process(delta: float) -> void:
	warning = maxf(0.0, warning - delta)
	var x := fennec.position.x
	if not leaving and fennec.velocity.y > 0.0 and fennec.position.y > 526.0 and x > 684.0 and x < 756.0:
		leaving = true
		Trail.drop(self, "res://moss_creek.tscn", fennec.velocity, fennec.facing)
		return
	if not leaving and fennec.is_on_floor():
		if x < 60.0 and fennec.velocity.x < 0.0:
			_travel("res://forest.tscn", &"return_from_understory")
		elif x > BASIN_GATE.x + 33.0 and fennec.velocity.x > 0.0 and trials.completed["roots_gate"]:
			_travel("res://basin.tscn", &"enter_from_understory")
	if fennec.is_on_floor() and absf(x - BRAMBLE_CHECKPOINT.x) < 52.0:
		checkpoint = BRAMBLE_CHECKPOINT
	if x >= 909.0 and x <= 981.0 and fennec.position.y > 394.0:
		if fennec.take_hit(945.0):
			warning = 1.8
	elif fennec.position.y > 557.0:
		fennec.respawn(checkpoint)
	fennec.position.x = clampf(fennec.position.x, 12.0, WORLD_END - 12.0)

func _combat_checkpoint() -> void:
	fennec.respawn(checkpoint)
	encounters.reset_contact()

func _process(delta: float) -> void:
	time += delta
	trials.update(fennec, delta)
	exit_sign.set_access(trials.completed["roots_gate"], "Відкрий засув біля брами")
	camera.position.x = lerpf(camera.position.x, clampf(fennec.position.x + 53.0, 480.0, WORLD_END - 480.0), minf(delta * 6.0, 1.0))
	backdrop.position.x = 790.0 + (camera.position.x - 480.0) * 0.56
	depth.follow(camera.position.x, time)
	volume.follow(camera.position)
	for fallback in branch_sprites:
		fallback.visible = volume.stage == null or not volume.enabled
	var hint := "Під корінням є стежка до дальнього берега балки."
	if rest_spot.can_rest(fennec):
		hint = "E · Відпочити й відновити життя"
	elif rest_spot.glow_time > 0.0:
		hint = "Життя відновлено."
	elif fennec.position.distance_to(START) < 63.0:
		hint = "Стежка ліворуч виводить на узлісся"
	elif fennec.position.distance_to(EAST_GATE) < 70.0 and not trials.completed["roots_upper"]:
		hint = "Спершу дістанься засуву на верхньому корені."
	elif fennec.position.distance_to(BASIN_GATE) < 72.0 and trials.completed["roots_gate"]:
		hint = "Йди праворуч до дальнього берега балки"
	elif fennec.position.distance_to(CREEK_DROP) < 90.0:
		hint = "↓ Моховий струмок. Ступи в провал або перестрибни його, щоб лишитися в Підліску."
	elif fennec.position.x > 510.0 and fennec.position.x < 660.0 and fennec.position.y > 419.0:
		hint = "S / ↓ · Під коренем до схованки" if not trials.completed["roots_fork"] else "S / ↓ · Пройти під низьким коренем"
	elif fennec.position.x > 415.0 and fennec.position.x < 640.0:
		hint = "Верхній корінь — заскочи, щоб оглянути розвилку." if not trials.completed["roots_fork"] else "По верхньому кореню можна обійти низький прохід."
	elif fennec.webbed:
		hint = "S / ↓ · Сховайся в папороті або обійди павутину верхнім коренем."
	elif warning > 0.0:
		hint = "Перестрибни колючки. Почни стрибок перед їхнім краєм."
	caption.text = hint + "\nA/D або ←/→ · рух    Пробіл · стрибок    S / ↓ · пригнутись    E · взаємодія    F · укус    R · до входу"

func _unhandled_input(event: InputEvent) -> void:
	if leaving or event.is_echo():
		return
	if event.is_action_pressed("respawn"):
		fennec.respawn(START)
	elif event.is_action_pressed("interact"):
		if rest_spot.can_rest(fennec):
			rest_spot.rest(fennec)
			soundscape.play_event("leaves", 0.65)
		elif fennec.position.distance_to(START) < 63.0:
			_travel("res://forest.tscn", "return_from_understory")
		elif fennec.position.distance_to(BASIN_GATE) < 72.0 and trials.completed["roots_gate"]:
			_travel("res://basin.tscn", "enter_from_understory")
		elif fennec.position.distance_to(EAST_GATE) >= 55.0 or trials.completed["roots_upper"]:
			trials.interact(fennec)

func _travel(scene: String, flag: StringName) -> void:
	leaving = true
	get_viewport().set_input_as_handled()
	Trail.travel(self, scene, flag)
