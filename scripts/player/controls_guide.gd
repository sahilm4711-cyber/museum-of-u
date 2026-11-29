extends Label
const InputRouter = preload("res://scripts/player/input_router.gd")
@onready var game_input: InputRouter = get_node("/root/GameInput")
## Brief startup controls hint, independent of the remaining HUD.

const DISPLAY_SECONDS := 30.0
const FADE_SECONDS := 1.0

var _fade: Tween

func _ready() -> void:
	# Top-left, left-aligned, word-wrapped, with a rect tall enough
	# for all 8-9 lines. The old spot was top-right (player.tscn:
	# HintLabel, y 20-70, right-aligned) but the label's rect is only
	# 50 px tall while the text is ~150 px, so the lines overflowed
	# downward onto the MAP / CHARACTER buttons at y 150-206.
	# Top-left never meets the buttons (they are top-right), at any
	# window size: the guide's right edge is pinned 20 px left of the
	# buttons' left edge (viewport width - 440), and the text wraps
	# inside that width instead of running under the buttons.
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	offset_left = 20
	offset_top = 20
	offset_bottom = 340
	horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_layout_to_viewport()
	get_viewport().size_changed.connect(_layout_to_viewport)
	game_input.device_changed.connect(_refresh)
	_refresh()

func _layout_to_viewport() -> void:
	# Keep the guide's right edge 20 px left of the buttons' left edge
	# (buttons occupy the rightmost 420 px). Minimum 300 px wide so
	# the text stays readable on a narrow window.
	var w := get_viewport().get_visible_rect().size.x
	offset_right = maxf(300.0, w - 440.0)

func _refresh() -> void:
	if _fade:
		_fade.kill()
	modulate.a = 1.0
	if game_input.using_controller():
		text = "Controller: Left stick: Move | Right stick: Look\nCross / A: Jump | Circle / B: Hold crouch\nL3 or L1 / LB: Hold sprint | Square / X: Flashlight\nTriangle / Y: Open / close door | Options / Start: Cursor / resume replay\nShare / Back: Screenshot | L2 + R2: Bug report\nTrackpad click: Debug OSD"
	else:
		text = "WASD: Move | Shift: Sprint\nC / Ctrl: Crouch | F: Flashlight | Space: Jump\nE: Open / close door | E near a frame: View painting (Esc closes) | E near a TV: Watch video (Esc closes) | M: Teleport map | V: First / third person\nMAP / CHARACTER buttons (top right) | Left click frees the mouse to tap them\nK, standing still near a frame: take it — press K again to put it back\nG: Wave | X: Sit / stand | R: Photo pose | I: Inspect artwork | H: Mouse sensitivity Normal / High\nTab: Collection | O: Photo mode (P: take photo, O / Esc: exit)\nEsc / Left click: Release / capture mouse"
	if get_tree().root.has_node("Application"):
		text = text.replace("Options / Start: Cursor / resume replay", "Options / Start: Pause menu").replace("Esc / Left click: Release / capture mouse", "Esc: Pause menu")
	text += "\nF11: Fullscreen | P: Screenshot"
	if GameSettings.value("diagnostics.bug_capture_enabled"):
		text += " | B: Bug report"
	if GameSettings.value("diagnostics.overlay_toggle_enabled"):
		text += "\nDiagnostics overlay: controller debug button (X is Sit / stand now)"
	visible = GameSettings.value("ui.show_controls_guide")
	if not visible:
		return
	_fade = create_tween()
	_fade.tween_interval(DISPLAY_SECONDS)
	_fade.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	_fade.tween_callback(hide)
