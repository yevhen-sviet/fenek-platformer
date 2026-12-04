extends Node2D

const RouteSign = preload("res://route_sign.gd")

const Fennec = preload("res://fennec.gd")
const Controls = preload("res://game_input.gd")
const Trials = preload("res://room_trials.gd")
const Layouts = preload("res://room_trial_layouts.gd")
const Ground = preload("res://woodland_ground.gd")
const Depth = preload("res://woodland_depth.gd")
const Volume = preload("res://woodland_volume.gd")
const Encounters = preload("res://basin_encounter.gd")
const RoomSound = preload("res://room_sound.gd")
const Trail = preload("res://trail_transition.gd")
const WATER = preload("res://basin_water.gdshader")
const Panorama = preload("res://art/twilight-forest.png")
const Trunk = preload("res://art/canopy-trunk.png")
const Branch = preload("res://art/canopy-branch.png")
const Ferns = preload("res://art/fern-framing.png")
const START := Vector2(106, 435)
const CAMP := Vector2(1820, 431)
const FAR_TRAIL := Vector2(3975, 422)
const WORLD_END := 4310.0

var fennec: Fennec
var trials: Trials
var encounters: Encounters
var camera: Camera2D
var backdrop: Sprite2D
var exit_sign: RouteSign
var depth: Depth
var volume: Volume
var branches: Array[Sprite2D] = []
var bridge: StaticBody2D
var checkpoint := START
var caption: Label
var clock := 0.0
var leaving := false

func _ready() -> void:
	Controls.register()
	_build_landscape()
	trials = Trials.new()
	add_child(trials)
	trials.setup(Layouts.moss_creek())
	if trials.completed["moss_stones"]:
		_lower_branch()
	trials.task_completed.connect(_on_task_completed)
	fennec = Fennec.new()
	add_child(fennec)
	fennec.respawn(START)
	Trail.arrive_below(fennec, START)
	var save := ConfigFile.new()
	save.load(Trials.SAVE_PATH)
	fennec.jump_limit = 3 if save.get_value("room", "triple_jump", false) else 2
	fennec.sprint_unlocked = bool(save.get_value("room", "sprint", false))
	var sounds := RoomSound.attach(self, fennec, "forest") as RoomSound
	encounters = Encounters.new()
	add_child(encounters)
	encounters.configure(fennec, trials, sounds, "moss")
	fennec.exhausted.connect(_recover_at_checkpoint)
	camera = Camera2D.new()
	camera.position = Vector2(480, 270)
	add_child(camera)
	camera.make_current()
	RouteSign.place(self, fennec, START, "←", "Підлісок", "Йди стежкою ліворуч")
	exit_sign = RouteSign.place(self, fennec, FAR_TRAIL, "→", "Підлісок", "E · Коротка стежка")
	_build_hud()
	Trail.enter(self)

func _build_landscape() -> void:
	backdrop = _sprite(Panorama, Rect2(-125, -60, 3050, 660), -20, Color("#6f9e89"))
	depth = Depth.new()
	add_child(depth)
	depth.build(false, WORLD_END)
	volume = Volume.new()
	add_child(volume)
	volume.build(false, true, false)
	volume.tint_timber(Vector3(0.65, 0.80, 0.66))
	var water := Polygon2D.new()
	water.polygon = PackedVector2Array([Vector2(1410, 478), Vector2(1640, 478),
		Vector2(1640, 565), Vector2(1410, 565)])
	water.uv = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	water.z_index = -5
	var ripple := ShaderMaterial.new()
	ripple.shader = WATER
	ripple.set_shader_parameter("recovering", true)
	water.material = ripple
	add_child(water)
	Ground.build(self, PackedVector2Array([
		Vector2(0, 421), Vector2(75, 435), Vector2(175, 435), Vector2(280, 454),
		Vector2(400, 444), Vector2(530, 420), Vector2(640, 434), Vector2(900, 434),
		Vector2(1060, 414), Vector2(1170, 429), Vector2(1290, 436), Vector2(1430, 428)
	]), Color("#8d9f7d"))
	Ground.build(self, PackedVector2Array([
		Vector2(1610, 451), Vector2(1740, 438), Vector2(1820, 431), Vector2(1970, 423),
		Vector2(2140, 451), Vector2(2320, 439), Vector2(2430, 422), Vector2(2630, 430),
		Vector2(2800, 416), Vector2(2950, 435), Vector2(3040, 433), Vector2(3340, 433),
		Vector2(3510, 451), Vector2(3630, 434), Vector2(3760, 438), Vector2(3975, 422),
		Vector2(4160, 418), Vector2(4310, 438)
	]), Color("#8b9b79"))
	for tree in [Vector2(933, 431), Vector2(2485, 427), Vector2(2720, 425), Vector2(3600, 443)]:
		_sprite(Trunk, Rect2(tree - Vector2(79, 538), Vector2(158, 547)), -2, Color("#91a58a"))
		volume.build_playable_trunk(tree, 520.0, 38.0)
	_platform(Rect2(760, 347, 176, 34), true)
	_wall_face(Rect2(2444, 152, 40, 232))
	_wall_face(Rect2(2639, 109, 39, 249))
	_platform(Rect2(2350, 361, 139, 34), true)
	_platform(Rect2(2485, 305, 154, 34), false)
	_platform(Rect2(2600, 246, 122, 34), true)
	_platform(Rect2(3470, 363, 134, 34), true)
	for cover in [Rect2(613, 395, 160, 49), Rect2(752, 396, 158, 48),
		Rect2(3002, 392, 171, 53), Rect2(3148, 398, 169, 44)]:
		_sprite(Ferns, cover, 2, Color(0.62, 0.77, 0.63, 0.74))

func _sprite(art: Texture2D, box: Rect2, order: int, tint: Color) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.position = box.get_center()
	sprite.scale = box.size / art.get_size()
	sprite.z_index = order
	sprite.modulate = tint
	add_child(sprite)
	return sprite

func _wall_face(box: Rect2) -> void:
	_sprite(Trunk, box.grow_individual(13, 36, 13, 18), -1, Color("#a49b79"))
	var wall := StaticBody2D.new()
	wall.position = box.get_center()
	wall.set_meta("wall_jump", true)
	wall.set_meta("footstep_surface", "wood")
	add_child(wall)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = box.size
	collision.shape = shape
	wall.add_child(collision)

func _platform(box: Rect2, right: bool) -> StaticBody2D:
	volume.build_playable_branch(box, right)
	var flat := _sprite(Branch, box.grow_individual(0, 9, 0, 0), 0, Color("#96a57e"))
	flat.flip_h = right
	branches.append(flat)
	var body := StaticBody2D.new()
	body.position = box.position
	body.set_meta("footstep_surface", "wood")
	add_child(body)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(box.size.x, 14)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = Vector2(box.size.x * 0.5, 7)
	collision.one_way_collision = true
	body.add_child(collision)
	return body

func _on_task_completed(id: String) -> void:
	if id == "moss_stones":
		_lower_branch()

func _lower_branch() -> void:
	if bridge == null:
		volume.build_root_support(Vector2(1620, 450), 22.0, Vector2(1625, 416))
		bridge = _platform(Rect2(1434, 412, 192, 34), true)

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var title := Label.new()
	title.text = "Моховий струмок"
	title.position = Vector2(140, 19)
	hud.add_child(title)
	caption = Label.new()
	caption.position = Vector2(20, 489)
	caption.add_theme_color_override("font_shadow_color", Color.BLACK)
	caption.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(caption)

func _physics_process(_delta: float) -> void:
	if leaving:
		return
	if fennec.position.y > 552.0:
		_recover_at_checkpoint()
	fennec.position.x = clampf(fennec.position.x, 12.0, WORLD_END - 12.0)
	if fennec.is_on_floor():
		if fennec.position.distance_to(CAMP) < 70.0:
			checkpoint = CAMP
		elif fennec.position.x < 52.0 and fennec.velocity.x < 0:
			_go_back()

func _recover_at_checkpoint() -> void:
	fennec.respawn(checkpoint)
	encounters.reset_contact()

func _process(delta: float) -> void:
	clock += delta
	trials.update(fennec, delta)
	exit_sign.set_access(trials.completed["moss_lookout"], "E · Відкрити коротку стежку")
	camera.position.x = lerpf(camera.position.x, clampf(fennec.position.x + 54.0, 480.0, WORLD_END - 480.0), minf(delta * 6.0, 1.0))
	backdrop.position.x = 1300.0 + (camera.position.x - 480.0) * 0.52
	depth.follow(camera.position.x, clock)
	volume.follow(camera.position)
	for fallback in branches:
		fallback.visible = volume.stage == null or not volume.enabled
	var hint := "Стежка вздовж струмка веде до гребеня."
	if fennec.position.x < 168.0:
		hint = "Ліворуч — назад до Підліску."
	elif fennec.position.x > 585.0 and fennec.position.x < 950.0:
		hint = "S / ↓ · Прокрадись у папороті або перестрибни жука."
	elif fennec.position.x > 2390.0 and fennec.position.x < 2750.0:
		hint = "Пробіл біля стовбура · відштовхнись до протилежної стіни."
	elif fennec.position.x > 2990.0 and fennec.position.x < 3360.0:
		hint = "У жука міцний панцир. Настрибни зверху або кусай ззаду."
	elif fennec.position.distance_to(FAR_TRAIL) < 94.0 and trials.completed["moss_lookout"]:
		hint = "E · Повернутися короткою стежкою до Підліску"
	caption.text = hint + "
A/D або ←/→ · рух    Пробіл · стрибок    S / ↓ · пригнутись    E · взаємодія    F · укус    R · до входу"

func _unhandled_input(event: InputEvent) -> void:
	if leaving or event.is_echo():
		return
	if event.is_action_pressed("respawn"):
		fennec.respawn(START)
	elif event.is_action_pressed("interact"):
		if fennec.position.distance_to(FAR_TRAIL) < 72.0 and trials.completed["moss_lookout"]:
			_go_back()
		else:
			trials.interact(fennec)

func _go_back() -> void:
	leaving = true
	get_viewport().set_input_as_handled()
	Trail.travel(self, "res://understory.tscn", &"return_from_moss_creek")
