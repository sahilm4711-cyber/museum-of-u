extends Control
## Always-visible MAP and CHARACTER buttons on the in-game HUD.
##
## They sit top-right, below the controls hint. The mouse is captured
## while walking, so a real click cannot land on a button straight away:
## the first left click frees the mouse (see player.gd), then the buttons
## can be tapped. On a touch screen a tap lands on the button directly
## (emulated mouse events carry the tap position).
## The buttons hide themselves while the game is paused (map open, menu
## open, character select open) — they are only for walking around.
## They are a child of the player's $UI layer, so VR hides them too.

var map_button: Button
var character_button: Button
var _player: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := VBoxContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -420
	panel.offset_top = 150
	panel.offset_right = -20
	panel.offset_bottom = 210
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_constant_override("separation", 6)
	add_child(panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	map_button = _make_button("MAP", Vector2(150, 56))
	map_button.name = "MapButton"
	row.add_child(map_button)
	character_button = _make_button("CHARACTER", Vector2(210, 56))
	character_button.name = "CharacterButton"
	row.add_child(character_button)
	var hint := Label.new()
	hint.text = "Click once to free the mouse, then tap a button"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.85, 0.82, 0.72, 0.9))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hint)

func _process(_delta: float) -> void:
	visible = not get_tree().paused

func setup(player: Node3D) -> void:
	_player = player
	map_button.pressed.connect(player.toggle_teleport_map)
	character_button.pressed.connect(player.open_character_select)

func _make_button(label: String, min_size: Vector2) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 24)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.13, 0.15, 0.14, 0.92) if state == "normal" else Color(0.24, 0.35, 0.33, 0.95)
		style.set_border_width_all(2)
		style.border_color = Color("e7bb67")
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("eee6d5"))
	return button
