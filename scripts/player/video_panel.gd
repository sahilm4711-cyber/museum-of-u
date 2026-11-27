extends RefCounted
## Compact video control panel (press E near a TV).
##
## Opens over the game while the visitor stands still: Play / Pause,
## Restart, a volume slider and Close. The buttons are compact
## (~32 px high, Chrome-toolbar proportions) and never resize on
## hover or press. While the panel is open the mouse is free so the
## buttons can be clicked, movement is frozen, and ESC (or E, or the
## Close button) closes it and locks the mouse again.
##
## The panel controls whatever the TV is showing: a real video (play /
## pause / restart the clip, volume changes the clip's audio) or the
## photo slideshow (play / pause freezes the slides, restart goes back
## to the first photo, volume is remembered for the next video).

var panel: CanvasLayer = null
var _player: Node3D = null
var _tv: Node3D = null
var _play_button: Button = null
var _source_label: Label = null
var _volume_slider: HSlider = null
var _volume_label: Label = null
var _was_cursor_locked := true

func is_open() -> bool:
	return panel != null and is_instance_valid(panel)

## Open the panel for a TV. Returns false when a panel is already open
## or the TV is invalid.
func open_panel(player: Node3D, tv: Node3D) -> bool:
	if is_open() or player == null or tv == null or not is_instance_valid(tv):
		return false
	_player = player
	_tv = tv
	_was_cursor_locked = player._cursor_locked
	player._cursor_locked = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build_panel()
	_refresh()
	return true

## Close the panel and give the mouse back to the game.
func close_panel() -> void:
	if not is_open():
		return
	_free_panel()
	if _player != null and is_instance_valid(_player) and _was_cursor_locked:
		_player._cursor_locked = true
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_player = null
	_tv = null

## Keep the panel honest: if the TV's wing unloads under us, close.
func step(_delta: float) -> void:
	if not is_open():
		return
	if _tv == null or not is_instance_valid(_tv):
		close_panel()
		return
	_refresh()

func _refresh() -> void:
	if not is_open() or _tv == null or not is_instance_valid(_tv):
		return
	if _play_button != null:
		_play_button.text = "Pause" if _tv.is_playing() else "Play"
	if _source_label != null:
		_source_label.text = "Playing: " + _tv.current_source_name()

func _on_play_pressed() -> void:
	if _tv == null or not is_instance_valid(_tv):
		return
	if _tv.is_playing():
		_tv.pause()
	else:
		_tv.play()
	_refresh()

func _on_restart_pressed() -> void:
	if _tv == null or not is_instance_valid(_tv):
		return
	_tv.restart()
	_refresh()

func _on_volume_changed(value: float) -> void:
	if _tv == null or not is_instance_valid(_tv):
		return
	_tv.set_volume_linear(value / 100.0)
	if _volume_label != null:
		_volume_label.text = "Volume: %d%%" % int(value)

func _on_close_pressed() -> void:
	close_panel()

func _build_panel() -> void:
	_free_panel()
	panel = CanvasLayer.new()
	panel.name = "VideoPanel"
	panel.layer = 10
	_player.add_child(panel)
	var box := PanelContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.position = Vector2(-230, -90)
	box.size = Vector2(460, 180)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.78)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	box.add_theme_stylebox_override("panel", style)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	box.add_child(rows)
	var title_label := Label.new()
	title_label.text = _tv.tv_title()
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.add_theme_color_override("font_color", Color.WHITE)
	rows.add_child(title_label)
	_source_label = Label.new()
	_source_label.text = "Playing: —"
	_source_label.add_theme_font_size_override("font_size", 15)
	_source_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	rows.add_child(_source_label)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	rows.add_child(controls)
	_play_button = Button.new()
	_play_button.text = "Pause"
	_play_button.custom_minimum_size = Vector2(84, 32)
	_play_button.pressed.connect(_on_play_pressed)
	controls.add_child(_play_button)
	var restart_button := Button.new()
	restart_button.text = "Restart"
	restart_button.custom_minimum_size = Vector2(84, 32)
	restart_button.pressed.connect(_on_restart_pressed)
	controls.add_child(restart_button)
	_volume_label = Label.new()
	_volume_label.text = "Volume: 80%"
	_volume_label.add_theme_font_size_override("font_size", 15)
	_volume_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	controls.add_child(_volume_label)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0
	_volume_slider.max_value = 100
	_volume_slider.step = 1
	_volume_slider.value = 80
	_volume_slider.custom_minimum_size = Vector2(140, 32)
	_volume_slider.value_changed.connect(_on_volume_changed)
	controls.add_child(_volume_slider)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.custom_minimum_size = Vector2(72, 32)
	close_button.pressed.connect(_on_close_pressed)
	controls.add_child(close_button)
	var hint := Label.new()
	hint.text = "ESC or E: close  ·  the video keeps playing after you close"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	rows.add_child(hint)
	panel.add_child(box)
	panel.show()

func _free_panel() -> void:
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
	panel = null
	_play_button = null
	_source_label = null
	_volume_slider = null
	_volume_label = null
