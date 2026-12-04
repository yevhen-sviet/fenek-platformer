extends Node

const ATMOSPHERE_BUS := &"Ambience"
const EFFECTS_BUS := &"Effects"
const SURFACES := ["ground", "wood", "metal"]
const EFFECTS := {
	"jump": "jump-brush", "splash": "splash", "leaves": "leaves",
	"latch": "cage", "roar": "roar-air", "bite": "bite-snap",
	"scrape": "rat-scrape", "hurt": "hurt-brush"
}
const AMBIENCE_LEVEL := -4.0

var random := RandomNumberGenerator.new()
var ambience: AudioStreamPlayer
var effects: Array[AudioStreamPlayer] = []
var footsteps: Dictionary = {}
var clips: Dictionary = {}
var last_variants: Dictionary = {}
var leaf_timer := 0.0
var leaf_enabled := false
var voice_cursor := 0

static func attach(room: Node, actor: Node, location: String) -> Node:
	var audio := new()
	room.add_child(audio)
	audio._start(location)
	actor.motion_sound.connect(audio.play_event)
	return audio

func _start(location: String) -> void:
	random.randomize()
	_ensure_bus(ATMOSPHERE_BUS)
	_ensure_bus(EFFECTS_BUS)
	_set_muted(bool(get_tree().get_meta("environment_audio_muted", false)))
	if DisplayServer.get_name() == "headless":
		return
	for surface in SURFACES:
		var list: Array[AudioStream] = []
		for number in range(1, 4):
			list.append(load("res://audio/step-%s-%d.wav" % [surface, number]))
		footsteps[surface] = list
		last_variants[surface] = -1
	for event in EFFECTS:
		clips[event] = load("res://audio/%s.wav" % EFFECTS[event])
	for index in 5:
		var player := AudioStreamPlayer.new()
		player.bus = EFFECTS_BUS
		add_child(player)
		effects.append(player)
	_set_ambience(location)
	leaf_enabled = location in ["forest", "basin"]
	leaf_timer = random.randf_range(3.0, 6.5)

func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)

func _make_ambience(location: String) -> AudioStreamPlayer:
	var source: AudioStreamWAV = load("res://audio/room-%s.wav" % location)
	var loop: AudioStreamWAV = source.duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	var player := AudioStreamPlayer.new()
	player.bus = ATMOSPHERE_BUS
	player.stream = loop
	player.volume_db = -34.0
	add_child(player)
	player.play()
	return player

func _set_ambience(location: String) -> void:
	var previous := ambience
	ambience = _make_ambience(location)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(ambience, "volume_db", AMBIENCE_LEVEL, 0.66)
	if is_instance_valid(previous):
		fade.tween_property(previous, "volume_db", -56.0, 1.5)
		fade.chain().tween_callback(previous.queue_free)

func quiet_factory() -> void:
	if ambience != null:
		_set_ambience("quiet")

func play_event(event: String, strength := 1.0, surface := "ground") -> void:
	if effects.is_empty():
		return
	var stream: AudioStream
	var volume := -6.0
	var pitch := random.randf_range(0.94, 1.075)
	if event == "step" or event == "land":
		var list: Array = footsteps[surface]
		var previous: int = last_variants[surface]
		var choice := random.randi_range(0, list.size() - (1 if previous < 0 else 2))
		if choice >= previous and previous >= 0:
			choice += 1
		last_variants[surface] = choice
		stream = list[choice]
		if event == "land":
			volume = -2.0
			pitch *= 0.82
	else:
		stream = clips.get(event)
		if event == "leaves":
			volume = -10.0
	if stream == null:
		return
	for offset in effects.size():
		var index := (voice_cursor + offset) % effects.size()
		var player := effects[index]
		if not player.playing or offset == effects.size() - 1:
			voice_cursor = (index + 1) % effects.size()
			player.stream = stream
			player.pitch_scale = pitch
			player.volume_db = volume + linear_to_db(clampf(strength, 0.25, 1.6))
			player.play()
			return

func _process(delta: float) -> void:
	if not leaf_enabled:
		return
	leaf_timer -= delta
	if leaf_timer <= 0.0:
		play_event("leaves", random.randf_range(0.62, 1.10))
		leaf_timer = random.randf_range(5.5, 11.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_audio") and not event.is_echo():
		_set_muted(not bool(get_tree().get_meta("environment_audio_muted", false)))

func _exit_tree() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()

func _set_muted(muted: bool) -> void:
	get_tree().set_meta("environment_audio_muted", muted)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(ATMOSPHERE_BUS), muted)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(EFFECTS_BUS), muted)
