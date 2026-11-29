extends CharacterBody3D
const InteriorDoor = preload("res://scripts/props/interior_door.gd")
const FLASHLIGHT_CLICKS := [preload("res://assets/audio/events/flashlight_on.wav"), preload("res://assets/audio/events/flashlight_off.wav")]
var flashlight_audio: AudioStreamPlayer
var flashlight_sound_events := 0
var door_prompt: Label

const InputRouter = preload("res://scripts/player/input_router.gd")
const CharacterData = preload("res://scripts/player/character_data.gd")
const CharacterModels = preload("res://scripts/player/character_models.gd")
const WalkCycle = preload("res://scripts/player/walk_cycle.gd")
const Emotes = preload("res://scripts/player/emotes.gd")
const GlbCharacter = preload("res://scripts/player/glb_character.gd")
const PaintingView = preload("res://scripts/player/painting_view.gd")
const PhotoMode = preload("res://scripts/player/photo_mode.gd")
const Collectibles = preload("res://scripts/museum/collectibles.gd")
const TeleportMap = preload("res://scripts/museum/teleport_map.gd")
const HudButtons = preload("res://scripts/player/hud_buttons.gd")
const FpsCounter = preload("res://scripts/player/fps_counter.gd")
@onready var game_input: InputRouter = get_node("/root/GameInput")


# Movement speeds
const WALK_SPEED = 2.0
const SPRINT_SPEED = 4.0
const CROUCH_SPEED = 1.6
const JUMP_VELOCITY = 4.2
const GRAVITY = 14.0

# Mouse sensitivity
@export var mouse_sensitivity: float = 0.002
# Sensitivity presets (Pro, 2026-11-28): Normal 1.0x / High 2.0x, set
# once and saved. The fine slider (player.camera.sensitivity,
# 0.0001-0.02) is the base; the preset multiplies it. The multiplier
# applies to the same relative-motion path for a laptop trackpad and
# an external mouse, so both get the preset.
const SENSITIVITY_PRESETS := {"normal": 1.0, "high": 2.0}
var sensitivity_preset: String = "normal"

func refresh_sensitivity() -> void:
	# Effective look speed = base slider x preset multiplier. Reads
	# the effective settings (launch file + preferences overlay), so
	# it picks up a preset saved to user://preferences.json and a
	# preset changed live from the settings screen or the H key.
	var base: float = GameSettings.value("player.camera.sensitivity")
	var preset: String = str(GameSettings.value("player.camera.sensitivity_preset"))
	if not SENSITIVITY_PRESETS.has(preset):
		preset = "normal"
	sensitivity_preset = preset
	mouse_sensitivity = base * float(SENSITIVITY_PRESETS[preset])

# Camera Bobbing
const BOB_FREQ = 2.4
const BOB_AMP = 0.04
var _bob_timer: float = 0.0
var _step_cooldown: float = 0.0

# Crouching
const STAND_HEIGHT = 1.8
const CROUCH_HEIGHT = 1.1
const STAND_CAM_Y = 1.6
const CROUCH_CAM_Y = 0.9
var _is_crouching: bool = false
var _standing_shape := CapsuleShape3D.new()

# Legacy stamina value retained for capture/replay compatibility.
var stamina: float = 100.0
const MAX_STAMINA = 100.0

# Nodes
@onready var neck: Node3D = $Neck
@onready var camera: Camera3D = $Neck/Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var flashlight: SpotLight3D = $Neck/Camera3D/Flashlight
@onready var footstep_audio: AudioStreamPlayer3D = $FootstepAudio

# Audio resources
var footstep_sounds: Array[AudioStream] = [
	preload("res://assets/audio/footstep_carpet_1.wav"),
	preload("res://assets/audio/footstep_carpet_2.wav"),
	preload("res://assets/audio/footstep_carpet_3.wav")
]
var _cursor_locked: bool = true
var _controller_jump := false
var vr: Node3D = null
var avatar: Node3D = null
var teleport_map: CanvasLayer = null
var hud_buttons: Control = null
var fps_counter: Control = null
# Third-person (PUBG-style) camera: a boom behind the character. Default view.
var third_person := true
var tpp_arm: SpringArm3D = null
var tpp_camera: Camera3D = null
var _facing_yaw := 0.0

var walk_speed: float = WALK_SPEED
var sprint_speed: float = SPRINT_SPEED
var crouch_speed: float = CROUCH_SPEED
var jump_velocity: float = JUMP_VELOCITY
var gravity: float = GRAVITY
var bob_frequency: float = BOB_FREQ
var bob_amplitude: float = BOB_AMP
var max_stamina: float = MAX_STAMINA
var invert_y: bool = false
# Procedural walk cycle (legs step, arms swing, body bobs).
var _walk_cycle := WalkCycle.new()
# Procedural emotes (G wave, X sit, R photo pose, I inspect artwork).
# New keys only — the K take-frame handler is untouched.
var _emotes := Emotes.new()
# GLB character driver (CharacterCreator rigs): owns the AnimationPlayer
# clips and the bone-pose emotes for imported .glb avatars. It does
# nothing for the built (pivot) characters — those keep _walk_cycle /
# _emotes. Routed by GlbCharacter.is_glb_avatar(avatar) below.
var _glb := GlbCharacter.new()
# Take a photo frame in hand: press K once. See _on_take_key_pressed().
const FRAME_REACH := 2.2
const FRAME_SCAN_INTERVAL := 0.15
var take_prompt: Label
var _held_frame: Node3D = null
var _held_home := {}
var _near_frame: Node3D = null
var _frame_scan_timer := 0.0
# Momo the Shiba Inu: press E nearby to pet her. See _scan_dog().
const DOG_REACH := 2.2
const DOG_SCAN_INTERVAL := 0.15
var dog_prompt: Label
var _near_dog: Node3D = null
var _dog_scan_timer := 0.0
# Interactive painting viewing: press E near a wall frame. See
# painting_view.gd — the camera tweens to the painting and back.
var _painting_view := PaintingView.new()
var view_prompt: Label
# Video TVs: press E near a TV to open the control panel. See
# video_panel.gd — the panel plays/pauses/restarts the TV and sets
# its volume; movement freezes while it is open.
const VideoPanel = preload("res://scripts/player/video_panel.gd")
var _video_panel := VideoPanel.new()
var tv_prompt: Label
const TV_REACH := 2.6
const TV_SCAN_INTERVAL := 0.15
var _near_tv: Node3D = null
var _tv_scan_timer := 0.0
# Phase 6 — secret-room prompts: the library bookshelf and the
# shoji alcove panel. Prompt-only: E itself is handled by the
# secret systems' own _input (special_rooms / hidden_alcove),
# so interact() never claims E for them and the E-priority chain
# (painting -> video -> dog > frame > TV > door) is untouched.
const BOOKSHELF_REACH := 3.0
const PANEL_REACH := 3.0
const SECRET_SCAN_INTERVAL := 0.15
var bookshelf_prompt: Label
var panel_prompt: Label
var _near_bookshelf: Node3D = null
var _near_panel: Node3D = null
var _bookshelf_scan_timer := 0.0
var _panel_scan_timer := 0.0
# Phase 6 collectibles: E near a marker in the "collectibles"
# group. Same proximity + facing + line-of-sight scan pattern
# as _scan_dog / _scan_near_tv; E-priority is painting > video
# > dog > frame > TV > COLLECTIBLE > door (see interact()).
const COLLECTIBLE_REACH := 2.2
const COLLECTIBLE_SCAN_INTERVAL := 0.15
var collectible_prompt: Label
var _near_collectible: Node3D = null
var _collectible_scan_timer := 0.0
# Phase 6 photography mode (O): free orbit camera, HUD hidden,
# avatar kept in the R photo pose; P takes the photo through
# the existing DeveloperCapture save path. See photo_mode.gd.
var _photo_mode := PhotoMode.new()
# Phase 6 inventory (Tab): compact gold-bordered panel, top
# right below the MAP / CHARACTER buttons; movement continues
# while it is open; Tab or Esc closes it.
var _inventory_panel: PanelContainer = null
var _inventory_rows: VBoxContainer = null
var _inventory_header: Label = null
var _inventory_open := false
var _hud_visible := true

func _ready() -> void:
	walk_speed = GameSettings.value("player.movement.walk_speed")
	sprint_speed = GameSettings.value("player.movement.sprint_speed")
	crouch_speed = GameSettings.value("player.movement.crouch_speed")
	jump_velocity = GameSettings.value("player.movement.jump_velocity")
	gravity = GameSettings.value("player.movement.gravity")
	bob_frequency = GameSettings.value("player.camera.bob_frequency")
	bob_amplitude = GameSettings.value("player.camera.bob_amplitude")
	max_stamina = GameSettings.value("player.stamina.maximum")
	refresh_sensitivity()
	invert_y = GameSettings.value("player.camera.invert_y")
	camera.fov = GameSettings.value("player.camera.fov_degrees")
	flashlight.visible = GameSettings.value("player.flashlight.initially_on")
	flashlight.shadow_enabled = GameSettings.value("lighting.shadows_enabled")
	flashlight_audio = AudioStreamPlayer.new()
	flashlight_audio.bus = "Settings_impacts"
	add_child(flashlight_audio)
	avatar = CharacterModels.build_avatar(CharacterData.load_choice())
	add_child(avatar)
	# Third-person boom: the camera rides a spring arm behind the character,
	# parented to the neck so it follows the same yaw and pitch as the
	# first-person camera. The arm extends along +Z (behind the character).
	tpp_arm = SpringArm3D.new()
	tpp_arm.name = "TppSpring"
	tpp_arm.spring_length = 3.4
	tpp_arm.margin = 0.3
	neck.add_child(tpp_arm)
	tpp_camera = Camera3D.new()
	tpp_camera.name = "TppCamera"
	tpp_camera.fov = camera.fov
	tpp_camera.near = 0.05
	# far 800: the Fuji vista sits ~540 m out (was 120, which clipped it).
	tpp_camera.far = 800.0
	tpp_arm.add_child(tpp_camera)
	_facing_yaw = neck.rotation.y
	set_view_mode(true)
	teleport_map = TeleportMap.new()
	teleport_map.name = "TeleportMap"
	add_child(teleport_map)
	# Always-visible MAP / CHARACTER buttons on the HUD (top right).
	# A child of $UI, so VR hides them together with the rest of the HUD.
	hud_buttons = HudButtons.new()
	hud_buttons.name = "HudButtons"
	get_node("UI").add_child(hud_buttons)
	hud_buttons.setup(self)
	# Tiny FPS readout (bottom-left). On automatically at the 120 FPS
	# limit, or via Settings -> Display -> Show FPS counter; F9 toggles it.
	fps_counter = FpsCounter.new()
	fps_counter.name = "FpsCounter"
	get_node("UI").add_child(fps_counter)
	stamina = max_stamina
	footstep_audio.bus = "Settings_footsteps"
	game_input.device_changed.connect(_on_input_device_changed)
	game_input.controller_action.connect(_on_controller_action)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	call_deferred("_ensure_mouse_capture")
	var door_layer := CanvasLayer.new()
	add_child(door_layer)
	door_prompt = Label.new()
	door_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	door_prompt.position = Vector2(-150, 10)
	door_prompt.size = Vector2(300,32)
	door_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_layer.add_child(door_prompt)
	door_prompt.hide()
	# "E View painting" prompt, above the take prompt. The prompts stack
	# top to bottom (door 10, view 52, take 94, dog 136, TV 178,
	# bookshelf 220, panel 262, collectible 304) with a 42 px step, so
	# they never overlap; the door prompt moved up to make room.
	view_prompt = Label.new()
	view_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	view_prompt.position = Vector2(-160, 52)
	view_prompt.size = Vector2(320, 32)
	view_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_layer.add_child(view_prompt)
	view_prompt.hide()
	# "Press K to take this frame" prompt, below the view prompt.
	take_prompt = Label.new()
	take_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	take_prompt.position = Vector2(-160, 94)
	take_prompt.size = Vector2(320, 32)
	take_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_layer.add_child(take_prompt)
	take_prompt.hide()
	# "E Pet dog" prompt, below the take prompt. Shown only when Momo
	# the Shiba Inu is close by with a clear line of sight.
	dog_prompt = Label.new()
	dog_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dog_prompt.position = Vector2(-160, 136)
	dog_prompt.size = Vector2(320, 32)
	dog_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_layer.add_child(dog_prompt)
	dog_prompt.hide()
	# "E Watch video" prompt, below the dog prompt. Shown only when a
	# TV is close by in front of the player with a clear line of sight.
	tv_prompt = Label.new()
	tv_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	tv_prompt.position = Vector2(-160, 178)
	tv_prompt.size = Vector2(320, 32)
	tv_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_layer.add_child(tv_prompt)
	tv_prompt.hide()
	# Phase 6 — "E Open bookshelf" prompt, below the TV prompt.
	# Same 320x32 label, 42 px spacing, so nothing overlaps.
	bookshelf_prompt = Label.new()
	bookshelf_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	bookshelf_prompt.position = Vector2(-160, 220)
	bookshelf_prompt.size = Vector2(320, 32)
	bookshelf_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_layer.add_child(bookshelf_prompt)
	bookshelf_prompt.hide()
	# Phase 6 — "E Slide panel" prompt, below the bookshelf prompt.
	panel_prompt = Label.new()
	panel_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel_prompt.position = Vector2(-160, 262)
	panel_prompt.size = Vector2(320, 32)
	panel_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_layer.add_child(panel_prompt)
	panel_prompt.hide()
	# "E Take <name>" prompt, below the panel prompt at y 304 (the
	# shared stack: door 10, view 52, take 94, dog 136, TV 178,
	# bookshelf 220, panel 262, collectible 304).
	collectible_prompt = Label.new()
	collectible_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	collectible_prompt.position = Vector2(-160, 304)
	collectible_prompt.size = Vector2(320, 32)
	collectible_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_layer.add_child(collectible_prompt)
	collectible_prompt.hide()
	_build_inventory()
	if not GameSettings.replay_report.is_empty():
		restore_bug_pose(GameSettings.replay_report.player)

	if "--vr" in OS.get_cmdline_user_args() and not get_parent().get_parent().has_method("attach_vr_menu"):
		call_deferred("_start_vr")

func _start_vr() -> void:
	if vr != null: return
	var xr_interface := XRServer.find_interface("OpenXR")
	if xr_interface == null or not xr_interface.is_initialized():
		push_warning("VR unavailable. Connect the headset and select Enter VR from the menu.")
		return
	var adapter = preload("res://scripts/vr/vr_game.gd").new()
	adapter.player = self
	add_child(adapter)
	if adapter.active:
		vr = adapter
		if avatar != null:
			avatar.hide()
	else:
		adapter.queue_free()

func bug_pose() -> Dictionary:
	var format = SettingsLoader.BugReport
	return {"position": format.vector(global_position), "rotation": format.vector(rotation),
		"neck_position": format.vector(neck.position), "neck_rotation": format.vector(neck.rotation),
		"camera_position": format.vector(camera.position), "camera_rotation": format.vector(camera.rotation),
		"camera_fov": camera.fov, "velocity": format.vector(velocity), "crouching": _is_crouching,
		"capsule_height": collision_shape.shape.height, "stamina": stamina,
		"bob_timer": _bob_timer, "flashlight_on": flashlight.visible}

func restore_bug_pose(pose: Dictionary) -> void:
	var format = SettingsLoader.BugReport
	global_position = format.to_vector(pose.position)
	rotation = format.to_vector(pose.rotation)
	neck.position = format.to_vector(pose.neck_position)
	neck.rotation = format.to_vector(pose.neck_rotation)
	camera.position = format.to_vector(pose.camera_position)
	camera.rotation = format.to_vector(pose.camera_rotation)
	camera.fov = pose.camera_fov
	velocity = format.to_vector(pose.velocity)
	_is_crouching = pose.crouching
	collision_shape.shape = collision_shape.shape.duplicate()
	collision_shape.shape.height = pose.capsule_height
	collision_shape.position.y = pose.capsule_height * 0.5
	stamina = pose.stamina
	_bob_timer = pose.bob_timer
	flashlight.visible = pose.flashlight_on

func _ensure_mouse_capture() -> void:
	if _cursor_locked:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_controller_jump = false
		velocity.x = 0.0
		velocity.z = 0.0
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if _cursor_locked:
			call_deferred("_ensure_mouse_capture")

func _on_input_device_changed() -> void:
	_controller_jump = false
	# Remove carried horizontal motion from the previous device immediately.
	velocity.x = 0.0
	velocity.z = 0.0

func _on_controller_action(action: StringName) -> void:
	if get_tree().paused or vr != null:
		return
	match action:
		&"jump": _controller_jump = true
		&"flashlight": toggle_flashlight()
		&"cursor": _toggle_cursor()
		&"interact":
			if _cursor_locked:
				interact()

func interact(origin: Node3D = null) -> void:
	# E-conflict rule (priority order): if a painting is already open,
	# E closes it; if a video panel is open, E closes that; otherwise
	# the dog wins when she is close by; then a wall frame in front of
	# the player opens the painting view; then a TV in front opens the
	# video panel; then a collectible in front is taken; doors work
	# everywhere else, exactly as before. The frame, TV and
	# collectible checks are proximity + facing + line of sight, so E
	# never views or watches through a wall and never opens a door by
	# accident while viewing a painting or watching a TV.
	if _painting_view.viewing:
		_painting_view.close_view()
		return
	if _video_panel.is_open():
		_video_panel.close_panel()
		return
	_scan_dog()
	if _near_dog != null and is_instance_valid(_near_dog):
		_near_dog.pet()
		return
	_scan_near_frame()
	if _near_frame != null and is_instance_valid(_near_frame):
		_open_painting_view(_near_frame)
		return
	_scan_near_tv()
	if _near_tv != null and is_instance_valid(_near_tv):
		_open_video_panel(_near_tv)
		return
	_scan_near_collectible()
	if _near_collectible != null and is_instance_valid(_near_collectible):
		_collect(_near_collectible)
		return
	var source := camera if origin == null else origin
	var door := InteriorDoor.target(source, self)
	if door != null: door.interact()

## Open the video control panel for a TV. Emotes are cancelled first,
## like the painting view does, so the visitor stands still to watch.
func _open_video_panel(tv: Node3D) -> void:
	_emotes.cancel()
	_glb.cancel()
	_video_panel.open_panel(self, tv)

## Open the painting view on a wall frame. The frame carries its photo
## catalog entry as metadata (title / path / dimensions) — see
## museum_manager.gd; the panel shows only that real data.
func _open_painting_view(frame: Node3D) -> void:
	_emotes.cancel()
	_glb.cancel()
	var entry: Dictionary = frame.get_meta("photo_entry", {})
	_painting_view.begin_view(self, frame, entry)

## Is Momo close enough to pet (within reach, nothing between us)?
## Scanned a few times a second, like the wall frames.
func _scan_dog() -> void:
	_near_dog = null
	if get_tree() == null or camera == null:
		return
	var dog := get_tree().get_first_node_in_group("shiba_dog") as Node3D
	if dog == null:
		return
	var to: Vector3 = dog.global_position - global_position
	to.y = 0.0
	if to.length() > DOG_REACH:
		return
	var from := camera.global_position
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, dog.global_position + Vector3.UP * 0.3, 1, [get_rid()]))
	if not hit.is_empty() and (hit.collider as Node) != dog:
		return
	_near_dog = dog

func _update_dog_prompt(delta: float) -> void:
	if dog_prompt == null:
		return
	dog_prompt.hide()
	if vr != null or not _cursor_locked or not game_input.focused:
		return
	if _painting_view.viewing or _video_panel.is_open():
		return
	_dog_scan_timer -= delta
	if _dog_scan_timer <= 0.0:
		_dog_scan_timer = DOG_SCAN_INTERVAL
		_scan_dog()
	if _near_dog != null and is_instance_valid(_near_dog):
		dog_prompt.text = "E Pet dog"
		dog_prompt.show()

func toggle_flashlight() -> void:
	flashlight.visible = not flashlight.visible
	if GameSettings.value("audio.impacts.enabled"):
		flashlight_audio.stream = FLASHLIGHT_CLICKS[0 if flashlight.visible else 1]
		flashlight_audio.play()
		flashlight_sound_events += 1

func toggle_teleport_map() -> void:
	if teleport_map == null:
		return
	if teleport_map.is_open():
		teleport_map.close_map()
	else:
		teleport_map.open_map(self)

## Swap the visible character mid-visit (from the HUD CHARACTER button):
## rebuild the player avatar as the chosen gender and keep the current
## view mode (whole character in TPP, head/hair hidden in FPP).
## Rebuilding is also how a changed "character.outfit" setting
## applies: pick the same character again here and the new outfit
## is dressed (there is no live re-dress of the current avatar).
## A frame held in hand goes back to its wall slot first, so it is not
## lost with the old avatar.
func switch_character(gender: String) -> void:
	_painting_view.cancel_view()
	_video_panel.close_panel()
	_photo_mode.cancel()
	_close_inventory()
	_emotes.cancel()
	_glb.cancel()
	if _held_frame != null and is_instance_valid(_held_frame):
		_put_back_frame()
	if avatar != null and is_instance_valid(avatar):
		avatar.queue_free()
	avatar = CharacterModels.build_avatar(gender)
	add_child(avatar)
	avatar.rotation.y = _facing_yaw if third_person else neck.rotation.y
	set_view_mode(third_person)

## Open the "Who are you?" select during play (HUD CHARACTER button).
func open_character_select() -> void:
	var application := get_tree().root.get_node_or_null("Application")
	if application != null and application.has_method("open_character_select"):
		application.open_character_select()

## --- Take a photo frame in hand (press K once) ---
##
## One K press toggles take / put-back — no mouse click, no double press.
## Walk up to a frame and press K once while standing still: the
## character takes the frame in hand and holds it (the wall slot is left
## empty). Walk back to the empty slot and press K once more: the
## character sets the frame back in the wall.
## K only takes / puts back when the player is standing still next to a
## frame (or holding a frame near its home slot). While moving, K does
## nothing; S still walks backwards as normal.

func _is_standing_still() -> bool:
	if Vector2(velocity.x, velocity.z).length() > 0.15:
		return false
	if game_input.using_controller():
		return game_input.movement() == Vector2.ZERO
	return not (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_D))

func _on_take_key_pressed() -> void:
	if _held_frame != null and is_instance_valid(_held_frame) and _near_home_slot():
		_put_back_frame()
		return
	if _held_frame == null and _near_frame != null and is_instance_valid(_near_frame) and _is_standing_still():
		_take_frame(_near_frame)

## Inspect the nearest wall frame (I): only when standing still near a
## frame. The character turns to face it and leans in for a few seconds.
## Far from any frame, I does nothing.
func _request_inspect() -> void:
	_scan_near_frame()
	if _near_frame != null and is_instance_valid(_near_frame):
		var to: Vector3 = _near_frame.global_position - global_position
		if GlbCharacter.is_glb_avatar(avatar):
			_glb.request_inspect(atan2(-to.x, -to.z))
		else:
			_emotes.request_inspect(atan2(-to.x, -to.z))

func _hand_anchor() -> Node3D:
	if avatar == null or not is_instance_valid(avatar):
		return null
	# The anchor lives under the right-arm pivot, not directly under the avatar.
	return avatar.find_child("HandAnchor", true, false) as Node3D

func _take_frame(frame: Node3D) -> void:
	var anchor := _hand_anchor()
	if anchor == null:
		return
	_held_home = {
		"parent": frame.get_parent(),
		"position": frame.position,
		"rotation": frame.rotation,
		"scale": frame.scale,
		"global_position": frame.global_position,
	}
	frame.remove_from_group("photo_frames")
	frame.set_meta("taken", true)
	frame.reparent(anchor, false)
	frame.position = Vector3(0, -0.22, 0)
	frame.rotation = Vector3(0, PI, 0)
	frame.scale = Vector3.ONE * 0.35
	_held_frame = frame

func _put_back_frame() -> void:
	if _held_frame == null or not is_instance_valid(_held_frame) or _held_home.is_empty():
		return
	var frame := _held_frame
	_held_frame = null
	frame.reparent(_held_home["parent"], false)
	frame.position = _held_home["position"]
	frame.rotation = _held_home["rotation"]
	frame.scale = _held_home["scale"]
	frame.set_meta("taken", false)
	frame.add_to_group("photo_frames")
	_held_home = {}

func _near_home_slot() -> bool:
	if _held_frame == null or _held_home.is_empty():
		return false
	var home: Vector3 = _held_home["global_position"]
	return global_position.distance_to(home) <= FRAME_REACH

## Nearest wall frame in front of the player, within reach. Scanned a few
## times a second (there can be hundreds of frames in the museum).
func _scan_near_frame() -> void:
	_near_frame = null
	if get_tree() == null or camera == null:
		return
	var forward := -camera.global_transform.basis.z
	var best: Node3D = null
	var best_dist := FRAME_REACH
	for frame in get_tree().get_nodes_in_group("photo_frames"):
		var node := frame as Node3D
		if node == null:
			continue
		var to: Vector3 = node.global_position - global_position
		var dist := to.length()
		if dist > FRAME_REACH:
			continue
		if to.normalized().dot(forward) < 0.35:
			continue
		if best == null or dist < best_dist:
			best = node
			best_dist = dist
	_near_frame = best

func _update_take_prompt(delta: float) -> void:
	if take_prompt == null:
		return
	take_prompt.hide()
	if vr != null or not _cursor_locked or not game_input.focused:
		return
	if _painting_view.viewing or _video_panel.is_open():
		return
	_frame_scan_timer -= delta
	if _frame_scan_timer <= 0.0:
		_frame_scan_timer = FRAME_SCAN_INTERVAL
		_scan_near_frame()
	if _held_frame != null and is_instance_valid(_held_frame):
		if _near_home_slot():
			take_prompt.text = "Press K to put it back"
			take_prompt.show()
	elif _near_frame != null and is_instance_valid(_near_frame):
		take_prompt.text = "Press K to take this frame"
		take_prompt.show()

## "E View painting" prompt, above the take prompt. It reuses the
## nearest-frame scan the take prompt already does, so it appears for
## exactly the same frames K can take — and never overlaps the take
## prompt (the two labels are stacked 10 px apart).
func _update_view_prompt(_delta: float) -> void:
	if view_prompt == null:
		return
	view_prompt.hide()
	if vr != null or not _cursor_locked or not game_input.focused:
		return
	if _painting_view.viewing or _video_panel.is_open():
		return
	if _near_frame != null and is_instance_valid(_near_frame):
		view_prompt.text = "E View painting"
		view_prompt.show()

## Nearest TV in front of the player, within reach, with a clear line
## of sight. Scanned a few times a second, like the wall frames and
## the dog — the raycast stops E from watching a TV through a wall.
func _scan_near_tv() -> void:
	_near_tv = null
	if get_tree() == null or camera == null:
		return
	var forward := -camera.global_transform.basis.z
	var best: Node3D = null
	var best_dist := TV_REACH
	for tv in get_tree().get_nodes_in_group("museum_tvs"):
		var node := tv as Node3D
		if node == null:
			continue
		var to: Vector3 = node.global_position - global_position
		var dist := to.length()
		if dist > TV_REACH:
			continue
		if to.normalized().dot(forward) < 0.35:
			continue
		if dist < best_dist:
			best = node
			best_dist = dist
	if best == null:
		return
	var from := camera.global_position
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, best.global_position, 1, [get_rid()]))
	if not hit.is_empty() and (hit.position as Vector3).distance_to(from) < best_dist - 0.3:
		return
	_near_tv = best

## "E Watch video" prompt, below the dog prompt. It appears only when
## a TV is the nearest thing in front of the player.
func _update_tv_prompt(delta: float) -> void:
	if tv_prompt == null:
		return
	tv_prompt.hide()
	if vr != null or not _cursor_locked or not game_input.focused:
		return
	if _painting_view.viewing or _video_panel.is_open():
		return
	_tv_scan_timer -= delta
	if _tv_scan_timer <= 0.0:
		_tv_scan_timer = TV_SCAN_INTERVAL
		_scan_near_tv()
	if _near_tv != null and is_instance_valid(_near_tv):
		tv_prompt.text = "E Watch video"
		tv_prompt.show()

## Phase 6 — nearest secret bookshelf (library) within reach,
## with a clear line of sight. Scanned a few times a second,
## like the dog and the TVs — the raycast stops the prompt
## showing through the library wall.
func _scan_bookshelf() -> void:
	_near_bookshelf = null
	if get_tree() == null or camera == null:
		return
	var shelf := get_tree().get_first_node_in_group("secret_bookshelf") as Node3D
	if shelf == null:
		return
	# Fixed aim: the concealed doorway. The shelf slides away
	# from it when open, so the prompt must not follow the shelf.
	var rooms := get_tree().get_first_node_in_group("special_rooms")
	var aim: Vector3 = shelf.global_position + Vector3(0, 1.5, 0)
	if rooms != null and rooms.has_method("shelf_aim_point"):
		aim = rooms.shelf_aim_point()
	var to: Vector3 = aim - global_position
	if to.length() > BOOKSHELF_REACH:
		return
	# Line of sight, TV-style: blocked only when something sits
	# BETWEEN the camera and the doorway (a hit at/beyond the
	# doorway itself — the open shelf, the pocket wall — is fine).
	var from := camera.global_position
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, aim, 1, [get_rid()]))
	if not hit.is_empty() and (hit.position as Vector3).distance_to(from) < to.length() - 0.3:
		return
	_near_bookshelf = shelf

func _is_bookshelf_open() -> bool:
	var rooms := get_tree().get_first_node_in_group("special_rooms")
	if rooms != null and rooms.has_method("is_shelf_open"):
		return bool(rooms.is_shelf_open())
	return false

## "E Open bookshelf" / "E Close bookshelf" prompt, below the TV
## prompt. Prompt-only: the shelf itself toggles in
## special_rooms.gd, so this never claims E in interact().
func _update_bookshelf_prompt(delta: float) -> void:
	if bookshelf_prompt == null:
		return
	bookshelf_prompt.hide()
	if vr != null or not _cursor_locked or not game_input.focused:
		return
	if _painting_view.viewing or _video_panel.is_open():
		return
	_bookshelf_scan_timer -= delta
	if _bookshelf_scan_timer <= 0.0:
		_bookshelf_scan_timer = SECRET_SCAN_INTERVAL
		_scan_bookshelf()
	if _near_bookshelf != null and is_instance_valid(_near_bookshelf):
		bookshelf_prompt.text = "E Close bookshelf" if _is_bookshelf_open() else "E Open bookshelf"
		bookshelf_prompt.show()

## Phase 6 — nearest secret shoji panel (Living Art alcove)
## within reach, with a clear line of sight. Same pattern as
## the bookshelf scan above.
func _scan_panel() -> void:
	_near_panel = null
	if get_tree() == null or camera == null:
		return
	var panel := get_tree().get_first_node_in_group("secret_shoji_panel") as Node3D
	if panel == null:
		return
	# Fixed aim: the alcove doorway. The panel slides away from
	# it when open, so the prompt must not follow the panel.
	var alcove := get_tree().get_first_node_in_group("hidden_alcove")
	var aim: Vector3 = panel.global_position + Vector3(0, 1.2, 0)
	if alcove != null and alcove.has_method("panel_aim_point"):
		aim = alcove.panel_aim_point()
	var to: Vector3 = aim - global_position
	if to.length() > PANEL_REACH:
		return
	var from := camera.global_position
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, aim, 1, [get_rid()]))
	if not hit.is_empty() and (hit.position as Vector3).distance_to(from) < to.length() - 0.3:
		return
	_near_panel = panel

func _is_panel_open() -> bool:
	var alcove := get_tree().get_first_node_in_group("hidden_alcove")
	if alcove != null and alcove.has_method("is_panel_open"):
		return bool(alcove.is_panel_open())
	return false

## "E Slide panel" / "E Close panel" prompt, below the bookshelf
## prompt. Prompt-only, like the bookshelf prompt above.
func _update_panel_prompt(delta: float) -> void:
	if panel_prompt == null:
		return
	panel_prompt.hide()
	if vr != null or not _cursor_locked or not game_input.focused:
		return
	if _painting_view.viewing or _video_panel.is_open():
		return
	_panel_scan_timer -= delta
	if _panel_scan_timer <= 0.0:
		_panel_scan_timer = SECRET_SCAN_INTERVAL
		_scan_panel()
	if _near_panel != null and is_instance_valid(_near_panel):
		panel_prompt.text = "E Close panel" if _is_panel_open() else "E Slide panel"
		panel_prompt.show()

## Phase 6 — the DirectionArrows node of the wing the player is
## currently in: nearest one by distance to its wing origin.
func _nearest_arrows() -> Node:
	var best: Node = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("direction_arrows"):
		var d := global_position.distance_to((node as Node3D).global_position)
		if d < best_dist:
			best_dist = d
			best = node
	return best

## Nearest collectible in front of the player, within reach, with
## a clear line of sight. Horizontal distance + facing (the marker
## floats ~1 m up, so a 3D distance would fail the facing test);
## the raycast then proves the marker itself is visible.
func _scan_near_collectible() -> void:
	_near_collectible = null
	if get_tree() == null or camera == null:
		return
	var forward := -camera.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return
	forward = forward.normalized()
	var best: Node3D = null
	var best_dist := COLLECTIBLE_REACH
	for node in get_tree().get_nodes_in_group("collectibles"):
		var marker := node as Node3D
		if marker == null or not marker.visible:
			continue
		if bool(marker.get_meta("collected", false)):
			continue
		var to: Vector3 = marker.global_position - global_position
		var flat := to
		flat.y = 0.0
		var dist := flat.length()
		if dist > COLLECTIBLE_REACH:
			continue
		if flat.normalized().dot(forward) < 0.35:
			continue
		if dist < best_dist:
			best = marker
			best_dist = dist
	if best == null:
		return
	var from := camera.global_position
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, best.global_position, 1, [get_rid()]))
	if not hit.is_empty() and (hit.position as Vector3).distance_to(from) < best.global_position.distance_to(from) - 0.3:
		return
	_near_collectible = best

## "E Take <name>" prompt, below the TV prompt at y 262.
func _update_collectible_prompt(delta: float) -> void:
	if collectible_prompt == null:
		return
	collectible_prompt.hide()
	if vr != null or not _cursor_locked or not game_input.focused:
		return
	if _painting_view.viewing or _video_panel.is_open():
		return
	_collectible_scan_timer -= delta
	if _collectible_scan_timer <= 0.0:
		_collectible_scan_timer = COLLECTIBLE_SCAN_INTERVAL
		_scan_near_collectible()
	if _near_collectible != null and is_instance_valid(_near_collectible):
		collectible_prompt.text = "E Take " + String(_near_collectible.get_meta("collectible_name", "collectible"))
		collectible_prompt.show()

## Take a collectible: persist it (progress.json), hide its marker
## in every loaded wing, refresh the inventory if open, toast.
func _collect(marker: Node3D) -> void:
	var id := String(marker.get_meta("collectible_id", ""))
	var display_name := String(marker.get_meta("collectible_name", "a collectible"))
	if id.is_empty():
		return
	if not Collectibles.collect(id):
		return
	marker.hide()
	marker.set_meta("collected", true)
	for other in get_tree().get_nodes_in_group("collectibles"):
		if other != marker and String((other as Node).get_meta("collectible_id", "")) == id:
			(other as Node3D).hide()
			(other as Node).set_meta("collected", true)
	_near_collectible = null
	if _inventory_open:
		_refresh_inventory()
	if hud_buttons != null and hud_buttons.has_method("show_toast"):
		hud_buttons.show_toast("Collected: %s (%d/%d)" % [display_name, Collectibles.collected_count(), Collectibles.total_count()])

## --- Collection inventory (Tab, Phase 6) ---
##
## Compact gold-bordered panel, top right below the MAP /
## CHARACTER buttons (y 220..540, clear of the screen centre).
## Rows are ~30 px, small typography, grouped by kind with a
## have/total count ("Sakura Token  1/2"). Movement CONTINUES
## while it is open (documented choice); Tab or Esc closes it.
func _build_inventory() -> void:
	_inventory_panel = PanelContainer.new()
	_inventory_panel.name = "CollectionPanel"
	_inventory_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_inventory_panel.position = Vector2(-380, 220)
	_inventory_panel.size = Vector2(360, 320)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.05, 0.92)
	style.set_border_width_all(2)
	style.border_color = Color("d4af37")
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_inventory_panel.add_theme_stylebox_override("panel", style)
	_inventory_rows = VBoxContainer.new()
	_inventory_rows.add_theme_constant_override("separation", 2)
	_inventory_panel.add_child(_inventory_rows)
	_inventory_header = Label.new()
	_inventory_header.add_theme_font_size_override("font_size", 18)
	_inventory_header.add_theme_color_override("font_color", Color("e7bb67"))
	_inventory_rows.add_child(_inventory_header)
	var hint := Label.new()
	hint.text = "Tab or Esc: close — movement continues"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.6))
	_inventory_rows.add_child(hint)
	get_node("UI").add_child(_inventory_panel)
	_inventory_panel.hide()

func toggle_inventory() -> void:
	_inventory_open = not _inventory_open
	if _inventory_open:
		_refresh_inventory()
		_inventory_panel.show()
	else:
		_inventory_panel.hide()

func _close_inventory() -> void:
	_inventory_open = false
	if _inventory_panel != null:
		_inventory_panel.hide()

func _refresh_inventory() -> void:
	if _inventory_header == null or _inventory_rows == null:
		return
	while _inventory_rows.get_child_count() > 2:
		var old := _inventory_rows.get_child(2)
		_inventory_rows.remove_child(old)
		old.queue_free()
	_inventory_header.text = "Collection — %d/%d collected" % [Collectibles.collected_count(), Collectibles.total_count()]
	for row in Collectibles.inventory_rows():
		var label := Label.new()
		var mark := "✓ " if int(row["have"]) >= int(row["total"]) else "· "
		label.text = "%s%s  %d/%d" % [mark, String(row["label"]), int(row["have"]), int(row["total"])]
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
		_inventory_rows.add_child(label)

## Hide / restore the whole HUD (the $UI layer plus every centre
## prompt label). Photo mode hides it; exiting restores it.
func set_hud_visible(visible: bool) -> void:
	_hud_visible = visible
	var ui := get_node_or_null("UI")
	if ui != null:
		ui.visible = visible
	for prompt in [door_prompt, view_prompt, take_prompt, dog_prompt, tv_prompt, bookshelf_prompt, panel_prompt, collectible_prompt]:
		if prompt != null:
			prompt.visible = visible
	if not visible and _inventory_panel != null:
		_inventory_panel.hide()
	elif visible and _inventory_open and _inventory_panel != null:
		_inventory_panel.show()

## The R photo pose, for photo mode (same path as the R key).
func _photo_pose() -> void:
	if avatar == null or not is_instance_valid(avatar):
		return
	if GlbCharacter.is_glb_avatar(avatar):
		_glb.request_photo()
	else:
		_emotes.request_photo()

## Photo-mode entry points (O key, render harness, tests).
func enter_photo_mode() -> bool:
	return _photo_mode.enter(self)

func exit_photo_mode() -> bool:
	return _photo_mode.exit_mode()

func is_photo_mode_active() -> bool:
	return _photo_mode.active

func take_photo_in_photo_mode() -> Dictionary:
	return _photo_mode.take_photo()

## Switch between third-person (PUBG-style, default) and first-person.
## In third-person the whole character is visible; in first-person the
## head and hair are hidden so they never block the camera, exactly as v1.
func set_view_mode(use_tpp: bool) -> void:
	third_person = use_tpp
	if tpp_camera != null:
		tpp_camera.current = use_tpp
	if camera != null:
		camera.current = not use_tpp
	if avatar != null:
		if use_tpp:
			_facing_yaw = avatar.rotation.y
			CharacterModels.show_all_parts(avatar)
			CharacterModels.set_cast_shadows(avatar, false)
		else:
			CharacterModels.hide_first_person_parts(avatar)
			CharacterModels.set_cast_shadows(avatar, true)

func _toggle_cursor() -> void:
	var application := get_tree().root.get_node_or_null("Application")
	if application and application.has_method("pause_menu"):
		application.pause_menu()
		get_viewport().set_input_as_handled()
		return
	_cursor_locked = not _cursor_locked
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if _cursor_locked else Input.MOUSE_MODE_VISIBLE)

func _apply_look(amount: Vector2) -> void:
	neck.rotate_y(-amount.x)
	camera.rotation.x = clamp(camera.rotation.x - amount.y * (-1.0 if invert_y else 1.0), deg_to_rad(-85.0), deg_to_rad(85.0))
	camera.rotation.y = 0.0
	camera.rotation.z = 0.0

func _input(event: InputEvent) -> void:
	if vr != null:
		return
	# Painting view owns all input while it is open: ESC or E closes it,
	# the mouse looks around the painting, the wheel (or + / -) zooms.
	# Nothing else (K, M, V, emotes, doors) runs until it closes.
	if _painting_view.viewing:
		if event is InputEventKey and not event.echo and event.is_action_pressed("ui_cancel"):
			_painting_view.close_view()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
			_painting_view.close_view()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseMotion and _cursor_locked and game_input.focused and not game_input.using_controller():
			_painting_view.look(event.relative, mouse_sensitivity)
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_painting_view.zoom(-0.25)
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_painting_view.zoom(0.25)
				return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_EQUAL or event.physical_keycode == KEY_KP_ADD:
				_painting_view.zoom(-0.25)
				return
			if event.physical_keycode == KEY_MINUS or event.physical_keycode == KEY_KP_SUBTRACT:
				_painting_view.zoom(0.25)
				return
		return
	# Video panel owns input while it is open: ESC or E closes it, and
	# the mouse clicks its buttons (those clicks are NOT marked handled,
	# so the panel's buttons still receive them). Everything else (K, M,
	# V, emotes, doors, mouse look) is blocked until it closes.
	if _video_panel.is_open():
		if event is InputEventKey and not event.echo and event.is_action_pressed("ui_cancel"):
			_video_panel.close_panel()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
			_video_panel.close_panel()
			get_viewport().set_input_as_handled()
			return
		return
	# Photo mode owns input while it is open: O or Esc exits, the
	# mouse orbits, the wheel zooms, P or left-click takes the
	# photo. Everything else (K, M, V, emotes, doors, mouse look)
	# is blocked until it closes.
	if _photo_mode.active:
		if event is InputEventKey and not event.echo and event.is_action_pressed("ui_cancel"):
			_photo_mode.exit_mode()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_O:
			_photo_mode.exit_mode()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseMotion and _cursor_locked and game_input.focused and not game_input.using_controller():
			_photo_mode.look(event.relative, mouse_sensitivity)
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_photo_mode.zoom(-0.25)
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_photo_mode.zoom(0.25)
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				_photo_mode.take_photo()
				get_viewport().set_input_as_handled()
				return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P:
			_photo_mode.take_photo()
			get_viewport().set_input_as_handled()
			return
		return
	# Inventory (Tab) owns Esc while open: Esc closes it instead
	# of releasing the mouse / opening the pause menu.
	if _inventory_open and event is InputEventKey and not event.echo and event.is_action_pressed("ui_cancel"):
		toggle_inventory()
		get_viewport().set_input_as_handled()
		return
	# Click window to capture cursor if it lost focus or was unlocked
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and not _cursor_locked:
			_cursor_locked = true
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		elif event.button_index == MOUSE_BUTTON_LEFT and _cursor_locked:
			# First click frees the mouse so the MAP / CHARACTER buttons
			# on the HUD can be tapped (a captured mouse cannot reach
			# them). Clicking empty space while the mouse is free locks
			# it again for looking around.
			_cursor_locked = false
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	# Mouse look
	if event is InputEventMouseMotion:
		if _cursor_locked and game_input.focused and not game_input.using_controller():
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			_apply_look(event.relative * mouse_sensitivity)

	# Escape to toggle cursor lock
	if event is InputEventKey and not event.echo and event.is_action_pressed("ui_cancel"):
		_toggle_cursor()

	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E and _cursor_locked and game_input.focused and not game_input.using_controller():
		interact()

	# Flashlight toggle
	if not game_input.using_controller() and game_input.focused and event is InputEventKey and event.pressed and event.keycode == KEY_F and not event.echo:
		if flashlight:
			toggle_flashlight()

	# Teleport map (M)
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("open_map"):
		if _cursor_locked and game_input.focused and vr == null and not get_tree().paused:
			toggle_teleport_map()

	# Take a photo frame (press K once). K is a free key, so it takes /
	# puts back whenever the player is standing still next to a frame.
	# S still walks backwards as normal.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_K:
		if _cursor_locked and game_input.focused and vr == null and not get_tree().paused:
			_on_take_key_pressed()

	# Collection inventory (Tab, Phase 6). Tab is free (no input
	# action or key binding uses it anywhere in scripts/).
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB:
		if _cursor_locked and game_input.focused and vr == null and not get_tree().paused and not _painting_view.viewing and not _video_panel.is_open() and not _photo_mode.active:
			toggle_inventory()

	# Photography mode (O, Phase 6). O is free (no binding uses it
	# anywhere in scripts/). Blocked while a painting, a video
	# panel, the map, or the inventory is open.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_O:
		if _cursor_locked and game_input.focused and vr == null and not get_tree().paused and not _painting_view.viewing and not _video_panel.is_open() and not _inventory_open and not teleport_map.is_open():
			_photo_mode.enter(self)

	# Emotes — new keys only (G / X / R / I). The K take-frame handler
	# above is untouched. X was the diagnostics-overlay toggle; the sit
	# press is marked handled so the overlay does not flicker with it
	# (the controller debug action still toggles the overlay).
	if event is InputEventKey and event.pressed and not event.echo and _cursor_locked and game_input.focused and vr == null and not get_tree().paused:
		match event.physical_keycode:
			KEY_G:
				if _is_standing_still():
					if GlbCharacter.is_glb_avatar(avatar):
						_glb.request_wave()
					else:
						_emotes.request_wave()
			KEY_X:
				if GlbCharacter.is_glb_avatar(avatar):
					_glb.toggle_sit()
				else:
					_emotes.toggle_sit()
				get_viewport().set_input_as_handled()
			KEY_R:
				if _is_standing_still():
					if GlbCharacter.is_glb_avatar(avatar):
						_glb.request_photo()
					else:
						_emotes.request_photo()
			KEY_I:
				if _is_standing_still():
					_request_inspect()

	# Camera view toggle (V): third-person / first-person
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("toggle_camera_view"):
		if _cursor_locked and game_input.focused and vr == null and not get_tree().paused:
			set_view_mode(not third_person)

	# Mouse sensitivity preset toggle (H): Normal <-> High, saved to
	# user://preferences.json so it survives restarts and re-exports.
	# Works with the laptop trackpad and an external mouse alike (the
	# preset multiplies the same relative-motion look path).
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		if _cursor_locked and game_input.focused and vr == null and not get_tree().paused:
			var next_preset := "high" if sensitivity_preset == "normal" else "normal"
			var app = get_tree().current_scene
			if app != null and app.has_method("set_sensitivity_preset"):
				app.set_sensitivity_preset(next_preset)
			else:
				# No application (headless test): apply locally only.
				sensitivity_preset = next_preset
				mouse_sensitivity = GameSettings.value("player.camera.sensitivity") * float(SENSITIVITY_PRESETS[next_preset])
			if hud_buttons != null and hud_buttons.has_method("show_toast"):
				hud_buttons.show_toast("Mouse sensitivity: %s (%.1fx)" % [next_preset.capitalize(), float(SENSITIVITY_PRESETS[next_preset])])

	# Navigation target cycle (N, Phase 6): cycles the gold
	# direction arrows through the 13 teleport destinations and
	# toasts the new target. N is free (no other binding).
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_N:
		if _cursor_locked and game_input.focused and vr == null and not get_tree().paused and not _painting_view.viewing and not _video_panel.is_open():
			var arrows := _nearest_arrows()
			if arrows != null and arrows.has_method("cycle_target"):
				var dest_name: String = arrows.cycle_target()
				if hud_buttons != null and hud_buttons.has_method("show_toast"):
					hud_buttons.show_toast("Navigating to: %s" % dest_name)

	# FPS counter toggle (F9): latches the bottom-left readout on/off
	# for the session. It is also on automatically at the 120 FPS limit
	# and via Settings -> Display -> Show FPS counter.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F9:
		if fps_counter != null and fps_counter.has_method("toggle_via_key"):
			fps_counter.toggle_via_key()

func _physics_process(delta: float) -> void:
	if door_prompt != null:
		door_prompt.hide()
		# When Momo is close, her "E Pet dog" prompt wins and the door
		# prompt stays hidden (see interact(): the dog wins E too).
		if vr == null and _cursor_locked and game_input.focused and $UI/HintLabel.is_visible_in_tree() and _near_dog == null and not _painting_view.viewing and not _video_panel.is_open() and not _photo_mode.active:
			var key := "Triangle / Y" if game_input.using_controller() else "E"
			var door := InteriorDoor.target(camera,self)
			if door != null:
				if door.obstructed(): door_prompt.text = "Doorway obstructed"
				elif door.moving: door_prompt.text = "Opening…" if door.target_open else "Closing…"
				else: door_prompt.text = key + (" Close door" if door.target_open else " Open door")
				door_prompt.modulate.a = $UI/HintLabel.modulate.a
				door_prompt.show()
	if vr != null:
		vr.tick(delta)
		return
	if _cursor_locked and not _painting_view.viewing and not _video_panel.is_open() and not _photo_mode.active:
		_apply_look(game_input.look() * game_input.LOOK_RADIANS_PER_SECOND * delta)
	var jump_requested := _controller_jump if game_input.using_controller() else Input.is_action_just_pressed("jump")
	_controller_jump = false
	# While a painting is open the visitor stands still: no walking,
	# jumping or crouching. Gravity still applies so the player stays
	# on the floor. The video panel freezes the same way.
	if _painting_view.viewing or _video_panel.is_open() or _photo_mode.active:
		jump_requested = false
	# Add gravity
	if not is_on_floor():
		velocity.y -= gravity * delta
		
	# Crouch handling
	var wants_crouch := game_input.held("crouch") and not _painting_view.viewing and not _video_panel.is_open() and not _photo_mode.active
	_is_crouching = wants_crouch or (collision_shape.shape.height < STAND_HEIGHT - 0.01 and not can_stand())
	var target_cam_y = CROUCH_CAM_Y if _is_crouching else STAND_CAM_Y
	neck.position.y = lerp(neck.position.y, target_cam_y, minf(delta * 10.0, 1.0))
	
	if collision_shape and collision_shape.shape is CapsuleShape3D:
		var target_height = CROUCH_HEIGHT if _is_crouching else STAND_HEIGHT
		collision_shape.shape.height = lerp(collision_shape.shape.height, target_height, minf(delta * 10.0, 1.0))
		collision_shape.position.y = collision_shape.shape.height * 0.5

	neck.position.y = minf(neck.position.y, collision_shape.shape.height - 0.15)
	# The third-person boom follows the same yaw and pitch as the
	# first-person camera (the arm is a child of the neck, so yaw comes
	# free; only the pitch needs syncing).
	if tpp_arm != null:
		tpp_arm.rotation.x = camera.rotation.x
	# The visible avatar turns with the player's view in first-person and
	# squashes when crouching. In third-person its facing is set from the
	# movement direction below, PUBG-style.
	if avatar != null:
		if not third_person:
			avatar.rotation.y = neck.rotation.y
		var target_avatar_scale_y := 0.62 if _is_crouching else 1.0
		avatar.scale.y = lerpf(avatar.scale.y, target_avatar_scale_y, minf(delta * 10.0, 1.0))
	if game_input.focused and jump_requested and is_on_floor() and not _is_crouching:
		velocity.y = jump_velocity

	# Unlimited sprint
	var wants_sprint = game_input.held("sprint") and not _is_crouching and is_on_floor()
	
	var current_speed = walk_speed
	if _is_crouching:
		current_speed = crouch_speed
	elif wants_sprint:
		current_speed = sprint_speed

	# Movement Input (ignored while a painting is open or a video panel
	# is open).
	var input_dir = Vector2.ZERO if (_painting_view.viewing or _video_panel.is_open() or _photo_mode.active) else game_input.movement()
	var direction = neck.transform.basis * Vector3(input_dir.x, 0, input_dir.y)
	
	if direction != Vector3.ZERO:
		velocity.x = lerp(velocity.x, direction.x * current_speed, delta * 12.0)
		velocity.z = lerp(velocity.z, direction.z * current_speed, delta * 12.0)
	else:
		velocity.x = lerp(velocity.x, 0.0, delta * 14.0)
		velocity.z = lerp(velocity.z, 0.0, delta * 14.0)

	# In third-person the character turns to face the direction it moves,
	# while the camera stays where the mouse put it.
	if avatar != null and third_person and direction.length() > 0.1:
		var target_yaw := atan2(-direction.x, -direction.z)
		_facing_yaw = lerp_angle(_facing_yaw, target_yaw, minf(delta * 10.0, 1.0))
		avatar.rotation.y = _facing_yaw

	_try_stair_step(Vector3(velocity.x,0,velocity.z) * delta)
	move_and_slide()

	# Procedural walk cycle: legs step, arms swing, body bobs — driven by
	# the distance actually travelled, so the feet plant instead of slide.
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var walking := is_on_floor() and planar_speed > 0.3
	_walk_cycle.step(avatar, delta, planar_speed, walking, _is_crouching)
	# Emotes run after the walk cycle and blend poses over it; movement
	# hands the limbs back to the walk cycle. After an inspect ends, the
	# facing yaw is synced so the character does not snap back.
	# GLB avatars have no pivots: their clips and bone-pose emotes are
	# driven by _glb instead (the walk cycle and pivot emotes no-op for
	# them, so they are skipped here).
	if GlbCharacter.is_glb_avatar(avatar):
		# input_dir is already local space (x = strafe right, y = +1
		# back / -1 forward), so the driver can pick the strafe /
		# walk-back clips from it; forward stays walk / run as before.
		_glb.step(avatar, delta, planar_speed, walking, _is_crouching, wants_sprint, is_on_floor(), input_dir)
		if _glb.inspect_finished():
			_facing_yaw = avatar.rotation.y
	else:
		_emotes.step(avatar, delta, walking, _is_crouching)
		if _emotes.inspect_finished():
			_facing_yaw = avatar.rotation.y
	if not _photo_mode.active:
		_update_take_prompt(delta)
		_update_view_prompt(delta)
		_update_dog_prompt(delta)
		_update_tv_prompt(delta)
		_update_collectible_prompt(delta)
		_update_bookshelf_prompt(delta)
		_update_panel_prompt(delta)
	# Painting view: advance the open/close camera tween, or keep the
	# orbit camera on the frame while looking around it.
	_painting_view.step(delta)
	# Photo mode: keep the orbit camera on the player and re-trigger
	# the photo pose (see photo_mode.gd).
	_photo_mode.step(delta)
	# Video panel: close it if its TV's wing unloaded under us.
	_video_panel.step(delta)

	# Head Bob & Footsteps
	_process_head_bob(delta, direction.length() > 0.1 and is_on_floor(), current_speed)
	

func _process_head_bob(delta: float, is_moving: bool, current_speed: float) -> void:
	if is_moving:
		var speed_mult = 1.4 if current_speed == sprint_speed else (0.8 if _is_crouching else 1.0)
		_bob_timer += delta * bob_frequency * speed_mult * math_pi_mult()
		var bob_offset_y = sin(_bob_timer * 2.0) * bob_amplitude * 0.5
		var bob_offset_x = cos(_bob_timer) * bob_amplitude * 0.3
		camera.position.y = bob_offset_y
		camera.position.x = bob_offset_x
		
		# Footstep sound on bottom of bob cycle
		_step_cooldown -= delta
		if sin(_bob_timer * 2.0) < -0.85 and _step_cooldown <= 0.0:
			_play_footstep()
			_step_cooldown = 0.35 / speed_mult
	else:
		_bob_timer = 0.0
		camera.position = camera.position.lerp(Vector3.ZERO, delta * 10.0)

func math_pi_mult() -> float:
	return 3.14159

func _play_footstep() -> void:
	if footstep_audio and footstep_sounds.size() > 0:
		var snd = footstep_sounds[randi() % footstep_sounds.size()]
		footstep_audio.stream = snd
		footstep_audio.pitch_scale = randf_range(0.92, 1.08)
		footstep_audio.volume_db = -8.0 if _is_crouching else (-3.0 if game_input.held("sprint") else -5.0)
		footstep_audio.play()

func can_stand() -> bool:
	_standing_shape.radius = collision_shape.shape.radius
	_standing_shape.height = STAND_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _standing_shape
	query.transform = global_transform
	query.transform.origin += Vector3.UP * (STAND_HEIGHT * 0.5 + 0.015)
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	query.margin = 0.005
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _try_stair_step(motion: Vector3) -> void:
	if not is_on_floor() or velocity.y > 0.0 or motion.length_squared() < 0.000001: return
	var obstruction := KinematicCollision3D.new()
	if not test_move(global_transform, motion, obstruction): return
	var obstacle := obstruction.get_collider() as Node
	if obstacle == null or not obstacle.is_in_group("walkable_stairs"): return
	var raised := global_transform
	if test_move(raised, Vector3.UP * 0.22): return
	raised.origin.y += 0.22
	if test_move(raised, motion): return
	# Probe the tread ahead of the capsule's rounded foot; an edge contact normal
	# is slanted even though the actual tread is horizontal.
	var probe: Vector3 = global_position + motion.normalized() * (collision_shape.shape.radius + 0.06)
	var query := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * 0.22, probe - Vector3.UP * 0.02, collision_mask, [get_rid()])
	var landing := get_world_3d().direct_space_state.intersect_ray(query)
	if landing.is_empty() or not landing.collider.is_in_group("walkable_stairs"): return
	var rise: float = landing.position.y - global_position.y
	if rise > 0.01 and rise <= 0.22: global_position.y += rise + 0.001
