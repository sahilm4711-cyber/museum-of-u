extends CanvasLayer
## In-game teleport map, opened with M.
##
## Draws the real room layout of a wing from GalleryPlan (never a hardcoded
## layout) as clickable room buttons, and teleports the player to the room
## the player clicks. The game pauses while the map is open. Any wing can be
## browsed with the Prev / Next buttons, including wings that are not loaded
## yet: the plan is generated from the same seed, and the museum loads the
## wing's geometry before the player is moved there.
const Plan = preload("res://scripts/museum/gallery_plan.gd")

const MAP_SIZE := Vector2(880, 540)

var _player: Node3D
var _manager: Node
var _open := false
var _wing := 0
var _seed := 1930
var _annexes := false
var _bounds := Rect2()

var _title: Label
var _wing_label: Label
var _prev_button: Button
var _next_button: Button
var _map_area: Control
var _you_marker: ColorRect
var _you_label: Label
var _special_label: Label
var _special_grid: GridContainer

## Phase 6 — discovered secret rooms (§7.4): registered by the
## secret systems the first time a secret is opened, and shown in
## the gold grid below the map only after discovery (wing 0 only —
## the secrets live there). Session-persistent by design: a secret
## found stays found until the game restarts.
static var discovered_secrets: Array = []

static func register_discovered_secret(secret_name: String, target: Vector3) -> void:
	for s in discovered_secrets:
		if str(s["name"]) == secret_name:
			return
	discovered_secrets.append({"name": secret_name, "target": target})

static func reset_discovered_secrets() -> void:
	discovered_secrets.clear()

static func discovered_secret_names() -> Array[String]:
	var names: Array[String] = []
	for s in discovered_secrets:
		names.append(str(s["name"]))
	return names

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 200
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.09, 0.08, 0.98)
	style.set_border_width_all(2)
	style.border_color = Color("e7bb67")
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	layout.add_child(_title)
	var wing_row := HBoxContainer.new()
	wing_row.add_theme_constant_override("separation", 12)
	layout.add_child(wing_row)
	_prev_button = Button.new()
	_prev_button.text = "< Previous wing"
	_prev_button.pressed.connect(func() -> void: _show_wing(_wing - 1))
	wing_row.add_child(_prev_button)
	_wing_label = Label.new()
	_wing_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wing_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wing_row.add_child(_wing_label)
	_next_button = Button.new()
	_next_button.text = "Next wing >"
	_next_button.pressed.connect(func() -> void: _show_wing(_wing + 1))
	wing_row.add_child(_next_button)
	_map_area = Control.new()
	_map_area.custom_minimum_size = MAP_SIZE
	_map_area.clip_contents = true
	layout.add_child(_map_area)
	_you_marker = ColorRect.new()
	_you_marker.color = Color("e7bb67")
	_you_marker.size = Vector2(12, 12)
	_you_marker.visible = false
	_map_area.add_child(_you_marker)
	_you_label = Label.new()
	_you_label.text = "YOU"
	_you_label.add_theme_color_override("font_color", Color("e7bb67"))
	_you_label.add_theme_font_size_override("font_size", 13)
	_you_label.visible = false
	_map_area.add_child(_you_label)
	# Special destinations live BELOW the map in their own grid, not
	# on the map (see _rebuild): the container lays them out with
	# fixed gaps, so they can never overlap each other, a room
	# rectangle, or the YOU marker.
	_special_label = Label.new()
	_special_label.text = "Special destinations"
	_special_label.add_theme_font_size_override("font_size", 16)
	_special_label.add_theme_color_override("font_color", Color("e7bb67"))
	layout.add_child(_special_label)
	_special_grid = GridContainer.new()
	_special_grid.columns = 5
	_special_grid.add_theme_constant_override("h_separation", 8)
	_special_grid.add_theme_constant_override("v_separation", 8)
	layout.add_child(_special_grid)
	var hint := Label.new()
	hint.text = "Click a room to teleport there. M or Esc closes the map."
	hint.add_theme_color_override("font_color", Color("aaa08c"))
	layout.add_child(hint)
	var close_button := Button.new()
	close_button.text = "Close map"
	close_button.pressed.connect(close_map)
	layout.add_child(close_button)

func is_open() -> bool:
	return _open

func open_map(player: Node3D) -> void:
	if _open:
		return
	_player = player
	_manager = player.get_parent().get_node_or_null("ChunkManager")
	if _manager == null:
		return
	_seed = GameSettings.active_seed()
	_annexes = bool(GameSettings.value("layout.museum_annexes"))
	_wing = _manager.world_to_chunk_coords(player.global_position).y
	_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player._cursor_locked = false
	_rebuild()

func close_map() -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = false
	if is_instance_valid(_player):
		_player._cursor_locked = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("open_map") or event.is_action_pressed("ui_cancel"):
			close_map()
			get_viewport().set_input_as_handled()

func _show_wing(wing: int) -> void:
	_wing = maxi(0, wing)
	_rebuild()

func _plan_for(wing: int) -> RefCounted:
	var loaded: Dictionary = _manager.active_chunks_snapshot()
	for coord in loaded:
		if coord.y == wing:
			return (loaded[coord] as Node3D).get_meta("plan")
	return Plan.new().create(wing, _seed, _annexes)

func _wing_origin_z(wing: int) -> float:
	return (wing - _manager.origin_wing) * Plan.STRIDE + (Plan.STRIDE if wing % 2 == 1 else 0.0)

func _global_rect(wing: int, rect: Rect2) -> Rect2:
	var origin_z := _wing_origin_z(wing)
	if wing % 2 == 1:
		return Rect2(-rect.end.x, origin_z - rect.end.y, rect.size.x, rect.size.y)
	return Rect2(rect.position.x, origin_z + rect.position.y, rect.size.x, rect.size.y)

## Local (x, z) point -> global, mirroring odd wings like _global_rect.
func _global_point(wing: int, point: Vector2) -> Vector2:
	var origin_z := _wing_origin_z(wing)
	if wing % 2 == 1:
		return Vector2(-point.x, origin_z - point.y)
	return Vector2(point.x, origin_z + point.y)

func _to_screen(point: Vector2) -> Vector2:
	return Vector2(
		(point.x - _bounds.position.x) / _bounds.size.x * MAP_SIZE.x,
		(point.y - _bounds.position.y) / _bounds.size.y * MAP_SIZE.y)

## One gold button in the special-destinations grid below the
## map. Grid-managed size: the container spaces the buttons, so
## no two of them (and no room rectangle) can ever collide.
## `target_local` is wing-local; it is converted to world coords
## for this wing exactly like the 13 fixed destinations.
func _add_special_button(button_name: String, target_local: Vector3) -> void:
	var special := Button.new()
	special.text = button_name
	special.clip_text = true
	special.add_theme_font_size_override("font_size", 13)
	special.custom_minimum_size = Vector2(160, 32)
	special.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var snormal := StyleBoxFlat.new()
	snormal.bg_color = Color(0.35, 0.27, 0.12)
	snormal.set_border_width_all(1)
	snormal.border_color = Color("e7bb67")
	special.add_theme_stylebox_override("normal", snormal)
	var shover := snormal.duplicate() as StyleBoxFlat
	shover.bg_color = Color(0.45, 0.35, 0.18)
	special.add_theme_stylebox_override("hover", shover)
	# _teleport_to takes a world position; the gate target is on the
	# platform (y 0.34) and the atrium target is on the floor.
	var gtarget: Vector3 = target_local
	if _wing % 2 == 1:
		gtarget = Vector3(-gtarget.x, gtarget.y, _wing_origin_z(_wing) - gtarget.z)
	else:
		gtarget = Vector3(gtarget.x, gtarget.y, _wing_origin_z(_wing) + gtarget.z)
	special.pressed.connect(_teleport_to.bind(gtarget))
	_special_grid.add_child(special)

func _rebuild() -> void:
	for child in _map_area.get_children():
		if child != _you_marker and child != _you_label:
			child.queue_free()
	for child in _special_grid.get_children():
		child.queue_free()
	_title.text = "Museum map — Wing %d" % _wing
	_wing_label.text = "Wing %d of an endless museum" % _wing
	_prev_button.disabled = _wing <= 0
	var plan := _plan_for(_wing)
	_bounds = Rect2()
	var first := true
	var room_rects: Array = []
	for room in plan.rooms:
		for rect in room.rects:
			var global_rect := _global_rect(_wing, rect)
			room_rects.append({"room": room, "rect": global_rect})
			_bounds = global_rect if first else _bounds.merge(global_rect)
			first = false
	_bounds = _bounds.grow(3.0)
	# Phase 2 — the Eternal Gate sits 8 m south of the front door, outside
	# the plan rooms; grow the bounds so its map button stays on-screen.
	var gate_global := _global_point(_wing, Vector2(0, -8))
	_bounds = _bounds.merge(Rect2(gate_global - Vector2(4, 4), Vector2(8, 8)))
	# Phase 5 — the special-rooms annex (walkway + six rooms, local
	# x -24..24, z -72..0); grow the bounds so the new buttons stay
	# on-panel. Converted through _global_point so odd (mirrored)
	# wings land on the right side, like the gate merge above.
	var annex_a := _global_point(_wing, Vector2(-24, -72))
	var annex_b := _global_point(_wing, Vector2(24, 0))
	var annex_lo := Vector2(minf(annex_a.x, annex_b.x), minf(annex_a.y, annex_b.y))
	var annex_hi := Vector2(maxf(annex_a.x, annex_b.x), maxf(annex_a.y, annex_b.y))
	_bounds = _bounds.merge(Rect2(annex_lo, annex_hi - annex_lo))
	var current_room := -1
	if is_instance_valid(_player) and _manager.world_to_chunk_coords(_player.global_position).y == _wing:
		var wing_node: Node3D = _manager.active_chunks_snapshot().get(Vector2i(0, _wing))
		if wing_node != null:
			current_room = plan.room_id_at(wing_node.to_local(_player.global_position))
	for entry in room_rects:
		var room: Dictionary = entry.room
		var rect: Rect2 = entry.rect
		var top_left := _to_screen(rect.position)
		var bottom_right := _to_screen(rect.end)
		var button := Button.new()
		button.text = str(room.name)
		button.clip_text = true
		button.add_theme_font_size_override("font_size", 13)
		button.position = top_left
		button.size = bottom_right - top_left
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.17, 0.23, 0.22) if int(room.id) != current_room else Color(0.35, 0.27, 0.12)
		normal.set_border_width_all(1)
		normal.border_color = Color("e7bb67") if int(room.id) == current_room else Color(0.45, 0.42, 0.35)
		button.add_theme_stylebox_override("normal", normal)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.24, 0.35, 0.33)
		button.add_theme_stylebox_override("hover", hover)
		# rect is already in world metres (x, z); teleport to its centre.
		var center := Vector3(rect.get_center().x, 0.04, rect.get_center().y)
		button.pressed.connect(_teleport_to.bind(center))
		_map_area.add_child(button)
	# Phase 2 — named destinations that are not plan rooms: the Eternal
	# Gate (on its platform, under the grand torii) and the Heart of
	# Sakura (clear floor just north of the atrium pond, not in the
	# water). Gold border marks them as special destinations.
	# Phase 3 — the five themed floors (realms): one gold button each,
	# teleporting to a clear viewing spot in front of that realm.
	# Layout (2026-11-28 reflow): the gold buttons used to sit ON the
	# map, each a fixed 120x28 px box centred on its world point —
	# but the world points are metres apart while the map runs at
	# 13.3 px/m across and 4.6 px/m down, so Eternal Gate overlapped
	# Celestial Realm, Ancient Japan / Traditions / Heart of Sakura /
	# Living Art / Enchanted Garden sat on top of room rectangles,
	# and the YOU marker ended up under Eternal Gate (24 overlaps
	# at wing 0). They now live in the dedicated grid BELOW the map
	# area, laid out by the container, so they can never cover a
	# room rectangle, each other, or the YOU marker. Destinations
	# and teleport targets are unchanged.
	for dest in [
		{"name": "Eternal Gate", "at": Vector2(0, -8), "target": Vector3(0, 0.34, -8)},
		{"name": "Heart of Sakura", "at": Vector2(-13, 28.5), "target": Vector3(-13, 0.04, 28.5)},
		{"name": "Ancient Japan", "at": Vector2(2.5, 12), "target": Vector3(2.5, 0.04, 12)},
		{"name": "Living Art", "at": Vector2(-19, 6), "target": Vector3(-19, 0.04, 6)},
		{"name": "Traditions", "at": Vector2(5, 33), "target": Vector3(5, 0.04, 33)},
		{"name": "Enchanted Garden", "at": Vector2(-20, 36), "target": Vector3(-20, 0.04, 36)},
		{"name": "Celestial Realm", "at": Vector2(8, -10), "target": Vector3(8, 0.04, -10)},
		# Phase 5 — the six special environments (south annex off the
		# Eternal Gate): clear-floor targets at y 0.04, gold buttons
		# like the other special destinations.
		{"name": "Sakura Tunnel", "at": Vector2(0, -22), "target": Vector3(0, 0.04, -22)},
		{"name": "Mirror Room", "at": Vector2(-13, -38), "target": Vector3(-13, 0.04, -38)},
		{"name": "Underwater", "at": Vector2(-13, -52), "target": Vector3(-13, 0.04, -52)},
		{"name": "Secret Library", "at": Vector2(13, -38), "target": Vector3(13, 0.04, -38)},
		{"name": "Festival Realm", "at": Vector2(13, -52), "target": Vector3(13, 0.04, -52)},
		{"name": "Mountain View", "at": Vector2(0, -64), "target": Vector3(0, 0.04, -64)},
	]:
		_add_special_button(str(dest.name), dest.target)
	# Phase 6 — discovered secret rooms: gold buttons in the same
	# grid, so they can never overlap anything either. Wing 0 only.
	if _wing == 0:
		for secret in discovered_secrets:
			_add_special_button(str(secret["name"]), secret["target"])
	_map_area.move_child(_you_marker, _map_area.get_child_count() - 1)
	_map_area.move_child(_you_label, _map_area.get_child_count() - 1)
	if is_instance_valid(_player) and _manager.world_to_chunk_coords(_player.global_position).y == _wing:
		var at := _to_screen(Vector2(_player.global_position.x, _player.global_position.z))
		_you_marker.position = at - Vector2(6, 6)
		_you_label.position = at + Vector2(10, -8)
		_you_marker.visible = true
		_you_label.visible = true
	else:
		_you_marker.visible = false
		_you_label.visible = false

func _teleport_to(target: Vector3) -> void:
	close_map()
	if _manager != null:
		_manager.teleport_player_to(target)
