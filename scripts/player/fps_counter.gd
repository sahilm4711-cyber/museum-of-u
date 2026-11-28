extends Label
## Tiny on-screen FPS readout, bottom-left corner (the controls guide
## is top-left, MAP / CHARACTER are top-right, the hint pill is
## bottom-centre, so this corner is free).
##
## Visible when Settings -> Display -> "Show FPS counter" is on, or
## automatically while the 120 FPS limit is selected. F9 latches it
## on/off for the session (it beats the automatic rule either way).
## The number is a measured average over a 0.25 s window, not the cap.

var _accum := 0.0
var _frames := 0
var _shown := 0.0
var _latched: Variant = null  # null = follow the setting / 120 mode

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 20
	offset_top = -44
	offset_right = 150
	offset_bottom = -20
	horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_theme_font_size_override("font_size", 13)
	add_theme_color_override("font_color", Color(0.95, 0.95, 0.9, 0.95))
	add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	add_theme_constant_override("shadow_offset_x", 1)
	add_theme_constant_override("shadow_offset_y", 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	text = ""
	visible = false

func _auto_visible() -> bool:
	return bool(GameSettings.value("display.show_fps_counter")) or GameSettings.fps_120_active()

func toggle_via_key() -> void:
	var auto := _auto_visible()
	_latched = (not auto) if _latched == null else (not bool(_latched))

func _process(delta: float) -> void:
	visible = bool(_latched) if _latched != null else _auto_visible()
	if not visible:
		return
	_accum += delta
	_frames += 1
	if _accum >= 0.25:
		_shown = float(_frames) / _accum
		_accum = 0.0
		_frames = 0
		text = "%d FPS" % int(round(_shown))
