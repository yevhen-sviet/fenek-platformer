extends Node2D

const WIDTH := 216.0
const OPEN := Color("#ebd29c")
const LOCKED := Color("#e0aa81")

var actor: Node2D
var destination: Label
var instruction: Label
var open_instruction: String

static func place(room: Node, player: Node2D, at: Vector2, arrow: String,
		name_text: String, action: String, rise := 105.0) -> Node2D:
	var sign := new()
	sign.actor = player
	sign.position = at
	sign.z_index = 8
	sign.open_instruction = action
	sign._build(arrow + "  " + name_text, rise, -26.0 if arrow == "→" else 0.0)
	room.add_child(sign)
	return sign

func _build(heading: String, rise: float, shift: float) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(maxf(-WIDTH * 0.5 + shift, 12.0 - position.x), -rise)
	panel.custom_minimum_size.x = WIDTH
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#192827f2")
	style.border_color = Color("#808776")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_top = 4
	style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 1)
	panel.add_child(stack)
	destination = _label(stack, 16)
	destination.text = heading
	instruction = _label(stack, 13)
	set_access(true)

func _label(parent: Control, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func set_access(available: bool, condition := "") -> void:
	var caption := open_instruction if available else condition
	if instruction.text == caption:
		return
	instruction.text = caption
	destination.add_theme_color_override("font_color", OPEN if available else LOCKED)
	instruction.add_theme_color_override("font_color", Color("#e0e8d9") if available else LOCKED)

func _process(_delta: float) -> void:
	var distance := actor.global_position.distance_to(global_position)
	modulate.a = 1.0 - smoothstep(275.0, 495.0, distance)
