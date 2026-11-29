extends RefCounted
## Phase 6 — Photography mode (master-prompt §7.8).
##
## O enters/exits; P (or left-click) takes the photo; O or Esc exits.
## Entering: the HUD is hidden (player.set_hud_visible(false) — the
## $UI layer plus every centre prompt label), the player avatar is
## KEPT and put into the R photo pose (the existing emote pose, via
## the same GlbCharacter / Emotes path the R key uses), and a free
## orbit camera detaches around the player (mouse orbits, wheel zooms
## 0.6–3.0 m like the painting view, clamped pitch). A minimal bar
## (~32 px) explains the controls. P saves through the EXISTING
## developer_capture save path (DeveloperCapture.capture(false) —
## same folder/format as the plain P screenshot); this script invents
## no new format or folder. O or Esc exits and restores the HUD,
## the avatar pose state, and the saved camera.
##
## NOT built in this run (spec lists them as optional; the mode must
## work first): depth of field and filters. No new post-processing.
##
## Movement freezes while photo mode is open, like the painting view
## and the video panel (player._physics_process checks active).

const CharacterModels = preload("res://scripts/player/character_models.gd")

const MIN_DIST := 0.6
const MAX_DIST := 3.0
const MAX_PITCH := 1.2

var active := false
var photo_cam: Camera3D = null
var bar: CanvasLayer = null

var _player: Node3D = null
var _saved_cam: Camera3D = null
var _saved_fov := 70.0
var _centre := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.25
var _dist := 2.0
var _last_capture: Dictionary = {}
var _pose_timer := 0.0

func is_active() -> bool:
	return active

func current_dist() -> float:
	return _dist

func current_yaw() -> float:
	return _yaw

func current_pitch() -> float:
	return _pitch

func last_capture() -> Dictionary:
	return _last_capture

func enter(player: Node3D) -> bool:
	if active or player == null:
		return false
	_player = player
	_saved_cam = null
	if player.tpp_camera != null and player.tpp_camera.current:
		_saved_cam = player.tpp_camera
	elif player.camera != null:
		_saved_cam = player.camera
	if _saved_cam == null:
		return false
	_saved_fov = _saved_cam.fov
	# Orbit centre: the player's chest height. Start behind the
	# player (camera on the opposite side of where they face), a
	# little above eye level, so the first frame already shows them.
	_centre = player.global_position + Vector3(0, 1.3, 0)
	var forward: Vector3 = -player.neck.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var behind := -forward
	_yaw = atan2(behind.x, behind.z)
	_pitch = 0.25
	_dist = 2.0
	photo_cam = Camera3D.new()
	photo_cam.name = "PhotoModeCamera"
	photo_cam.fov = _saved_fov
	photo_cam.near = 0.05
	# far 800: the Fuji vista sits ~540 m out (was 120, which clipped it).
	photo_cam.far = 800.0
	player.get_parent().add_child(photo_cam)
	photo_cam.global_transform = _target_transform()
	photo_cam.current = true
	# Avatar stays, in the R photo pose (GLB avatars use their clip
	# path, pivot avatars the procedural emote — same as the R key).
	if player.avatar != null and is_instance_valid(player.avatar):
		player.avatar.show()
		if player.has_method("_photo_pose"):
			player._photo_pose()
	_build_bar()
	if player.has_method("set_hud_visible"):
		player.set_hud_visible(false)
	active = true
	return true

## Mouse orbit (drag while the mouse is captured).
func look(relative: Vector2, sensitivity: float) -> void:
	if not active:
		return
	_yaw -= relative.x * sensitivity
	_pitch = clampf(_pitch - relative.y * sensitivity, -MAX_PITCH, MAX_PITCH)

## Wheel zoom: negative moves closer, positive further away.
func zoom(delta_dist: float) -> void:
	if not active:
		return
	_dist = clampf(_dist + delta_dist, MIN_DIST, MAX_DIST)

## Take the photo through the existing developer-capture path (same
## folder/format as P). Returns the capture result dict; empty when
## no DeveloperCapture node is present. Headless returns an error
## dict from capture() itself — never a crash.
func take_photo() -> Dictionary:
	_last_capture = {}
	if not active or _player == null:
		return _last_capture
	var capture_node: Node = _player.get_parent().get_node_or_null("DeveloperCapture")
	if capture_node == null:
		push_warning("PhotoMode: no DeveloperCapture node; photo not saved.")
		return _last_capture
	if not capture_node.has_method("capture"):
		return _last_capture
	capture_node.capture(false)
	# capture() is async (waits one rendered frame); the result lands
	# in the capture node's last_result. Poll it from the harness/test.
	_last_capture = {"requested": true}
	return _last_capture

func exit_mode() -> bool:
	if not active:
		return false
	_finish_exit()
	return true

## Instant teardown (character switch / teleport): no restore dance.
func cancel() -> void:
	if not active:
		return
	_finish_exit()

func step(delta: float) -> void:
	if not active:
		return
	if photo_cam != null and is_instance_valid(photo_cam):
		photo_cam.global_transform = _target_transform()
	# The R photo pose lasts ~1.5 s (Emotes / GlbCharacter
	# PHOTO_DURATION); re-trigger it so the avatar keeps holding the
	# camera pose for the whole photo session instead of dropping
	# back to idle mid-shot. Harmless when another emote is active
	# (request_photo returns false then).
	_pose_timer += delta
	if _pose_timer >= 1.4 and _player != null and is_instance_valid(_player):
		_pose_timer = 0.0
		if _player.has_method("_photo_pose"):
			_player._photo_pose()

func _target_transform() -> Transform3D:
	var local := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var pos: Vector3 = _centre + local * _dist
	var dir: Vector3 = (_centre - pos).normalized()
	return Transform3D(Basis.looking_at(dir, Vector3.UP), pos)

func _finish_exit() -> void:
	if photo_cam != null and is_instance_valid(photo_cam):
		photo_cam.queue_free()
	photo_cam = null
	if _saved_cam != null and is_instance_valid(_saved_cam):
		_saved_cam.current = true
	_saved_cam = null
	_free_bar()
	if _player != null and is_instance_valid(_player):
		if _player.has_method("set_hud_visible"):
			_player.set_hud_visible(true)
		if _player.avatar != null and is_instance_valid(_player.avatar):
			_player.avatar.show()
			if not _player.third_person:
				CharacterModels.hide_first_person_parts(_player.avatar)
	_player = null
	active = false

func _build_bar() -> void:
	_free_bar()
	bar = CanvasLayer.new()
	bar.name = "PhotoModeBar"
	bar.layer = 10
	if _player != null:
		_player.add_child(bar)
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	label.position = Vector2(-320, -52)
	label.size = Vector2(640, 32)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = "Photo mode — drag to orbit, wheel to zoom, P take photo, O exit"
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	bar.add_child(label)
	bar.show()

func _free_bar() -> void:
	if bar != null and is_instance_valid(bar):
		bar.queue_free()
	bar = null
