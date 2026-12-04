extends Node2D

signal exhausted

const Enemy = preload("res://basin_enemy.gd")
const Fennec = preload("res://fennec.gd")
const RoomTrials = preload("res://room_trials.gd")
const RoomSound = preload("res://room_sound.gd")
const BRAMBLE = preload("res://art/basin-thorns.png")
const MAX_HEALTH := 3
const BRAMBLE_MIN := 2055.0
const BRAMBLE_MAX := 2105.0

var fox: Fennec
var trials: RoomTrials
var audio: RoomSound
var enemies: Array[Enemy] = []
var drops: Dictionary = {}
var earned := ConfigFile.new()
var health := MAX_HEALTH
var safe_time := 0.0
var clock := 0.0
var previous_feet := Vector2.ZERO
var basin_encounter := true
var webs: Array[Rect2] = []

func configure(player: Fennec, rewards: RoomTrials, sounds: RoomSound, in_basin := true) -> void:
	basin_encounter = in_basin
	fox = player
	trials = rewards
	audio = sounds
	previous_feet = fox.position
	earned.load(RoomTrials.SAVE_PATH)
	process_physics_priority = 12
	fox.bit.connect(_bite)
	fox.roared.connect(_roar)
	if not basin_encounter:
		_spawn("roots_spider", false, Vector2(1227, 1343), Vector2(1310, 410), true)
		webs.append(Rect2(1230, 376, 63, 42))
		webs.append(Rect2(1325, 378, 53, 38))
		return
	_spawn("basin_snail", true, Vector2(1027, 1167), Vector2(1115, 408))
	_spawn("basin_rat", false, Vector2(2198, 2332), Vector2(2302, 403))
	_spawn("basin_spider", false, Vector2(2573, 2650), Vector2(2630, 394), true)
	webs.append(Rect2(2571, 359, 54, 41))

	var bramble := Sprite2D.new()
	bramble.texture = BRAMBLE
	bramble.position = Vector2(2080, 379)
	bramble.scale = Vector2(66, 42) / BRAMBLE.get_size()
	bramble.rotation = -0.32
	bramble.z_index = 1
	add_child(bramble)

func _spawn(key: String, is_snail: bool, limits: Vector2, at: Vector2, spider := false) -> void:
	var enemy := Enemy.new()
	enemy.configure(key, is_snail, limits, at, spider)
	enemy.retreated.connect(_drop)
	enemy.warning_started.connect(func() -> void: audio.play_event("scrape", 0.75))
	enemies.append(enemy)
	add_child(enemy)

func _physics_process(delta: float) -> void:
	clock += delta
	safe_time = maxf(0.0, safe_time - delta)
	var danger := 0.0
	for enemy in enemies:
		enemy.tick(delta, fox)
		_check_enemy_contact(enemy)
		if enemy.state != Enemy.State.RETREATED:
			var distance := fox.position.distance_to(enemy.position)
			danger = maxf(danger, 1.0 - smoothstep(60.0, 150.0, distance))
	fox.threat = danger
	fox.webbed = false
	for web in webs:
		fox.webbed = fox.webbed or web.has_point(fox.position - Vector2(0, 10))
	if basin_encounter:
		_check_bramble()
	for id in drops.keys():
		var marker: Polygon2D = drops[id]
		marker.offset.y = sin(clock * 5.0) * 2.8
		var ready := clock >= float(marker.get_meta("collect_after"))
		var within_reach := fox.position.distance_to(marker.position + Vector2(0, 15)) < 30.0
		if ready and within_reach and trials.award_bonus(id, fox.position):
			marker.queue_free()
			drops.erase(id)
	previous_feet = fox.position

func _check_enemy_contact(enemy: Enemy) -> void:
	if enemy.state == Enemy.State.RETREATED:
		return
	var dx := absf(fox.position.x - enemy.position.x)
	var shell_top := enemy.position.y - 27.0
	var descending := not fox.is_on_floor() and fox.velocity.y > 105.0
	var crosses_shell := previous_feet.y <= shell_top + 6.0 and fox.position.y >= shell_top - 3.0
	if enemy.snail and descending and dx < 22.0 and crosses_shell and fox.position.y <= shell_top + 14.0:
		enemy.hit(2, fox.position.x)
		fox.bounce_from_stomp()
		return
	if enemy.dangerous() and dx < 25.0 and absf(fox.position.y - enemy.position.y) < 27.0:
		_hurt(enemy.position.x)

func _check_bramble() -> void:
	if fox.position.x <= BRAMBLE_MIN or fox.position.x >= BRAMBLE_MAX:
		return
	var slope := inverse_lerp(BRAMBLE_MIN, BRAMBLE_MAX, fox.position.x)
	var spikes := lerpf(379.0, 362.0, slope)
	if fox.position.y > spikes:
		_hurt(2080.0)

func _hurt(from_x: float) -> void:
	if safe_time > 0.0:
		return
	health -= 1
	safe_time = 1.2
	audio.play_event("hurt")
	if health <= 0:
		health = MAX_HEALTH
		exhausted.emit()
	else:
		fox.stumble_away(from_x)

func reset_protection() -> void:
	health = MAX_HEALTH
	safe_time = 1.1
	previous_feet = fox.position

func _bite(origin: Vector2, facing: float) -> void:
	var nearest: Enemy
	var best := 65.0
	for enemy in enemies:
		if enemy.state == Enemy.State.RETREATED:
			continue
		var forward := (enemy.position.x - origin.x) * facing
		if forward >= -8.0 and forward < best and absf(enemy.position.y - origin.y) < 39.0:
			nearest = enemy
			best = forward
	if nearest != null:
		nearest.hit(1, origin.x)

func _roar(origin: Vector2) -> void:
	for enemy in enemies:
		if enemy.position.distance_to(origin) < 137.0:
			enemy.push_back(origin.x)

func _drop(node: Node2D) -> void:
	var enemy := node as Enemy
	if earned.get_value("enemy_rewards", enemy.id, false) or drops.has(enemy.id):
		return
	var marker := Polygon2D.new()
	var shape := PackedVector2Array()
	for index in 12:
		shape.append(Vector2.from_angle(TAU * index / 12.0) * Vector2(6.0, 8.0))
	marker.polygon = shape
	marker.color = RoomTrials.GOLD
	marker.position = enemy.position + Vector2(0, -16)
	marker.set_meta("collect_after", clock + 0.30)
	marker.z_index = 4
	add_child(marker)
	drops[enemy.id] = marker
	var hop := create_tween().set_trans(Tween.TRANS_SINE)
	hop.tween_property(marker, "position:y", marker.position.y - 22.0, 0.15)
	hop.tween_property(marker, "position:y", enemy.position.y - 15.0, 0.16)


func _draw() -> void:
	for web in webs:
		var center := web.get_center() + Vector2(3, -2)
		var rim := PackedVector2Array()
		for index in 8:
			var radial := Vector2.from_angle(float(index) * TAU / 8.0)
			rim.append(center + radial * web.size * (0.43 + 0.08 * sin(index * 3.1)))
		var thread := Color(0.72, 0.82, 0.78, 0.57)
		draw_line(rim[1], web.end + Vector2(7, -3), thread, 0.95, true)
		draw_line(rim[3], Vector2(web.position.x - 6, web.end.y), thread, 0.95, true)
		draw_line(rim[6], center + Vector2(12, -web.size.y * 0.58), thread, 0.95, true)
		for point in rim:
			draw_line(center, point, thread, 0.9, true)
		for ring in [0.36, 0.61, 0.87]:
			var spiral := PackedVector2Array()
			for index in 9:
				spiral.append(center.lerp(rim[index % 8], ring + (0.035 if index % 2 == 0 else 0.0)))
			draw_polyline(spiral, thread, 0.9, true)