extends Node3D
## A wall-mounted television that actually plays.
##
## Each TV is a 3D screen (frame + 16:9 screen) mounted on a real museum
## wall by gallery_builder.gd. It has one configured video source:
##
## - If a video file is configured AND present, it plays through Godot's
##   VideoStreamPlayer, auto-playing and looping. Godot 4 only plays
##   Ogg Theora (.ogv) video — an .mp4 cannot play, so a non-.ogv path
##   falls back to the slideshow with a warning.
## - Otherwise it runs a slow slideshow of the photos hanging in the
##   same wing, with a small title card naming each photo. The fallback
##   is deliberate: the screen is never black.
##
## The screen is a SubViewport (640x360) shown through a ViewportTexture
## on the screen quad, so the same display path serves both modes. In
## slideshow mode the viewport only re-renders when the slide changes;
## in video mode it renders every frame.
##
## Different TVs have different configs (title / room / video path), so
## two TVs can play two different videos. Use set_video() to change a
## TV's source at runtime; it returns false and keeps the slideshow
## when the file is missing or is not a playable video.

const SCREEN_SIZE := Vector2(1.6, 0.9)
const FRAME_SIZE := Vector3(1.78, 1.08, 0.07)
const SCREEN_Z := 0.095
## Real flat-screen bezel (Alex Safayan, CC-BY): 4.06 x 2.39 m as
## imported, off-centre (AABB centre -0.43, +0.37), screen on +Z.
## At 0.44 the bezel is 1.79 x 1.05 m and its front face sits at
## z +0.088, just behind the screen quad at SCREEN_Z. If the GLB is
## ever missing, the old box frame is built instead.
const TV_GLB_PATH := "res://assets/models/japanese/flat-screen-tv-alex-safayan.glb"
const TV_GLB_SCALE := 0.44
const TV_GLB_OFFSET := Vector3(0.19, -0.16, 0)
const VIEWPORT_SIZE := Vector2i(640, 360)
const SLIDE_SECONDS := 5.0

var title := "Museum TV"
var room_name := ""
var video_path := ""

var _mode_video := false
var _video_player: VideoStreamPlayer = null
var _viewport: SubViewport = null
var _slide_rect: TextureRect = null
var _slide_label: Label = null
var _card_label: Label = null
var _screen_mat: StandardMaterial3D = null
var _slides: Array = []
var _slide_index := 0
var _slide_timer := 0.0
var _slideshow_paused := false
var _volume_db := -1.94

func is_video_mode() -> bool:
	return _mode_video

## True while the TV is actually showing moving content: a playing
## video, or a running slideshow (title card included).
func is_playing() -> bool:
	if _mode_video:
		return _video_player != null and _video_player.is_playing() and not _video_player.paused
	return not _slideshow_paused

func slide_count() -> int:
	return _slides.size()

func slideshow_index() -> int:
	return _slide_index

func current_source_name() -> String:
	if _mode_video:
		return video_path.get_file()
	if _slides.is_empty():
		return "Slideshow (no photos yet)"
	var slide: Dictionary = _slides[_slide_index]
	return "Slideshow: " + str(slide.get("title", "Untitled"))

func volume_linear() -> float:
	return db_to_linear(_volume_db)

func set_volume_linear(value: float) -> void:
	var v := clampf(value, 0.0, 1.0)
	_volume_db = -80.0 if v <= 0.001 else linear_to_db(v)
	if _video_player != null:
		_video_player.volume_db = _volume_db

func play() -> void:
	if _mode_video:
		if _video_player != null:
			_video_player.paused = false
			if not _video_player.is_playing():
				_video_player.play()
	else:
		_slideshow_paused = false

func pause() -> void:
	if _mode_video:
		if _video_player != null:
			_video_player.paused = true
	else:
		_slideshow_paused = true

func restart() -> void:
	if _mode_video:
		if _video_player != null:
			_video_player.paused = false
			_video_player.stop()
			_video_player.play()
	else:
		_slide_index = 0
		_slide_timer = 0.0
		_show_slide(0)

## Change this TV's video source. Returns true when the file exists
## and plays as a video; anything else keeps the slideshow.
func set_video(path: String) -> bool:
	video_path = path
	if path.is_empty():
		_set_mode_slideshow()
		return false
	if not path.ends_with(".ogv"):
		push_warning("MuseumTV '%s': only .ogv video plays in Godot 4 — '%s' will use the photo slideshow instead." % [title, path])
		_set_mode_slideshow()
		return false
	if not ResourceLoader.exists(path):
		push_warning("MuseumTV '%s': video file not found: %s — using the photo slideshow." % [tv_title(), path])
		_set_mode_slideshow()
		return false
	var stream: VideoStream = load(path) as VideoStream
	if stream == null:
		push_warning("MuseumTV '%s': '%s' did not load as a video — using the photo slideshow." % [tv_title(), path])
		_set_mode_slideshow()
		return false
	if _video_player == null:
		return false
	_video_player.stream = stream
	_video_player.loop = true
	_video_player.volume_db = _volume_db
	_set_mode_video()
	_video_player.play()
	return true

func tv_title() -> String:
	return title

## Called by the gallery builder before the TV is added to the wing.
## `at` is the wall point (y = screen centre), `yaw` faces into the room.
func setup(tv_title: String, tv_room: String, path: String, at: Vector3, yaw: float) -> void:
	title = tv_title
	room_name = tv_room
	video_path = path
	position = at
	rotation.y = yaw
	add_to_group("museum_tvs")

func _ready() -> void:
	name = "MuseumTV_" + title.replace(" ", "_")
	_build_frame()
	_build_viewport()
	if not video_path.is_empty():
		set_video(video_path)
	else:
		_set_mode_slideshow()
		_show_slide(0)

func _build_frame() -> void:
	var glb: PackedScene = load(TV_GLB_PATH) if ResourceLoader.exists(TV_GLB_PATH) else null
	if glb != null:
		var frame := glb.instantiate() as Node3D
		frame.name = "Frame"
		frame.scale = Vector3.ONE * TV_GLB_SCALE
		frame.position = TV_GLB_OFFSET
		add_child(frame)
	else:
		var frame_mat := StandardMaterial3D.new()
		frame_mat.albedo_color = Color(0.08, 0.08, 0.09)
		frame_mat.roughness = 0.4
		frame_mat.metallic = 0.2
		var frame := MeshInstance3D.new()
		frame.name = "Frame"
		var frame_box := BoxMesh.new()
		frame_box.size = FRAME_SIZE
		frame.mesh = frame_box
		frame.material_override = frame_mat
		add_child(frame)
	_screen_mat = StandardMaterial3D.new()
	_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_screen_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var screen := MeshInstance3D.new()
	screen.name = "Screen"
	var quad := QuadMesh.new()
	quad.size = SCREEN_SIZE
	screen.mesh = quad
	screen.position.z = SCREEN_Z
	screen.material_override = _screen_mat
	add_child(screen)

func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "ScreenViewport"
	_viewport.size = VIEWPORT_SIZE
	_viewport.transparent_bg = false
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	var root := Control.new()
	root.name = "ScreenRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport.add_child(root)
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Color(0.05, 0.05, 0.07)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	_slide_rect = TextureRect.new()
	_slide_rect.name = "SlidePhoto"
	_slide_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slide_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_slide_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(_slide_rect)
	_slide_label = Label.new()
	_slide_label.name = "SlideTitle"
	_slide_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_slide_label.offset_top = -34
	_slide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slide_label.add_theme_font_size_override("font_size", 18)
	_slide_label.add_theme_color_override("font_color", Color.WHITE)
	_slide_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_slide_label.add_theme_constant_override("shadow_offset_x", 1)
	_slide_label.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(_slide_label)
	_card_label = Label.new()
	_card_label.name = "TitleCard"
	_card_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_label.add_theme_font_size_override("font_size", 26)
	_card_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	root.add_child(_card_label)
	_video_player = VideoStreamPlayer.new()
	_video_player.name = "VideoPlayer"
	_video_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video_player.expand = true
	_video_player.visible = false
	_video_player.volume_db = _volume_db
	root.add_child(_video_player)
	_screen_mat.albedo_texture = _viewport.get_texture()

func _set_mode_video() -> void:
	_mode_video = true
	_slide_rect.visible = false
	_slide_label.visible = false
	_card_label.visible = false
	_video_player.visible = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _set_mode_slideshow() -> void:
	_mode_video = false
	if _video_player != null:
		_video_player.stop()
		_video_player.visible = false
	_slide_rect.visible = true
	_slide_label.visible = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(delta: float) -> void:
	if _mode_video:
		return
	if _slideshow_paused:
		return
	_slide_timer += delta
	if _slide_timer >= SLIDE_SECONDS:
		_slide_timer = 0.0
		_show_slide(_slide_index + 1)

## Photos hanging in this same wing, with their textures already
## decoded. Collected lazily at every slide change, so photos that
## finish loading after the TV is built appear on their own.
func _collect_slides() -> Array:
	var slides: Array = []
	var wing := get_parent()
	if wing == null:
		return slides
	for child in wing.get_children():
		if not child.is_in_group("photo_frames"):
			continue
		if not child.has_meta("photo_entry"):
			continue
		var print_node := child.get_node_or_null("Print")
		if print_node == null:
			continue
		var mat: Material = print_node.material_override
		if mat == null:
			continue
		var tex: Texture2D = mat.albedo_texture
		if tex == null:
			continue
		var entry: Dictionary = child.get_meta("photo_entry", {})
		slides.append({"texture": tex, "title": str(entry.get("title", "Untitled"))})
	return slides

func _show_slide(next_index: int) -> void:
	_slides = _collect_slides()
	if _slides.is_empty():
		_slide_rect.texture = null
		_slide_rect.visible = false
		_slide_label.visible = false
		_card_label.text = "%s\n%s" % [title, room_name]
		_card_label.visible = true
		_slide_index = 0
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	_slide_index = posmod(next_index, _slides.size())
	var slide: Dictionary = _slides[_slide_index]
	_slide_rect.texture = slide.get("texture")
	_slide_rect.visible = true
	_slide_label.text = "%s  ·  %s" % [str(slide.get("title", "Untitled")), room_name]
	_slide_label.visible = true
	_card_label.visible = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
