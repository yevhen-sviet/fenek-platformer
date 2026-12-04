extends Node2D

const RouteSign = preload("res://route_sign.gd")
const DescentWeb = preload("res://descent_web.gd")
const Trail = preload("res://trail_transition.gd")

const Fennec = preload("res://fennec.gd")
const RoomSound = preload("res://room_sound.gd")
const SisterReaction = preload("res://sister_reaction.gd")
const RoomTrials = preload("res://room_trials.gd")
const TrialLayouts = preload("res://room_trial_layouts.gd")
const Controls = preload("res://game_input.gd")
const OwlShop = preload("res://owl_shop.gd")
const WoodlandDepth = preload("res://woodland_depth.gd")
const WoodlandVolume = preload("res://woodland_volume.gd")
const WoodlandGround = preload("res://woodland_ground.gd")
const BASIN_PATH := "res://basin.tscn"
const ROOTS_PATH := "res://understory.tscn"
const ROOTS_GUIDANCE := "Спуск до Підліску — у розломі праворуч від сови."
const SAVE_PATH := "user://owl-room.cfg"
const SPAWN := Vector2(85, 456)
const SHOP := Vector2(405, 456)
const OAK_ROOT_DEPTH := 36.0
const LOOKOUT := Vector2(865, 176)
const SISTER_EXIT := Vector2(908, 176)
const TRAIL_MARKER := Vector2(1195, 394)
const COST := 3
const RESCUE_REWARD := 3
const ADVANCED_COST := 2
const ROAR_COST := 4
const EAST_START := Vector2(1450, 452)
const HIGH_BRANCH := Vector2(1535, 253)
const GAP_START := 1710.0
const FAR_BANK := 2310.0
const EAST_END := 2610.0
const BASIN_ENTRY := Vector2(2530, 452)
const ROOTS_ENTRY := Vector2(831, 421)
const ROOTS_RETURN := Vector2(773, 421)
const SHAFT_LEFT := Vector2(802, 418)
const SHAFT_RIGHT := Vector2(860, 424)
const SHOP_SKILLS := ["Подвійний стрибок", "Потрійний стрибок", "Надшвидкість", "Рев · Q"]

@export var ledges: Array[Rect2] = [
	Rect2(500, 385, 126, 28),
	Rect2(642, 317, 117, 28), Rect2(792, 176, 134, 28),
	Rect2(952, 258, 124, 28), Rect2(1155, 394, 188, 42),
	Rect2(1475, 253, 120, 26)
]
@export var branches_grow_left := PackedInt32Array([0, 2])
@export var grove_skyline := PackedVector2Array([
	Vector2(0, 442), Vector2(49, 447), Vector2(72, 456), Vector2(109, 456),
	Vector2(150, 446), Vector2(184, 448), Vector2(210, 452), Vector2(247, 469),
	Vector2(283, 483), Vector2(319, 478), Vector2(349, 463), Vector2(376, 456),
	Vector2(495, 456), Vector2(527, 448), Vector2(568, 428), Vector2(609, 421),
	Vector2(649, 429), Vector2(695, 444), Vector2(731, 437), Vector2(779, 421),
	Vector2(826, 416), Vector2(867, 426), Vector2(914, 450), Vector2(960, 450),
	Vector2(1002, 437), Vector2(1039, 442), Vector2(1084, 455), Vector2(1120, 465)
])
@export var runup_skyline := PackedVector2Array([
	Vector2(1390, 470), Vector2(1410, 461), Vector2(1430, 452), Vector2(1547, 452),
	Vector2(1590, 461), Vector2(1623, 459), Vector2(1653, 452), Vector2(1710, 452)
])
@export var eastern_skyline := PackedVector2Array([
	Vector2(2310, 452), Vector2(2402, 452), Vector2(2428, 448), Vector2(2460, 440),
	Vector2(2485, 443), Vector2(2511, 452), Vector2(2553, 452), Vector2(2582, 442),
	Vector2(2610, 435)
])
@export var finds: PackedVector2Array = [
	Vector2(193, 434), Vector2(556, 358), Vector2(698, 289)
]

var fennec: Fennec
var soundscape: RoomSound
var camera: Camera2D
var backdrop: Sprite2D
var middle: Node2D
var depth: WoodlandDepth
var volume: WoodlandVolume
var flat_canopy_art: Array[Sprite2D] = []
var owl: OwlShop
var motes: Array[Sprite2D] = []
var fog_ribbon: Sprite2D
var hero_light: Sprite2D
var found: Array[int] = []
var trials: RoomTrials
var pinecone: Polygon2D
var wallet := 0
var learned := false
var triple_jump := false
var sprint := false
var roar := false
var reached := false
var reached_high_branch := false
var crossed_gap := false
var sister_rescued := false
var sister: Sprite2D
var sister_reaction: SisterReaction
var cage: Node2D
var pointing_texture: AtlasTexture
var rescue_in_progress := false
var hint_time := 0.0
var time := 0.0
var prompt: Label
var coin_strip: Control
var close_catalogue: Button
var roots_sign: RouteSign
var roots_glow: Sprite2D
var shaft_cover: Node2D
var owl_hint_time := 0.0
var catalogue: PanelContainer
var skill_buttons: Array[Button] = []
var message := ""
var last_camera_x := 480.0
var leaving := false

func _ready() -> void:
	Controls.register()
	_load_progress()
	_build_layers()

	var branch_texture := _art("canopy-branch")
	_build_canopy_supports()
	_build_grove_ground()
	WoodlandGround.build(self, runup_skyline, Color("#aea58e"))
	WoodlandGround.build(self, eastern_skyline, Color("#afa990"))
	for index in ledges.size():
		_build_ledge(ledges[index], branch_texture, index in branches_grow_left)
	_build_rescue()
	_build_eastern_markers()
	_build_trials()

	fennec = Fennec.new()
	add_child(fennec)
	soundscape = RoomSound.attach(self, fennec, "forest") as RoomSound
	var spawn := SPAWN
	if get_tree().get_meta("return_from_basin", false):
		get_tree().remove_meta("return_from_basin")
		spawn = BASIN_ENTRY
	elif get_tree().get_meta("return_from_understory", false):
		get_tree().remove_meta("return_from_understory")
		spawn = ROOTS_RETURN
	fennec.respawn(spawn)
	_apply_skills()
	DescentWeb.place(self, fennec, ROOTS_ENTRY + Vector2(0, 31), 78.0)
	camera = Camera2D.new()
	add_child(camera)
	last_camera_x = clampf(spawn.x + 45.0, 480.0, EAST_END - 480.0)
	camera.position = Vector2(last_camera_x, WoodlandDepth.CAMERA_Y)
	camera.make_current()
	_build_hud()
	roots_sign = RouteSign.place(self, fennec, ROOTS_ENTRY, Vector2.DOWN, false, 115.0)
	roots_sign.set_access(learned)
	RouteSign.place(self, fennec, BASIN_ENTRY, Vector2.RIGHT, false)
	Trail.enter(self)
	if sister_rescued:
		message = "Сестру врятовано."
	elif learned:
		message = "До клітки на верхній гілці веде подвійний стрибок."
	else:
		message = "Виконай три задачі узлісся й відвідай сову."

func _build_trials() -> void:
	var legacy: Array[String] = []
	var ids := ["grove_roots", "grove_leaves", "grove_hollow"]
	for index in found:
		if index < ids.size():
			legacy.append(ids[index])
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	if sister_rescued and not file.has_section_key("trials", "grove_canopy"):
		legacy.append("grove_canopy")
	trials = RoomTrials.new()
	add_child(trials)
	trials.wallet_changed.connect(func(balance: int) -> void: wallet = balance)
	trials.action_taken.connect(_trial_action)
	trials.setup(TrialLayouts.forest(), legacy)
	pinecone = _polygon(self, [Vector2(-7, 0), Vector2(-5, -8), Vector2(0, -11),
		Vector2(5, -8), Vector2(8, 0), Vector2(0, 3)], Color("#95714b"))
	pinecone.position = Vector2(202, 448) if trials.completed["grove_roots"] else Vector2(152, 444)
	if trials.completed["grove_hollow"]:
		_open_root_shortcut()
	if crossed_gap:
		trials.award("grove_ravine", BASIN_ENTRY)

func _trial_action(id: String, step_index: int) -> void:
	if id == "grove_roots" and step_index == 0:
		soundscape.play_event("leaves")
		var roll := create_tween().set_parallel(true)
		roll.tween_property(pinecone, "position", Vector2(202, 448), 0.42)
		roll.tween_property(pinecone, "rotation", TAU, 0.42)
	elif id == "grove_hollow":
		soundscape.play_event("latch", 0.67)
		_open_root_shortcut()

func _open_root_shortcut() -> void:
	_build_ledge(Rect2(617, 397, 131, 18), _art("canopy-branch"), false)

func _art(name: String) -> Texture2D:
	var texture: Texture2D = load("res://art/%s.png" % name)
	var image := texture.get_image()
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = image.get_used_rect()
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
	backdrop.modulate = Color("#d0dce0")
	depth = WoodlandDepth.new()
	add_child(depth)
	depth.build(false, EAST_END)
	volume = WoodlandVolume.new()
	add_child(volume)
	volume.build(false, true)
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
	var tree := _art("hollow-oak")
	var tree_size := Vector2(530, 530) * tree.get_size() / maxf(tree.get_width(), tree.get_height())
	var oak := _image(self, tree, Rect2(Vector2(SHOP.x - tree_size.x * 0.56, 470 + OAK_ROOT_DEPTH - tree_size.y), tree_size))
	oak.z_index = -2
	oak.modulate = Color("#c7bcb4")
	var hollow_light := _image(self, _radial_glow(Color("#d599472a")),
		Rect2(SHOP.x - 117, 349, 143, 125))
	hollow_light.z_index = -1
	owl = OwlShop.new()
	owl.position = Vector2(SHOP.x - 38, 409 + OAK_ROOT_DEPTH)
	owl.z_index = -1
	add_child(owl)
	var passage := _image(self, _art("parallax-roots"), Rect2(706, 357, 104, 75))
	passage.z_index = -2
	passage.modulate = Color("#adab92")
	roots_glow = _image(self, _radial_glow(Color("#dba95b69")), Rect2(798, 399, 65, 65))
	roots_glow.z_index = -1
	var amber := _radial_glow(Color(1.0, 0.61, 0.20, 0.46))
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	hero_light = _image(self, amber, Rect2(Vector2.ZERO, Vector2(120, 94)))
	hero_light.z_index = -1
	hero_light.material = additive
	hero_light.modulate.a = 0.23

	var cool := _radial_glow(Color(0.65, 0.91, 0.72, 0.49))
	for index in 40:
		var mote := _image(middle, cool, Rect2(Vector2.ZERO, Vector2(9, 9)))
		mote.material = additive
		motes.append(mote)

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

func _build_grove_ground() -> void:
	var west := PackedVector2Array()
	var east := PackedVector2Array()
	east.append(SHAFT_RIGHT)
	for point in grove_skyline:
		if point.x < SHAFT_LEFT.x:
			west.append(point)
		elif point.x > SHAFT_RIGHT.x:
			east.append(point)
	west.append(SHAFT_LEFT)
	var tint := Color("#b5a893")
	WoodlandGround.build(self, west, tint)
	WoodlandGround.build(self, east, tint)
	Trail.mark_shaft(self, ROOTS_ENTRY, 225.0)
	if not learned:
		shaft_cover = Node2D.new()
		add_child(shaft_cover)
		WoodlandGround.build(shaft_cover,
			PackedVector2Array([SHAFT_LEFT, Vector2(826, 416), SHAFT_RIGHT]), tint)

func _build_canopy_supports() -> void:
	volume.build_playable_trunk(Vector2(640, 430), 548.0, 42.0)
	volume.build_playable_trunk(Vector2(943, 449), 575.0, 54.0)
	volume.build_playable_trunk(Vector2(1164, 476), 580.0, 38.0)
	volume.build_playable_trunk(Vector2(1490, 452), 552.0, 42.0)
	var trunk := _art("canopy-trunk")
	var placements := [Rect2(510, -124, 260, 581), Rect2(790, -140, 280, 606),
		Rect2(1090, -117, 258, 692), Rect2(1350, -111, 285, 600)]
	var tints := [Color("#b4b1a1"), Color("#b2a898"), Color("#a5a895"), Color("#acb0a1")]
	for index in placements.size():
		var tree := _image(self, trunk, placements[index])
		tree.z_index = -1
		tree.modulate = tints[index]
		flat_canopy_art.append(tree)

func _build_ledge(rect: Rect2, texture: Texture2D, root_on_right: bool) -> void:
	volume.build_playable_branch(rect, root_on_right)
	var branch_width := rect.size.x + 22.0
	var branch_x := rect.position.x - (0.0 if root_on_right else 22.0)
	var branch := _image(self, texture, Rect2(branch_x, rect.position.y - 12.0, branch_width, 52))
	branch.flip_h = root_on_right
	branch.modulate = Color("#c2b190")
	flat_canopy_art.append(branch)
	var body := StaticBody2D.new()
	body.set_meta("footstep_surface", "wood")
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
	sister_reaction = SisterReaction.new(sister, seated, pointing_texture, 6.0)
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
		sister.position = SISTER_EXIT + Vector2(0, -20)

func _rescue_sister() -> void:
	soundscape.play_event("latch")
	sister_rescued = true
	rescue_in_progress = true
	wallet += RESCUE_REWARD
	_save()
	trials.award("grove_canopy", LOOKOUT)
	var scene := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	scene.tween_property(cage, "scale:x", 0.14, 0.35)
	scene.tween_property(sister, "position:x", SISTER_EXIT.x, 0.30)
	scene.tween_callback(_point_east)

func _point_east() -> void:
	rescue_in_progress = false
	hint_time = 2.4
	sister_reaction.point(hint_time)
	message = "Сестру врятовано."

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#192827f2")
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	prompt = Label.new()
	prompt.text = "E · Відкрити навички"
	prompt.position = SHOP + Vector2(-85, -95)
	prompt.z_index = 8
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_color_override("font_outline_color", Color("#152524"))
	prompt.add_theme_constant_override("outline_size", 7)
	add_child(prompt)
	catalogue = PanelContainer.new()
	catalogue.position = Vector2(20, 64)
	catalogue.add_theme_stylebox_override("panel", style)
	layer.add_child(catalogue)
	var entries := VBoxContainer.new()
	catalogue.add_child(entries)
	coin_strip = Control.new()
	coin_strip.custom_minimum_size = Vector2(192, 18)
	coin_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_strip.draw.connect(_draw_wallet)
	entries.add_child(coin_strip)
	for index in SHOP_SKILLS.size():
		var button := Button.new()
		button.custom_minimum_size = Vector2(192, 46)
		button.draw.connect(_draw_skill.bind(button, index))
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(_buy_skill.bind(index))
		entries.add_child(button)
		skill_buttons.append(button)
	var close := Button.new()
	close.custom_minimum_size.y = 31
	close.draw.connect(func() -> void:
		var at := close.size * 0.5
		close.draw_line(at + Vector2(-6, -6), at + Vector2(6, 6), Color.WHITE, 2.0, true)
		close.draw_line(at + Vector2(-6, 6), at + Vector2(6, -6), Color.WHITE, 2.0, true))
	close.focus_mode = Control.FOCUS_ALL
	close_catalogue = close
	close.pressed.connect(_set_catalogue.bind(false))
	entries.add_child(close)
	catalogue.hide()

func _set_catalogue(open: bool) -> void:
	catalogue.visible = open
	prompt.visible = not open and fennec.position.distance_to(SHOP) < 66.0
	fennec.set_physics_process(not open)
	fennec.set_process_unhandled_input(not open)
	if open:
		fennec.velocity = Vector2.ZERO
		fennec.jump_buffer = 0.0
		_refresh_catalogue()

func _refresh_catalogue() -> void:
	coin_strip.custom_minimum_size.y = 18.0 + 12.0 * floorf(wallet / 14.0)
	coin_strip.queue_redraw()
	var owned := [learned, triple_jump, sprint, roar]
	for index in skill_buttons.size():
		var cost := _skill_cost(index)
		var prerequisite := index == 0 or (sister_rescued and (index != 3 or (sprint and triple_jump)))
		skill_buttons[index].set_meta("owned", owned[index])
		skill_buttons[index].set_meta("locked", not prerequisite)
		skill_buttons[index].disabled = owned[index] or not prerequisite or wallet < cost
		skill_buttons[index].focus_mode = Control.FOCUS_NONE if skill_buttons[index].disabled else Control.FOCUS_ALL
		skill_buttons[index].queue_redraw()
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not catalogue.is_ancestor_of(focused) or (focused is Button and focused.disabled):
		var next_button := close_catalogue
		for button in skill_buttons:
			if not button.disabled:
				next_button = button
				break
		next_button.grab_focus()

func _draw_wallet() -> void:
	var gold := Color("#ebd29c")
	coin_strip.draw_circle(Vector2(8, 8), 5, gold, false, 1.5, true)
	for coin in wallet:
		var at := Vector2(25 + (coin % 14) * 11, 8 + floorf(coin / 14.0) * 12)
		coin_strip.draw_circle(at, 3.4, gold, true, -1.0, true)

func _draw_skill(button: Button, index: int) -> void:
	var color := Color("#ebd29c") if not button.disabled else Color("#a3a99a")
	var at := Vector2(25, button.size.y * 0.5)
	if index < 2:
		for step in index + 2:
			var tip := at + Vector2(0, -8 + step * 8)
			button.draw_polyline(PackedVector2Array([tip + Vector2(-7, 5), tip, tip + Vector2(7, 5)]), color, 2.0, true)
	elif index == 2:
		for step in 3:
			var x := at.x - 12 + step * 8
			button.draw_line(Vector2(x, at.y + 5), Vector2(x + 10, at.y - 5), color, 2.0, true)
	else:
		for radius in [5, 9, 14]:
			button.draw_arc(at, radius, -0.75, 0.75, 12, color, 1.8, true)
	if button.get_meta("locked", false):
		RouteSign.draw_lock(button, Vector2(154, at.y), color)
	elif button.get_meta("owned", false):
		button.draw_polyline(PackedVector2Array([Vector2(146, at.y), Vector2(151, at.y + 5),
			Vector2(164, at.y - 7)]), color, 2.0, true)
	else:
		for coin in _skill_cost(index):
			var center := Vector2(104 + coin * 18, at.y)
			button.draw_circle(center, 5.0, color, coin < wallet, -1.0 if coin < wallet else 1.3, true)

func _skill_cost(index: int) -> int:
	return [COST, ADVANCED_COST, ADVANCED_COST, ROAR_COST][index]

func _process(delta: float) -> void:
	time += delta
	if not rescue_in_progress:
		var sister_home := SISTER_EXIT if sister_rescued else LOOKOUT + Vector2(9, -4)
		sister_reaction.update(delta, fennec.position, sister_home, sister_rescued, TRAIL_MARKER)
	hint_time = maxf(hint_time - delta, 0.0)
	var camera_target := fennec.position.x + 45.0
	if hint_time > 0.0:
		camera_target = lerpf(camera_target, TRAIL_MARKER.x, 0.64)
	last_camera_x = lerpf(last_camera_x, clampf(camera_target, 480.0, EAST_END - 480.0), minf(delta * 6.0, 1.0))
	camera.position.x = last_camera_x
	backdrop.position.x = 680.0 + (last_camera_x - 480.0) * 0.60
	middle.position.x = (last_camera_x - 480.0) * 0.43
	depth.follow(last_camera_x, time)
	volume.follow(camera.position)
	for fallback in flat_canopy_art:
		fallback.visible = volume.stage == null or not volume.enabled
	fog_ribbon.position.y = 315.0 + sin(time * 0.54) * 19.0
	hero_light.position = fennec.position + Vector2(0, -26)
	hero_light.modulate.a = 0.18 + clampf((absf(fennec.velocity.x) - 255.0) / 435.0, 0.0, 1.0) * 0.26
	roots_glow.modulate.a = 0.9 if learned else 0.32
	owl_hint_time = maxf(0.0, owl_hint_time - delta)
	owl.follow_fennec(fennec.position, SHOP, delta, owl_hint_time > 0.0)
	for index in motes.size():
		var phase := index * 2.399
		motes[index].position = Vector2(fposmod(index * 151.7 + time * 8.0, 2300.0),
			44.0 + fposmod(index * 73.1, 396.0) + sin(time * 0.8 + phase) * 20.0)
		motes[index].modulate.a = 0.29 + sin(time * 1.6 + phase) * 0.19

	trials.update(fennec, delta)
	if not reached and fennec.is_on_floor() and fennec.position.distance_to(LOOKOUT) < 70.0:
		reached = true
		_save()
	if not leaving and learned and fennec.velocity.y > 0.0 and fennec.position.y > 526.0 and fennec.position.x > SHAFT_LEFT.x and fennec.position.x < SHAFT_RIGHT.x:
		leaving = true
		Trail.drop(self, ROOTS_PATH, fennec.velocity, fennec.facing)
		return
	if fennec.position.y > 595.0:
		fennec.respawn(EAST_START if fennec.position.x >= EAST_START.x else SPAWN)
	if fennec.is_on_floor() and not reached_high_branch and fennec.position.distance_to(HIGH_BRANCH) < 61.0:
		reached_high_branch = true
		message = "Верхню гілку досягнуто."
		_save()
	if fennec.is_on_floor() and not crossed_gap and fennec.position.x >= FAR_BANK:
		crossed_gap = true
		message = "Яр позаду."
		_save()
		trials.award("grove_ravine", fennec.position)
	fennec.position.x = clampf(fennec.position.x, 12.0, EAST_END - 12.0)
	if not leaving and not catalogue.visible and fennec.is_on_floor() and fennec.velocity.x > 0.0:
		if fennec.position.x > BASIN_ENTRY.x + 42.0:
			_travel(BASIN_PATH, &"enter_from_forest")
	prompt.visible = not catalogue.visible and fennec.position.distance_to(SHOP) < 66.0

func _input(event: InputEvent) -> void:
	if prompt == null:
		return
	var key_hint := ""
	if event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed:
		key_hint = "E"
	elif event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion and absf(event.axis_value) > 0.52:
		var device := Input.get_joy_name(event.device).to_lower()
		key_hint = "△" if ("playstation" in device or "dualshock" in device or "dualsense" in device or "sony" in device) else "Y"
	if not key_hint.is_empty():
		var caption := key_hint + " · Відкрити навички"
		if prompt.text != caption:
			prompt.text = caption

func _unhandled_input(event: InputEvent) -> void:
	if leaving or fennec == null or event.is_echo():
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
			if trials.progress["grove_canopy"] > 0:
				_rescue_sister()
		elif sister_rescued and not rescue_in_progress and fennec.position.distance_to(SISTER_EXIT) < 55.0:
			_point_east()
		elif fennec.position.distance_to(BASIN_ENTRY) < 78.0:
			_travel(BASIN_PATH, &"enter_from_forest")
		else:
			trials.interact(fennec)

func _travel(scene: String, arrival: StringName) -> void:
	leaving = true
	get_viewport().set_input_as_handled()
	Trail.travel(self, scene, arrival)

func _buy_skill(index: int) -> void:
	if not catalogue.visible or skill_buttons[index].disabled:
		return
	wallet -= _skill_cost(index)
	match index:
		0:
			learned = true
			roots_sign.set_access(true)
			if is_instance_valid(shaft_cover):
				shaft_cover.queue_free()
				shaft_cover = null
			owl_hint_time = 3.0
			message = ROOTS_GUIDANCE
		1:
			triple_jump = true
			message = "Використай третій стрибок під високою гілкою."
		2:
			sprint = true
			message = "Натисни Shift перед краєм яру. Розгін триває до 2 секунд."
		3:
			roar = true
			message = "Q · Рев на мить розсіює пориви пари."
	_apply_skills()
	_save()
	_refresh_catalogue()

func _apply_skills() -> void:
	fennec.jump_limit = 3 if triple_jump else (2 if learned else 1)
	fennec.sprint_unlocked = sprint
	fennec.roar_unlocked = roar

func _save() -> void:
	var config := ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("room", "wallet", wallet)
	config.set_value("room", "found", found)
	config.set_value("room", "learned", learned)
	config.set_value("room", "triple_jump", triple_jump)
	config.set_value("room", "sprint", sprint)
	config.set_value("room", "roar", roar)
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
	roar = bool(config.get_value("room", "roar", false))
	reached = bool(config.get_value("room", "reached", false))
	sister_rescued = bool(config.get_value("room", "sister_rescued", false))
	reached_high_branch = bool(config.get_value("room", "reached_high_branch", false))
	crossed_gap = bool(config.get_value("room", "crossed_gap", false))
	var stored: Array = config.get_value("room", "found", [])
	for index in stored:
		if typeof(index) == TYPE_INT and index >= 0 and index < finds.size() and index not in found:
			found.append(index)
