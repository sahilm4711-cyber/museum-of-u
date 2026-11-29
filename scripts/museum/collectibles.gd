extends Node3D
## Phase 6 — Collectibles (master-prompt §7.6, §15; two-profile design
## in docs/ETERNAL_SAKURA_ASSESSMENT.md §14).
##
## 10 pickable items, GDScript-built primitives only, no new models:
##  - the 3 Ancient Secret Library pedestal artifacts (golden vase,
##    crystal shard, ancient scroll) + the Hidden Nook chest contents
##    (rare Hidden Nook Treasure) become pickable with E — the Phase 5
##    pedestal/chest display meshes stay as decoration; the pickable
##    piece is a small glowing marker floating just above each one,
##    which vanishes on pickup;
##  - 6 more spread across the museum: a Sakura Token by the atrium
##    pond, one item in EACH of the five realms (Ancient Japan,
##    Living Art, Enchanted Traditions, Enchanted Garden, Celestial).
##    The other annex rooms (tunnel / mirror / underwater / festival /
##    mountain) hold no collectible in this run — 10 is the target and
##    the five realms + atrium + library already cover the spread.
##
## Pickup: E near a marker (player.gd scans the "collectibles" group,
## proximity + facing + line of sight, same pattern as _scan_dog /
## _scan_near_tv). E-priority in player.interact(): painting open >
## video open > dog > frame > TV > COLLECTIBLE > door, so a
## collectible never shadows the dog, a frame, or a TV, and never
## opens a door by accident.
##
## Persistence (save HOOK only — the full save system is Phase 8):
## collected ids + discovered rooms go to
## user://profiles/profile_1/progress.json, written on every pickup /
## discovery and loaded at startup, so a collected item stays
## collected after restart. The file is structured for the two-profile
## design (profile_1 now; profile_2 + switching come in Phase 8).
## A missing or corrupt file starts empty and never crashes.
##
## Single spawn hook: Collectibles.install(wing, plan), called by
## gallery_builder.build() after the special rooms install. Single
## enable point: ENABLED below. Installed once per wing (like the
## realms and special rooms); an id already collected in one wing
## stays collected in every wing, because install() hides markers
## whose id is in the loaded progress.

const ENABLED := true

const PROFILE_DIR := "user://profiles/profile_1"
const PROGRESS_PATH := "user://profiles/profile_1/progress.json"
const PROGRESS_VERSION := 1

## id, display name, kind (inventory groups by kind), room (discovered
## on pickup), wing-local position, hover height of the marker.
## Realm spots are the room centres from the plan (the realms' own
## furniture clusters sit offset from the centre, so the centre floor
## is open); the garden/celestial spots are their fixed realm centres.
const DEFINITIONS: Array = [
	{"id": "sakura_token_atrium", "name": "Sakura Token", "kind": "sakura_token",
		"room": "Heart of Sakura", "pos": Vector3(-10.5, 0, 33), "hover": 1.0},
	{"id": "ancient_scroll_japan", "name": "Ancient Scroll", "kind": "ancient_scroll",
		"room": "Realm of Ancient Japan", "room_id": 0, "pos": Vector3.ZERO, "hover": 1.0},
	{"id": "museum_seal_art", "name": "Museum Seal", "kind": "museum_seal",
		"room": "Realm of Living Art", "room_id": 1, "pos": Vector3.ZERO, "hover": 1.0},
	{"id": "decorative_artifact_traditions", "name": "Decorative Artifact", "kind": "decorative_artifact",
		"room": "Realm of Enchanted Traditions", "room_id": 3, "pos": Vector3.ZERO, "hover": 1.0},
	{"id": "sakura_token_garden", "name": "Sakura Token", "kind": "sakura_token",
		"room": "Enchanted Garden", "pos": Vector3(-22, 0, 39), "hover": 1.0},
	{"id": "celestial_crystal", "name": "Celestial Crystal", "kind": "celestial_crystal",
		"room": "Celestial Fantasy Realm", "pos": Vector3(8, 0, -14), "hover": 1.0},
	{"id": "golden_vase", "name": "Golden Vase", "kind": "golden_vase",
		"room": "Ancient Secret Library", "pos": Vector3(11, 0, -38), "hover": 1.85},
	{"id": "crystal_shard", "name": "Crystal Shard", "kind": "crystal_shard",
		"room": "Ancient Secret Library", "pos": Vector3(13, 0, -40), "hover": 1.85},
	{"id": "ancient_scroll_library", "name": "Ancient Scroll", "kind": "ancient_scroll",
		"room": "Ancient Secret Library", "pos": Vector3(15, 0, -38), "hover": 1.85},
	{"id": "hidden_nook_treasure", "name": "Hidden Nook Treasure", "kind": "hidden_treasure",
		"room": "Ancient Secret Library", "rare": true,
		"pos": Vector3(13, 0, -47.2), "hover": 1.0},
]

const KIND_LABELS := {
	"sakura_token": "Sakura Token",
	"ancient_scroll": "Ancient Scroll",
	"museum_seal": "Museum Seal",
	"decorative_artifact": "Decorative Artifact",
	"golden_vase": "Golden Vase",
	"crystal_shard": "Crystal Shard",
	"celestial_crystal": "Celestial Crystal",
	"hidden_treasure": "Hidden Nook Treasure (rare)",
}

static var _progress: Dictionary = {}
static var _progress_loaded := false

var _markers: Array[Node3D] = []
var _bob_t := 0.0

static func install(wing: Node3D, plan: RefCounted) -> void:
	if not ENABLED:
		return
	var root := new()
	root.name = "Collectibles"
	root.add_to_group("collectibles_root")
	wing.add_child(root)
	root._build(plan)

func _build(plan: RefCounted) -> void:
	var progress := load_progress()
	var collected: Array = progress.get("collected", [])
	for def in DEFINITIONS:
		var at: Vector3 = def["pos"]
		if def.has("room_id") and plan != null:
			at = _room_centre(plan, int(def["room_id"]))
		var marker := _build_marker(def, at)
		add_child(marker)
		_markers.append(marker)
		if String(def["id"]) in collected:
			marker.hide()
			marker.set_meta("collected", true)
		else:
			marker.set_meta("collected", false)

static func _room_centre(plan: RefCounted, room_id: int) -> Vector3:
	var centre := Vector3.ZERO
	var count := 0
	for rect: Rect2 in plan.rooms[room_id].rects:
		centre += Vector3(rect.get_center().x, 0, rect.get_center().y)
		count += 1
	if count > 0:
		centre /= count
	return centre

func _process(delta: float) -> void:
	# Gentle bob + slow spin so markers read as pickable, not scenery.
	_bob_t += delta
	for m in _markers:
		if m == null or not is_instance_valid(m) or not m.visible:
			continue
		var base_y: float = m.get_meta("base_y", 1.0)
		m.position.y = base_y + sin(_bob_t * 1.6 + float(m.get_meta("phase", 0.0))) * 0.08
		m.rotation.y += delta * 0.6

static func _mat(color: Color, roughness := 0.4, emission := Color(0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

func _build_marker(def: Dictionary, at: Vector3) -> Node3D:
	var marker := Node3D.new()
	marker.name = "Collectible_" + String(def["id"])
	marker.add_to_group("collectibles")
	marker.position = at + Vector3(0, float(def["hover"]), 0)
	marker.set_meta("base_y", float(def["hover"]))
	marker.set_meta("phase", randf() * TAU)
	marker.set_meta("collectible_id", String(def["id"]))
	marker.set_meta("collectible_name", String(def["name"]))
	marker.set_meta("collectible_kind", String(def["kind"]))
	marker.set_meta("collectible_room", String(def["room"]))
	marker.set_meta("collectible_rare", bool(def.get("rare", false)))
	var gold := _mat(Color("d4af37"), 0.35, Color("ffdf80"), 0.7)
	var crystal := _mat(Color("7fe3f0"), 0.15, Color("4fd8e8"), 0.9)
	var paper := _mat(Color("efe6d4"), 0.9)
	var red := _mat(Color("8a2f24"), 0.7)
	match String(def["kind"]):
		"sakura_token":
			# Gold coin, standing upright.
			var coin := _cyl(marker, Vector3.ZERO, 0.11, 0.03, gold, 20)
			coin.rotation.x = PI * 0.5
			var pink := _mat(Color("f4a7c3"), 0.3, Color("ff9ec7"), 0.5)
			_sphere(marker, Vector3(0, 0.14, 0), 0.04, pink)
		"ancient_scroll":
			var roll := _cyl(marker, Vector3.ZERO, 0.06, 0.5, paper, 10)
			roll.rotation.z = PI * 0.5
			var band := _cyl(marker, Vector3.ZERO, 0.065, 0.08, gold, 10)
			band.rotation.z = PI * 0.5
		"museum_seal":
			_box(marker, Vector3(0, 0, 0), Vector3(0.18, 0.18, 0.18), gold)
			_box(marker, Vector3(0, 0.12, 0), Vector3(0.12, 0.06, 0.12), red)
		"decorative_artifact", "golden_vase":
			_cyl(marker, Vector3(0, -0.05, 0), 0.11, 0.3, gold, 12)
			_cyl(marker, Vector3(0, 0.14, 0), 0.06, 0.1, gold, 12)
		"crystal_shard", "celestial_crystal":
			var shard := _cyl(marker, Vector3.ZERO, 0.09, 0.45, crystal, 6)
			shard.rotation.z = 0.15
		"hidden_treasure":
			_box(marker, Vector3(0, -0.02, 0), Vector3(0.34, 0.2, 0.22), gold)
			_box(marker, Vector3(0, 0.1, 0), Vector3(0.34, 0.07, 0.22), red)
	return marker

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

func _cyl(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material, sides := 16) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = sides
	instance.mesh = cyl
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

func _sphere(parent: Node3D, at: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 12
	sph.rings = 6
	instance.mesh = sph
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

## --- Progress (user://profiles/profile_1/progress.json) ---

static func load_progress() -> Dictionary:
	if _progress_loaded:
		return _progress.duplicate(true)
	_progress = {"version": PROGRESS_VERSION, "collected": [], "discovered_rooms": []}
	_progress_loaded = true
	if not FileAccess.file_exists(PROGRESS_PATH):
		return _progress.duplicate(true)
	var file := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
	if file == null:
		push_warning("Collectibles: cannot read " + PROGRESS_PATH + "; starting empty.")
		return _progress.duplicate(true)
	var text := file.get_as_text()
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("Collectibles: corrupt progress file, starting empty: " + PROGRESS_PATH)
		return _progress.duplicate(true)
	if int(parsed.get("version", 0)) != PROGRESS_VERSION:
		push_warning("Collectibles: unknown progress version, starting empty: " + PROGRESS_PATH)
		return _progress.duplicate(true)
	var collected: Array = []
	for id in parsed.get("collected", []):
		collected.append(String(id))
	var rooms: Array = []
	for room in parsed.get("discovered_rooms", []):
		rooms.append(String(room))
	_progress = {"version": PROGRESS_VERSION, "collected": collected, "discovered_rooms": rooms}
	return _progress.duplicate(true)

static func save_progress(data: Dictionary) -> bool:
	# In-memory state updates first, so the live game never desyncs
	# from a failed disk write; the bool reports the disk result.
	_progress = data.duplicate(true)
	_progress_loaded = true
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROFILE_DIR))
	if err != OK:
		push_warning("Collectibles: cannot create profile dir (error %d)." % err)
		return false
	var file := FileAccess.open(PROGRESS_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Collectibles: cannot write " + PROGRESS_PATH)
		return false
	file.store_string(JSON.stringify(data))
	return true

static func reset_progress_cache() -> void:
	_progress = {}
	_progress_loaded = false

static func is_collected(id: String) -> bool:
	return String(id) in load_progress().get("collected", [])

static func collected_ids() -> Array:
	var out: Array = []
	for id in load_progress().get("collected", []):
		out.append(String(id))
	return out

static func discovered_rooms() -> Array:
	var out: Array = []
	for room in load_progress().get("discovered_rooms", []):
		out.append(String(room))
	return out

static func definition_for(id: String) -> Dictionary:
	for def in DEFINITIONS:
		if String(def["id"]) == id:
			return def
	return {}

## Record a pickup: hide the marker in every loaded wing, persist.
## Returns false when the id is unknown or already collected. The
## in-memory collection always succeeds; a failed disk write only
## warns (the pickup must not be eaten by a disk hiccup — the next
## pickup/discovery retries the write).
static func collect(id: String) -> bool:
	var def := definition_for(id)
	if def.is_empty() or is_collected(id):
		return false
	var progress := load_progress()
	(progress["collected"] as Array).append(id)
	var room := String(def["room"])
	if room != "" and room not in (progress["discovered_rooms"] as Array):
		(progress["discovered_rooms"] as Array).append(room)
	if not save_progress(progress):
		push_warning("Collectibles: pickup recorded in memory but NOT saved to disk: " + id)
	return true

## Record a room as discovered without a pickup (Phase 8 / Worker A
## secret rooms can call this when the player enters one).
static func discover_room(room: String) -> bool:
	if room.strip_edges().is_empty():
		return false
	var progress := load_progress()
	if room in (progress["discovered_rooms"] as Array):
		return true
	(progress["discovered_rooms"] as Array).append(room)
	return save_progress(progress)

## Inventory rows, grouped by kind: [{"label": "Sakura Token",
## "have": 1, "total": 2, "rare": false}, ...] in DEFINITIONS order.
static func inventory_rows() -> Array:
	var rows: Array = []
	var seen := {}
	for def in DEFINITIONS:
		var kind := String(def["kind"])
		if kind in seen:
			continue
		seen[kind] = true
		var total := 0
		var have := 0
		for d in DEFINITIONS:
			if String(d["kind"]) == kind:
				total += 1
				if is_collected(String(d["id"])):
					have += 1
		rows.append({"label": String(KIND_LABELS.get(kind, kind)), "have": have,
			"total": total, "rare": bool(def.get("rare", false))})
	return rows

static func total_count() -> int:
	return DEFINITIONS.size()

static func collected_count() -> int:
	return collected_ids().size()
