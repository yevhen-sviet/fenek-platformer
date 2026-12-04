extends Node2D

const Fennec = preload("res://fennec.gd")
const Controls = preload("res://game_input.gd")
const Trials = preload("res://room_trials.gd")
const Layouts = preload("res://room_trial_layouts.gd")
const Ground = preload("res://woodland_ground.gd")
const Depth = preload("res://woodland_depth.gd")
const Sound = preload("res://room_sound.gd")
const Trail = preload("res://trail_transition.gd")
const Signpost = preload("res://route_sign.gd")
const WOODS = preload("res://art/twilight-forest.png")
const ROOTS = preload("res://art/understory.png")
const BRANCH = preload("res://art/canopy-branch.png")
const TRUNK = preload("res://art/canopy-trunk.png")
const FERNS = preload("res://art/fern-framing.png")
const START := Vector2(110, 440)
const END := Vector2(3930, 440)
const WIDTH := 4050.0
const GATES := [785.0, 1395.0, 2150.0, 2960.0, 3770.0]
const SIGNALS := [Color("#efc176"), Color("#9fc7bd"), Color("#dcb1b8"), Color("#bfc588"), Color("#efaa79")]

@export var terraces := false
var fennec: Fennec
var trials: Trials
var soundscape: Sound
var camera: Camera2D
var backdrop: Sprite2D
var depth: Depth
var exit_sign: Signpost
var gates: Array[StaticBody2D] = []
var glyphs: Array[Node2D] = []
var clock := 0.0
var leaving := false

func _ready() -> void:
	Controls.register()
	_build_landscape()
	trials = Trials.new()
	add_child(trials)
	trials.setup(Layouts.forest_puzzles(terraces))
	trials.action_taken.connect(_pulse)
	trials.task_completed.connect(_unlock)
	_build_puzzles()

	fennec = Fennec.new()
	add_child(fennec)
	var save := ConfigFile.new()
	save.load(Trials.SAVE_PATH)
	fennec.jump_limit = 3 if save.get_value("room", "triple_jump", false) else 2
	fennec.sprint_unlocked = bool(save.get_value("room", "sprint", false))
	var arrival := START
	if get_tree().has_meta(&"return_from_terraces"):
		get_tree().remove_meta(&"return_from_terraces")
		arrival = END
	get_tree().remove_meta(&"enter_reeds")
	get_tree().remove_meta(&"enter_terraces")
	fennec.respawn(arrival)
	soundscape = Sound.attach(self, fennec, "forest") as Sound
	camera = Camera2D.new()
	camera.position = Vector2(clampf(arrival.x, 480.0, WIDTH - 480.0), Depth.CAMERA_Y)
	add_child(camera)
	camera.make_current()
	Signpost.place(self, fennec, START, Vector2.LEFT)
	exit_sign = Signpost.place(self, fennec, END, Vector2.RIGHT)
	Trail.enter(self)

func _build_landscape() -> void:
	var theme := Color("#91a99e") if terraces else Color("#81aa7a")
	backdrop = _sprite(self, ROOTS if terraces else WOODS, Rect2(-90, -44, 2970, 625), -20, theme)
	depth = Depth.new()
	add_child(depth)
	depth.build(terraces, WIDTH)
	var skyline := PackedVector2Array([Vector2(0, 440), START])
	for x in [220, 885, 1473, 2240, 3040]:
		skyline.append(Vector2(x, 440))
		skyline.append(Vector2(x + 76, 459 if terraces else 455))
		skyline.append(Vector2(x + 154, 440))
	skyline.append(Vector2(WIDTH, 440))
	Ground.build(self, skyline, theme)
	if terraces:
		_platform(Rect2(560, 370, 130, 30))
		_platform(Rect2(1011, 374, 116, 31))
	else:
		var low_root := _body(Rect2(1760, 391, 108, 27), false)
		_sprite(low_root, BRANCH, Rect2(-65, -17, 134, 35), 2, theme)
	_platform(Rect2(2470, 375 if terraces else 368, 157, 36))
	_platform(Rect2(2680, 311 if terraces else 309, 153, 36))
	if not terraces:
		_platform(Rect2(3490, 370, 161, 35))
	for x in [290, 920, 1710, 2330, 3090, 3860]:
		_sprite(self, FERNS, Rect2(x - 110, 420, 220, 79), 1, Color(theme, 0.84))
		_landmark(Vector2(x, 444))

func _landmark(at: Vector2) -> void:
	var scenery := Node2D.new()
	scenery.position = at
	scenery.z_index = -1
	add_child(scenery)
	if terraces:
		for index in 3:
			var stone := Polygon2D.new()
			stone.position = Vector2((index - 1) * 32, -index * 8)
			stone.polygon = PackedVector2Array([Vector2(-26, 4), Vector2(-21, -19), Vector2(1, -32),
				Vector2(25, -19), Vector2(23, 4)])
			stone.color = Color("#677776").darkened(index * 0.072)
			scenery.add_child(stone)
	else:
		for index in 9:
			var stem := Line2D.new()
			var x := (index - 4) * 9.0
			var height := 18.0 + fposmod(index * 17.0, 37.0)
			stem.points = PackedVector2Array([Vector2(x, 2), Vector2(x + 2, -height * 0.55), Vector2(x + 7, -height)])
			stem.default_color = Color("#6a8667")
			stem.width = 2.2
			stem.antialiased = true
			scenery.add_child(stem)
			var tuft := Polygon2D.new()
			tuft.position = Vector2(x + 7, -height)
			tuft.polygon = PackedVector2Array([Vector2(-3, 5), Vector2(-2, -7), Vector2(1, -10),
				Vector2(4, -4), Vector2(2, 5)])
			tuft.color = Color("#969174")
			scenery.add_child(tuft)

func _sprite(parent: Node, texture: Texture2D, box: Rect2, order: int, tint: Color) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = texture
	art.position = box.get_center()
	art.scale = box.size / texture.get_size()
	art.z_index = order
	art.modulate = tint
	parent.add_child(art)
	return art

func _body(box: Rect2, one_way: bool) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = box.get_center()
	add_child(body)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = box.size
	collision.shape = shape
	collision.one_way_collision = one_way
	body.add_child(collision)
	return body

func _platform(box: Rect2) -> void:
	var limb := _body(box, true)
	var tint := Color("#a3a08d") if terraces else Color("#a4b18b")
	limb.set_meta("footstep_surface", "wood")
	_sprite(limb, BRANCH, Rect2(-box.size * 0.5 - Vector2(0, 5), box.size), 0, tint)
	_sprite(self, TRUNK, Rect2(box.end.x - 55, 62, 103, 400), -2, tint.darkened(0.17))

func _build_puzzles() -> void:
	for index in GATES.size():
		var center := Vector2(GATES[index], 356)
		var gate := _body(Rect2(center - Vector2(12, 151), Vector2(24, 245)), false)
		_sprite(gate, TRUNK, Rect2(-29, -142, 57, 245), 1, SIGNALS[index].darkened(0.27))
		gates.append(gate)
		var circuit := Node2D.new()
		circuit.z_index = 3
		add_child(circuit)
		glyphs.append(circuit)
		circuit.draw.connect(_draw_circuit.bind(circuit, index))
		if trials.completed[trials.tasks[index].id]:
			_open(index, false)

func _draw_circuit(item: Node2D, index: int) -> void:
	var task: Dictionary = trials.tasks[index]
	var gate_at := Vector2(GATES[index], 390)
	var active := int(trials.progress[task.id])
	var completed := bool(trials.completed[task.id])
	var color: Color = SIGNALS[index]
	var points := PackedVector2Array()
	for step in task.steps:
		points.append(step.at + Vector2(0, -4))
	points.append(gate_at)
	item.draw_polyline(points, Color(color, 0.36 if completed else 0.20), 1.8, true)
	for step in task.steps.size():
		var station_at := points[step]
		item.draw_arc(station_at, 11.0, 0, TAU, 22, Color(color, 0.84 if step <= active or completed else 0.32), 1.5, true)
		if step < active or completed:
			item.draw_circle(station_at, 3.8, color, true, -1.0, true)
	for segment in task.steps.size():
		var filled: bool = completed or segment < active
		item.draw_circle(gate_at + Vector2(0, -18 * segment), 5, color, filled, -1.0 if filled else 1.7, true)

func _pulse(id: String, _step: int) -> void:
	var index := _index(id)
	glyphs[index].queue_redraw()
	soundscape.play_event("latch", 0.63)

func _unlock(id: String) -> void:
	_open(_index(id), true)

func _index(id: String) -> int:
	return int(id.get_slice("_", 1))

func _open(index: int, animate: bool) -> void:
	var gate := gates[index]
	var collider := gate.get_child(0) as CollisionShape2D
	collider.set_deferred("disabled", true)
	if animate:
		gate.z_index = -2
		gate.get_child(1).z_index = 0
		var slide := create_tween().set_trans(Tween.TRANS_SINE)
		slide.tween_property(gate, "position:y", gate.position.y + 280.0, 0.46)
		slide.tween_callback(gate.hide)
	else:
		gate.hide()
	glyphs[index].queue_redraw()

func _physics_process(_delta: float) -> void:
	if leaving:
		return
	if fennec.is_on_floor():
		if fennec.position.x < 52.0 and fennec.velocity.x < 0:
			_go("res://reed_hollows.tscn" if terraces else "res://moss_creek.tscn",
				&"return_from_terraces" if terraces else &"return_from_reeds")
		elif fennec.position.x >= END.x and fennec.velocity.x > 0 and _all_solved():
			_go("res://moss_creek.tscn" if terraces else "res://stone_terraces.tscn",
				&"return_from_reeds" if terraces else &"enter_terraces")
	fennec.position.x = clampf(fennec.position.x, 10.0, WIDTH - 10.0)

func _all_solved() -> bool:
	return not trials.completed.values().has(false)

func _process(delta: float) -> void:
	clock += delta
	trials.update(fennec, delta)
	exit_sign.set_access(_all_solved())
	camera.position.x = lerpf(camera.position.x, clampf(fennec.position.x + 55.0, 480.0, WIDTH - 480.0), minf(delta * 6.0, 1.0))
	backdrop.position.x = 1300.0 + (camera.position.x - 480.0) * 0.55
	depth.follow(camera.position.x, clock)

func _unhandled_input(event: InputEvent) -> void:
	if leaving or event.is_echo():
		return
	if event.is_action_pressed("respawn"):
		fennec.respawn(START)
	elif event.is_action_pressed("interact"):
		trials.interact(fennec)

func _go(scene: String, flag: StringName) -> void:
	leaving = true
	Trail.travel(self, scene, flag)
