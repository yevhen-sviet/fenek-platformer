extends Node2D

signal wallet_changed(balance: int)
signal task_completed(id: String)
signal action_taken(id: String, step_index: int)

const SAVE_PATH := "user://owl-room.cfg"
const GOLD := Color("#e8bf72")
const COPPER := Color("#ae8c66")

var tasks: Array = []
var completed: Dictionary = {}
var progress: Dictionary = {}
var markers: Dictionary = {}
var wallet := 0
var toast_time := 0.0
var clock := 0.0
var display: Label

func setup(layout: Array, legacy: Array[String] = []) -> void:
	tasks = layout
	var hud := CanvasLayer.new()
	add_child(hud)
	display = Label.new()
	display.position = Vector2(21, 54)
	display.add_theme_color_override("font_shadow_color", Color.BLACK)
	display.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(display)
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	wallet = int(file.get_value("room", "wallet", 0))
	for task in tasks:
		var id: String = task.id
		completed[id] = bool(file.get_value("trials", id, false)) or id in legacy
		if id in legacy:
			file.set_value("trials", id, true)
		progress[id] = 0
		var icons: Array[Node2D] = []
		for step in task.steps:
			var icon := _marker(step.at, step.mode == "press")
			icons.append(icon)
		markers[id] = icons
		_refresh(id)
	if not legacy.is_empty():
		var result := file.save(SAVE_PATH)
		if result != OK:
			push_warning("Не вдалося перенести монети: %s" % error_string(result))

func _marker(at: Vector2, interactable: bool) -> Node2D:
	var root := Node2D.new()
	root.position = at + Vector2(0, -9)
	root.z_index = 3
	add_child(root)
	var rim := Line2D.new()
	rim.points = PackedVector2Array([Vector2(-6, 0), Vector2(0, -7), Vector2(6, 0), Vector2(0, 7), Vector2(-6, 0)])
	rim.width = 1.6
	rim.antialiased = true
	rim.default_color = GOLD if interactable else COPPER
	root.add_child(rim)
	if interactable:
		var stem := Line2D.new()
		stem.points = PackedVector2Array([Vector2(0, -5), Vector2(0, 5)])
		stem.width = 1.5
		stem.default_color = GOLD
		root.add_child(stem)
	return root

func _refresh(id: String) -> void:
	var icons: Array = markers[id]
	for index in icons.size():
		icons[index].visible = not completed[id] and index == progress[id]

func update(actor: CharacterBody2D, delta: float) -> void:
	clock += delta
	toast_time = maxf(0.0, toast_time - delta)
	for task in tasks:
		var id: String = task.id
		if completed[id] or task.steps.is_empty():
			continue
		var step: Dictionary = task.steps[progress[id]]
		var icon: Node2D = markers[id][progress[id]]
		icon.modulate.a = 0.80 + 0.16 * sin(clock * 4.0)
		var stance_matches: bool = step.mode == "land" or (step.mode == "crouch" and actor.get("crouched") == true)
		if stance_matches and actor.is_on_floor() and actor.position.distance_to(step.at) <= step.get("radius", 28.0):
			_advance(task, actor.position)
	display.text = caption(actor.position)

func interact(actor: CharacterBody2D) -> bool:
	var closest := 48.0
	var candidate: Dictionary = {}
	for task in tasks:
		if completed[task.id] or task.steps.is_empty():
			continue
		var step: Dictionary = task.steps[progress[task.id]]
		var distance := actor.position.distance_to(step.at)
		if step.mode == "press" and distance < closest:
			closest = distance
			candidate = task
	if candidate.is_empty():
		return false
	_advance(candidate, actor.position)
	return true

func _advance(task: Dictionary, reward_at: Vector2) -> void:
	var id: String = task.id
	var index: int = progress[id]
	action_taken.emit(id, index)
	progress[id] = index + 1
	if progress[id] >= task.steps.size():
		award(id, reward_at)
		# A failed write leaves the final step available for a retry.
		if not completed[id]:
			progress[id] = index
	else:
		_refresh(id)

func award(id: String, at: Vector2) -> void:
	if not completed.has(id) or completed[id]:
		return
	if not _record_coin("trials", id, at):
		return
	completed[id] = true
	_refresh(id)
	task_completed.emit(id)

func award_bonus(id: String, at: Vector2) -> bool:
	return _record_coin("enemy_rewards", id, at)

func _record_coin(section: String, id: String, at: Vector2) -> bool:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	if file.get_value(section, id, false):
		return true
	var balance := int(file.get_value("room", "wallet", 0)) + 1
	file.set_value("room", "wallet", balance)
	file.set_value(section, id, true)
	var result := file.save(SAVE_PATH)
	if result != OK:
		push_warning("Не вдалося записати монету: %s" % error_string(result))
		return false
	wallet = balance
	toast_time = 2.2
	_show_coin(at)
	wallet_changed.emit(wallet)
	return true

func _show_coin(at: Vector2) -> void:
	var coin := Polygon2D.new()
	var shape := PackedVector2Array()
	for index in 12:
		shape.append(Vector2.from_angle(TAU * index / 12.0) * Vector2(6, 8))
	coin.polygon = shape
	coin.color = GOLD
	coin.position = at + Vector2(0, -48)
	coin.z_index = 6
	add_child(coin)
	var motion := create_tween().set_parallel(true)
	motion.tween_property(coin, "position:y", coin.position.y - 27.0, 0.72)
	motion.tween_property(coin, "modulate:a", 0.0, 0.72).set_ease(Tween.EASE_IN)
	motion.chain().tween_callback(coin.queue_free)

func caption(at: Vector2) -> String:
	if toast_time > 0.0:
		return "+1 монета для совиної крамниці"
	var selected: Dictionary = {}
	var distance := INF
	for task in tasks:
		var anchor: Vector2 = task.anchor
		if not task.steps.is_empty() and not completed[task.id]:
			anchor = task.steps[progress[task.id]].at
		var candidate := (anchor - at) * Vector2(1.0, 1.25)
		if candidate.length_squared() < distance:
			distance = candidate.length_squared()
			selected = task
	if selected.is_empty():
		return ""
	var stamp := "%d/5 · %s" % [tasks.find(selected) + 1, selected.title]
	if completed[selected.id]:
		return stamp + " · монету отримано"
	if selected.steps.is_empty():
		return stamp
	var step: Dictionary = selected.steps[progress[selected.id]]
	return stamp + " · " + step.hint
