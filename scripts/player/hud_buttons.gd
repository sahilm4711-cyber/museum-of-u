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
var _toast: Label
var _toast_timer: float = 0.0

func show_toast(text: String, seconds := 2.5) -> void:
	# Short-lived centre message (e.g. "Mouse sensitivity: High").
	if _toast == null:
		return
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast_timer = seconds

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Buttons only, top-right (unchanged): MAP 150x56, CHARACTER
	# 210x56 at y 150-206. The hint used to live in this same panel,
	# 6 px under the buttons, and the controls guide's 8-9 lines
	# overflowed down on top of them — both are moved away now.
	var panel := VBoxContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -420
	panel.offset_top = 150
	panel.offset_right = -20
	panel.offset_bottom = 210
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	# Hint: bottom-centre on a dark translucent pill, so it can never
	# overlap the buttons at any window size, and stays readable over
	# any 3D background.
	var pill := PanelContainer.new()
	pill.name = "HintPill"
	pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pill.offset_left = -260
	pill.offset_right = 260
	pill.offset_top = -56
	pill.offset_bottom = -20
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.08, 0.09, 0.08, 0.72)
	pill_style.set_corner_radius_all(18)
	pill_style.content_margin_left = 18
	pill_style.content_margin_right = 18
	pill_style.content_margin_top = 8
	pill_style.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", pill_style)
	add_child(pill)
	var hint := Label.new()
	hint.text = "Click once to free the mouse, then tap a button"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.93, 0.91, 0.84, 0.95))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(hint)
	# Toast label (centre, just above the hint pill): short-lived
	# messages such as the mouse-sensitivity preset change.
	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_left = -260
	_toast.offset_right = 260
	_toast.offset_top = -100
	_toast.offset_bottom = -64
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 16)
	_toast.add_theme_color_override("font_color", Color(0.98, 0.95, 0.85, 1.0))
	_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_toast.add_theme_constant_override("shadow_offset_x", 1)
	_toast.add_theme_constant_override("shadow_offset_y", 1)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	add_child(_toast)

func _process(_delta: float) -> void:
	visible = not get_tree().paused
	if _toast != null and _toast.visible and _toast_timer > 0.0:
		_toast_timer -= _delta
		if _toast_timer <= 0.0:
			_toast.visible = false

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
