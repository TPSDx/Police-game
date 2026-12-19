extends CanvasLayer

var game
var status_label: Label
var action_button: Button

func setup(controller) -> void:
	game = controller
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	status_label = Label.new()
	status_label.position = Vector2(18, 18)
	status_label.size = Vector2(700, 110)
	status_label.add_theme_font_size_override("font_size", 22)
	status_label.add_theme_color_override("font_color", Color("eaf4ff"))
	status_label.add_theme_color_override("font_shadow_color", Color(0.7, 0.02, 0.05, 0.8))
	status_label.add_theme_constant_override("shadow_offset_x", 2)
	status_label.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(status_label)
	var hint := Label.new()
	hint.text = "УПРАВЛЕНИЕ"
	hint.position = Vector2(22, -178)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.add_theme_color_override("font_color", Color("b9d8f5"))
	hint.add_theme_font_size_override("font_size", 14)
	root.add_child(hint)
	_add_move_button(root, "▲", Vector2(95, -240), Vector2(64, 64), Vector2(0, -1))
	_add_move_button(root, "▼", Vector2(95, -95), Vector2(64, 64), Vector2(0, 1))
	_add_move_button(root, "◀", Vector2(25, -165), Vector2(64, 64), Vector2(-1, 0))
	_add_move_button(root, "▶", Vector2(165, -165), Vector2(64, 64), Vector2(1, 0))
	action_button = Button.new()
	action_button.text = "ПРОВЕРИТЬ"
	action_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	action_button.position = Vector2(-220, -135)
	action_button.size = Vector2(190, 90)
	action_button.add_theme_font_size_override("font_size", 20)
	action_button.add_theme_color_override("font_color", Color.WHITE)
	action_button.pressed.connect(func(): game.interact())
	root.add_child(action_button)
	set_action_enabled(false)
	game = controller

func _add_move_button(root: Control, caption: String, offset: Vector2, dimensions: Vector2, direction: Vector2) -> void:
	var b := Button.new()
	b.text = caption
	b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	b.position = offset
	b.size = dimensions
	b.add_theme_font_size_override("font_size", 26)
	b.modulate = Color(0.85, 0.94, 1.0, 0.9)
	b.button_down.connect(func(): game.move_input = direction)
	b.button_up.connect(func(): game.move_input = Vector2.ZERO)
	root.add_child(b)

func set_action_enabled(enabled: bool) -> void:
	if action_button != null:
		action_button.disabled = not enabled

func update_status(value: String) -> void:
	if status_label != null:
		status_label.text = value
