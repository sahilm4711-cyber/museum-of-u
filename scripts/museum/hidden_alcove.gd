extends Node3D
## Phase 6 — second secret room (master-prompt §7.7): the Shoji
## Alcove in the Realm of Living Art (Sculpture Hall).
##
## A freestanding shoji-screen nook (2.4 x 2.4 m) on the open
## hall floor, centre (-16.2, 0, 10.5) — clear of every
## sculpture station (nearest plinths end 0.5 m+ away) and of the
## living painting / medallion / signs, all of which sit at
## x -23.9..-20.5. It is built entirely inside the existing hall
## (no wing-shell change, no new room in the plan): three solid
## shoji walls + a low ceiling slab, one special exhibit inside
## (a jade crystal on a stone pedestal), and a sliding shoji
## panel in the east wall that opens the 1.2 m doorway. E near
## the panel slides it (same pattern as the library bookshelf in
## special_rooms.gd: its own _input, proximity + tween guard).
## The tell is subtle: the sliding panel carries a faint gold
## trim + pull, the other panels are plain wood-and-paper — so
## the nook is findable by exploring but not obvious.
## On first opening it registers itself on the teleport map as
## "Shoji Alcove" (master-prompt §7.4: discovered secret rooms
## appear on the map). Single spawn hook:
## HiddenAlcove.install(wing, plan), called by
## gallery_builder.build() after the special rooms. Single
## enable point: ENABLED below. GDScript only, no new models,
## no networking.

const ENABLED := true

const TeleportMap = preload("res://scripts/museum/teleport_map.gd")

## Alcove footprint (wing-local, metres).
const CENTRE := Vector3(-16.2, 0, 10.5)
const HALF := 1.2
const WALL_H := 2.4
const WALL_T := 0.12
## Doorway in the east wall (z 9.9..11.1, 1.2 m wide).
const DOOR_Z0 := 9.9
const DOOR_Z1 := 11.1
## Sliding panel: 1.4 m wide (z), closed centre z 10.5, open
## slides 1.5 m south along the east wall face.
const PANEL_SLIDE := 1.5
const PANEL_TWEEN_TIME := 1.2
const PANEL_INTERACT_RANGE := 3.0

var _panel: Node3D = null
var _panel_open := false
var _panel_moving := false
var _panel_tween: Tween = null
var _player: Node3D = null
var _discovered := false

static func install(wing: Node3D, _plan: RefCounted) -> void:
	if not ENABLED:
		return
	var alcove := new()
	alcove.name = "HiddenAlcove"
	alcove.add_to_group("hidden_alcove")
	wing.add_child(alcove)
	alcove._build()

static func _mat(color: Color, roughness := 0.85, emission := Color(0, 0, 0), emission_energy := 0.0, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material, group := "") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	if group != "":
		instance.add_to_group(group)
	return instance

func _solid(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var instance := _box(parent, at, size, mat)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	instance.add_child(body)
	return instance

func _sign(parent: Node3D, at: Vector3, text: String, color: Color, text_scale := 0.45) -> void:
	var wood := _mat(Color("5a3d22"), 0.85)
	_box(parent, at, Vector3(0.08, 0.5 * text_scale, 2.2 * text_scale), wood)
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.004 * text_scale
	label.modulate = color
	label.outline_size = 12
	label.outline_modulate = Color(0, 0, 0, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = at + Vector3(0.07, 0, 0)
	parent.add_child(label)

## One shoji wall: a paper panel (solid, carries the collision)
## + wood frame strips proud of its faces.
func _shoji_wall(at: Vector3, size: Vector3, along_x: bool) -> void:
	var wood := _mat(Color("5a3d22"), 0.85)
	var paper := _mat(Color("efe6d4"), 0.9)
	_solid(self, at, size, paper)
	var w: float = size.x if along_x else size.z
	var t: float = size.z if along_x else size.x
	for end in [-1.0, 1.0]:
		if along_x:
			_box(self, at + Vector3(end * (w * 0.5 - 0.04), 0, 0), Vector3(0.08, size.y, t + 0.04), wood)
		else:
			_box(self, at + Vector3(0, 0, end * (w * 0.5 - 0.04)), Vector3(t + 0.04, size.y, 0.08), wood)
	for y in [0.06, WALL_H - 0.06, WALL_H * 0.5]:
		var rail_y: float = y - WALL_H * 0.5
		if along_x:
			_box(self, at + Vector3(0, rail_y, 0), Vector3(w, 0.08, t + 0.04), wood)
		else:
			_box(self, at + Vector3(0, rail_y, 0), Vector3(t + 0.04, 0.08, w), wood)

func _build() -> void:
	var x0 := CENTRE.x - HALF
	var x1 := CENTRE.x + HALF
	var z0 := CENTRE.z - HALF
	var z1 := CENTRE.z + HALF
	# West wall (x0), north wall (z0), south wall (z1): solid shoji.
	_shoji_wall(Vector3(x0, WALL_H * 0.5, CENTRE.z), Vector3(WALL_T, WALL_H, HALF * 2), false)
	_shoji_wall(Vector3(CENTRE.x, WALL_H * 0.5, z0), Vector3(HALF * 2, WALL_H, WALL_T), true)
	_shoji_wall(Vector3(CENTRE.x, WALL_H * 0.5, z1), Vector3(HALF * 2, WALL_H, WALL_T), true)
	# East wall (x1): two segments leaving the 1.2 m doorway.
	_shoji_wall(Vector3(x1, WALL_H * 0.5, (z0 + DOOR_Z0) * 0.5), Vector3(WALL_T, WALL_H, DOOR_Z0 - z0), false)
	_shoji_wall(Vector3(x1, WALL_H * 0.5, (DOOR_Z1 + z1) * 0.5), Vector3(WALL_T, WALL_H, z1 - DOOR_Z1), false)
	# Low ceiling slab (the nook reads enclosed, and nobody can
	# see in from above the 2.4 m walls).
	_solid(self, Vector3(CENTRE.x, WALL_H + 0.1, CENTRE.z), Vector3(HALF * 2, 0.2, HALF * 2), _mat(Color("3a2f22"), 0.9))
	# The one special exhibit: a jade crystal on a stone pedestal
	# against the west wall, lit warm from above. Display only.
	var stone := _mat(Color("8a8580"), 0.9)
	var jade := _mat(Color("2e8b6a"), 0.4, Color("7fe0b0"), 0.9)
	_solid(self, Vector3(x0 + 0.45, 0.4, CENTRE.z), Vector3(0.5, 0.8, 0.5), stone)
	var shard := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.14
	cyl.height = 0.7
	cyl.radial_segments = 6
	shard.mesh = cyl
	shard.material_override = jade
	shard.position = Vector3(x0 + 0.45, 1.15, CENTRE.z)
	shard.rotation.z = 0.12
	add_child(shard)
	var light := OmniLight3D.new()
	light.position = Vector3(CENTRE.x, 2.1, CENTRE.z)
	light.light_color = Color("ffe8c0")
	light.light_energy = 0.7
	light.omni_range = 4.0
	add_child(light)
	_sign(self, Vector3(x0 + 0.1, 1.9, CENTRE.z), "The Poet's Nook", Color("f4d58d"))
	_sliding_panel()

# The sliding shoji panel: paper + wood frame on the east wall's
# outer face, with the subtle tell — a faint gold trim + pull,
# where every other panel is plain wood-and-paper. Closed it
# covers the doorway; open it slides 1.5 m south.
func _sliding_panel() -> void:
	var panel := Node3D.new()
	panel.name = "SlidingShojiPanel"
	panel.position = Vector3(CENTRE.x + HALF + WALL_T * 0.5 + 0.04, 0, CENTRE.z)
	panel.add_to_group("secret_shoji_panel")
	add_child(panel)
	_panel = panel
	var wood := _mat(Color("5a3d22"), 0.85)
	var paper := _mat(Color("efe6d4"), 0.9)
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.5)
	# Paper leaf (thin in x) + wood frame.
	_box(panel, Vector3(0, 1.1, 0), Vector3(0.06, 2.2, 1.4), paper)
	for end in [-0.65, 0.65]:
		_box(panel, Vector3(0, 1.1, end), Vector3(0.1, 2.2, 0.08), wood)
	for y in [0.06, 2.14, 1.1]:
		_box(panel, Vector3(0, y, 0), Vector3(0.1, 0.08, 1.4), wood)
	# The tell: a faint gold trim around the leaf + a gold pull.
	for end in [-0.68, 0.68]:
		_box(panel, Vector3(0.05, 1.1, end), Vector3(0.02, 2.0, 0.03), gold)
	_box(panel, Vector3(0.05, 2.08, 0), Vector3(0.02, 0.03, 1.36), gold)
	_box(panel, Vector3(0.05, 0.12, 0), Vector3(0.02, 0.03, 1.36), gold)
	_box(panel, Vector3(0.07, 1.1, -0.55), Vector3(0.04, 0.3, 0.04), gold)
	# The collider rides with the panel (AnimatableBody3D so the
	# moving hull stays valid while the tween runs).
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, 2.2, 1.4)
	shape.shape = box
	shape.position = Vector3(0, 1.1, 0)
	body.add_child(shape)
	panel.add_child(body)

func is_panel_open() -> bool:
	return _panel_open

## Phase 6 — the fixed interaction point for the prompt + E
## range: the doorway (the panel slides away from it when open,
## so measuring to the moving panel would strand the prompt).
## Panel centre x -14.81, east face ≈ -14.76 (gold pull -14.72);
## the aim sits 0.16 m in FRONT of the face (x -14.60), so the
## LOS ray ends before the panel instead of hitting it.
func panel_aim_point() -> Vector3:
	if _panel == null:
		return Vector3(-14.60, 1.2, CENTRE.z)
	return (_panel.get_parent() as Node3D).to_global(Vector3(-14.60, 1.2, CENTRE.z))

func panel_closed_z() -> float:
	return CENTRE.z

func panel_open_z() -> float:
	return CENTRE.z + PANEL_SLIDE

func set_panel_open(open: bool, instant := false) -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	_panel_open = open
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	_panel_moving = not instant
	if instant:
		_panel.position.z = panel_open_z() if open else panel_closed_z()
		_panel_moving = false
	else:
		_panel_tween = create_tween()
		_panel_tween.tween_property(_panel, "position:z", panel_open_z() if open else panel_closed_z(), PANEL_TWEEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_panel_tween.tween_callback(func() -> void: _panel_moving = false)
	if open and not _discovered:
		_discovered = true
		TeleportMap.register_discovered_secret("Shoji Alcove", Vector3(CENTRE.x, 0.04, CENTRE.z))

func toggle_panel() -> void:
	set_panel_open(not _panel_open)

func _input(event: InputEvent) -> void:
	# E near the panel slides it (the player script also sees
	# the same KEY_E press, but finds no door/frame/TV/dog at the
	# panel — the alcove stands clear of every photo frame — so
	# it no-ops). Proximity + a closed tween guard only.
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo or key_event.physical_keycode != KEY_E:
		return
	if _panel == null or not is_instance_valid(_panel) or _panel_moving:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	if _player.global_position.distance_to(panel_aim_point()) > PANEL_INTERACT_RANGE:
		return
	toggle_panel()
