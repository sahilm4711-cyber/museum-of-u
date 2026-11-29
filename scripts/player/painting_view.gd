extends RefCounted
## Interactive painting viewing (press E near a wall frame).
##
## A dedicated view camera tweens (0.6 s) from the player's current
## camera to a spot facing the painting, framing it large on screen,
## and an info panel shows what is actually known about the photo.
## While viewing, the mouse looks around the painting, the wheel (or
## + / -) zooms, and the player stands still. ESC or E closes the view
## and tweens the camera back to exactly where it was.
##
## The panel shows ONLY real data from the photo catalog: the title
## (the photo file name), the album (its folder name) and the pixel
## dimensions. Artist, year and description are NOT invented for the
## visitor's personal photos — those fields are omitted entirely.
## The player's own avatar is hidden while viewing, so the character
## never stands between the camera and the painting.

const CharacterModels = preload("res://scripts/player/character_models.gd")

const TRANSITION_TIME := 0.6
const MIN_DIST := 0.6
const MAX_DIST := 3.0
const MAX_YAW := 0.7
const MAX_PITCH := 0.45

var viewing := false
var view_frame: Node3D = null
var view_cam: Camera3D = null
var panel: CanvasLayer = null
var title_label: Label = null
var album_label: Label = null
var size_label: Label = null
var _title := ""

var _player: Node3D = null
var _saved_cam: Camera3D = null
var _saved_transform := Transform3D.IDENTITY
var _saved_fov := 70.0
var _tweening := false
var _tween_t := 0.0
var _tween_from := Transform3D.IDENTITY
var _tween_to := Transform3D.IDENTITY
var _closing := false
var _center := Vector3.ZERO
var _base_basis := Basis.IDENTITY
var _yaw := 0.0
var _pitch := 0.0
var _dist := 1.5

func is_viewing() -> bool:
	return viewing

func current_dist() -> float:
	return _dist

func current_yaw() -> float:
	return _yaw

## Open the view on a wall frame. `entry` is the photo catalog entry
## (title / path / width / height); an empty dict means "unknown".
func begin_view(player: Node3D, frame: Node3D, entry: Dictionary) -> bool:
	if viewing or player == null or frame == null or not is_instance_valid(frame):
		return false
	_player = player
	view_frame = frame
	# The camera we are leaving: whichever of the two player cameras is
	# current (first-person or the third-person boom).
	_saved_cam = null
	if player.tpp_camera != null and player.tpp_camera.current:
		_saved_cam = player.tpp_camera
	elif player.camera != null:
		_saved_cam = player.camera
	if _saved_cam == null:
		return false
	_saved_transform = _saved_cam.global_transform
	_saved_fov = _saved_cam.fov
	# Frame centre and the direction its print faces (the holder's +Z).
	_center = frame.global_position
	var normal: Vector3 = frame.global_transform.basis.z
	normal.y = 0.0
	if normal.length() < 0.01:
		normal = Vector3.FORWARD
	normal = normal.normalized()
	_base_basis = Basis(Vector3.UP, atan2(normal.x, normal.z))
	# Stand-off so the painting fills the screen: from its on-wall size.
	var size: Vector2 = frame.get_meta("image_size", Vector2(1.0, 1.0))
	_dist = clampf(maxf(size.x, size.y) * 1.1, 0.9, 2.2)
	_yaw = 0.0
	_pitch = 0.0
	view_cam = Camera3D.new()
	view_cam.name = "PaintingViewCamera"
	view_cam.fov = _saved_fov
	view_cam.near = 0.05
	# far 800: the Fuji vista sits ~540 m out (was 120, which clipped it).
	view_cam.far = 800.0
	player.get_parent().add_child(view_cam)
	view_cam.global_transform = _saved_transform
	view_cam.current = true
	_build_panel(entry)
	# The player's own body would stand between this camera and the
	# painting, so it is hidden until the view closes.
	if player.avatar != null and is_instance_valid(player.avatar):
		player.avatar.hide()
	viewing = true
	_closing = false
	_tween_from = _saved_transform
	_tween_to = _target_transform()
	_tween_t = 0.0
	_tweening = true
	return true

## Mouse look around the painting (orbits the view camera around the
## frame centre; clamped so the painting never leaves the screen).
func look(relative: Vector2, sensitivity: float) -> void:
	if not viewing or _tweening:
		return
	_yaw = clampf(_yaw - relative.x * sensitivity, -MAX_YAW, MAX_YAW)
	_pitch = clampf(_pitch - relative.y * sensitivity, -MAX_PITCH, MAX_PITCH)

## Zoom the view: negative moves closer, positive moves further away.
func zoom(delta_dist: float) -> void:
	if not viewing or _tweening:
		return
	_dist = clampf(_dist + delta_dist, MIN_DIST, MAX_DIST)

## Close the view: tween the camera back, then restore everything.
## Returns false when no view is open (or one is already closing).
func close_view() -> bool:
	if not viewing or _closing:
		return false
	_closing = true
	_tween_from = view_cam.global_transform if view_cam != null and is_instance_valid(view_cam) else _saved_transform
	_tween_to = _saved_transform
	_tween_t = 0.0
	_tweening = true
	return true

## Instant teardown (character switch): no tween, restore at once.
func cancel_view() -> void:
	if not viewing:
		return
	_tweening = false
	_closing = false
	_finish_close()

## Advance the open/close tween; keep the orbit camera on the frame.
func step(delta: float) -> void:
	if not viewing:
		return
	if view_frame == null or not is_instance_valid(view_frame):
		cancel_view()
		return
	if _tweening:
		_tween_t += delta / TRANSITION_TIME
		var s := clampf(_tween_t, 0.0, 1.0)
		s = s * s * (3.0 - 2.0 * s)
		if view_cam != null and is_instance_valid(view_cam):
			var from_pos: Vector3 = _tween_from.origin
			var to_pos: Vector3 = _tween_to.origin
			var from_q := _tween_from.basis.get_rotation_quaternion()
			var to_q := _tween_to.basis.get_rotation_quaternion()
			view_cam.global_transform = Transform3D(Basis(from_q.slerp(to_q, s)), from_pos.lerp(to_pos, s))
		if _tween_t >= 1.0:
			_tweening = false
			if view_cam != null and is_instance_valid(view_cam):
				view_cam.global_transform = _tween_to
			if _closing:
				_finish_close()
	elif view_cam != null and is_instance_valid(view_cam):
		view_cam.global_transform = _target_transform()

func _orbit_dir() -> Vector3:
	var local := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	return (_base_basis * local).normalized()

func _target_transform() -> Transform3D:
	var pos: Vector3 = _center + _orbit_dir() * _dist
	var dir: Vector3 = (_center - pos).normalized()
	return Transform3D(Basis.looking_at(dir, Vector3.UP), pos)

func _finish_close() -> void:
	if view_cam != null and is_instance_valid(view_cam):
		view_cam.queue_free()
	view_cam = null
	if _saved_cam != null and is_instance_valid(_saved_cam):
		_saved_cam.current = true
	_saved_cam = null
	_free_panel()
	if _player != null and is_instance_valid(_player) and _player.avatar != null and is_instance_valid(_player.avatar):
		_player.avatar.show()
		if not _player.third_person:
			CharacterModels.hide_first_person_parts(_player.avatar)
	view_frame = null
	_player = null
	viewing = false
	_closing = false

func _build_panel(entry: Dictionary) -> void:
	_free_panel()
	panel = CanvasLayer.new()
	panel.name = "PaintingViewPanel"
	panel.layer = 10
	if _player != null:
		_player.add_child(panel)
	var title := str(entry.get("title", "")).strip_edges()
	if title.is_empty():
		title = "Untitled photo"
	var album := ""
	var path := str(entry.get("path", ""))
	if not path.is_empty():
		album = path.get_base_dir().get_file()
	if album.is_empty():
		album = "—"
	var size_text := "—"
	var w := int(entry.get("width", 0))
	var h := int(entry.get("height", 0))
	if w > 0 and h > 0:
		size_text = "%d × %d px" % [w, h]
	var box := PanelContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.position = Vector2(-280, -160)
	box.size = Vector2(560, 140)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.68)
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
	rows.add_theme_constant_override("separation", 2)
	box.add_child(rows)
	title_label = Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color.WHITE)
	rows.add_child(title_label)
	album_label = Label.new()
	album_label.text = "Album: " + album
	album_label.add_theme_font_size_override("font_size", 16)
	album_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	rows.add_child(album_label)
	size_label = Label.new()
	size_label.text = "Size: " + size_text
	size_label.add_theme_font_size_override("font_size", 16)
	size_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	rows.add_child(size_label)
	var hint := Label.new()
	hint.text = "Mouse: look  ·  Wheel / + / −: zoom  ·  ESC or E: close"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	rows.add_child(hint)
	panel.add_child(box)
	panel.show()
	_title = title

func _free_panel() -> void:
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
	panel = null
	title_label = null
	album_label = null
	size_label = null

func title_text() -> String:
	return _title
