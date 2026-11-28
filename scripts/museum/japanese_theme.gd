extends Node3D
## Whole-museum Japanese theme (Pro, 2026-11-28; graphics upgrade v5.4).
##
## One theme node per wing, installed by gallery_builder.build() after
## the wing geometry is built. Single enable point `const ENABLED`.
## Set it false and the museum builds exactly as before (the builder
## and manager only call apply() when it is true).
##
## v5.4: real models + real PBR floors/walls (see docs/JAPANESE_GRAPHICS.md).
## LICENCE RULE (2026-11-28, verified against the author's own licence):
## Quaternius published the "Quaternius Asset License v1.0" on
## 2026-08-28 — it permits use in a product but FORBIDS redistributing
## the asset files themselves, which is what committing .glb files to
## the public fork is. Anything downloaded from Quaternius after that
## date must NOT ship in the repo, whatever a mirror page still says
## (Poly Pizza still labels them CC0 — that label is stale). So the
## Quaternius slots use the v5.2 GDScript-built pieces instead (torii,
## shoji, bamboo, koi, lilypads, rocks, benches, counter) and the only
## GLBs here are from clean sources: Kay Lousberg (CC0), Sophie Kim
## (CC-BY), Flopsi (CC-BY), konta johanna (CC-BY), Grönert (CC-BY),
## Poly by Google (CC-BY). The GDScript pieces keep the same spots,
## groups and counts the tests check.
## - Torii: GDScript gate, vermilion pillars, dark caps.
## - Shoji: GDScript panels, warm paper + oak lattice, one per room.
## - Lanterns: Kay hanging lanterns on the entrance walkway, red
##   chochin (Sophie Kim, CC-BY) with emissive paper in the TV Room,
##   both with real warm lights.
## - Cherry blossom: real konta johanna trees (CC-BY).
## - Bamboo: GDScript planters, green segmented stalks.
## - Koi pond: real Poly by Google basin (CC-BY) + GDScript koi
##   swimming slow circles + GDScript lilypads.
## - Zen garden: real sand PBR bed (rake lines stay geometry),
##   GDScript rocks, stone toro lanterns (Flopsi, CC-BY) and post
##   lanterns (Kay, CC0).
## - Reception: code-built oak counter with a table lamp (CreativeTrio,
##   CC0) on top. Bonsai hero (Grönert, CC-BY) in the TV Room corner.
## - Tatami entrance mat with the real tatami PBR texture (the TV Room
##   floor itself is real tatami now — the builder lays it in
##   envelope(), so the old tatami field overlay is gone; the
##   wood-floor overlays are gone too, the gallery floors are real
##   wood now).
##
## Nothing here has collision and nothing blocks the player, the dog,
## the doors or the TVs. The koi are the only animated pieces (slow
## circles in _process); everything else is static.

const ENABLED := true
const PUBLIC_ROOMS := [0, 1, 2, 3, 7]
const TV_ROOM_NAME := "TV Room"

const CHOCHIN_GLB := "res://assets/models/japanese/red-lantern-sophie-kim.glb"
const HANGING_LANTERN_GLB := "res://assets/models/japanese/hanging-lantern-kay-lousberg.glb"
const POST_LANTERN_GLB := "res://assets/models/japanese/post-lantern-stone-kay-lousberg.glb"
const STONE_LAMP_GLB := "res://assets/models/japanese/japanese-stone-lamp-flopsi.glb"
const CHERRY_GLB := "res://assets/models/japanese/cherry-tree-konta-johanna.glb"
const BONSAI_GLB := "res://assets/models/japanese/sakura-bonsai-gronert.glb"
const POND_GLB := "res://assets/models/japanese/pond-poly-google.glb"
const TABLE_LAMP_GLB := "res://assets/models/japanese/lamp-shade-creativetrio.glb"

## Koi swim just under the pond's water. The pond GLB's water level
## is not measurable headless — 0.17 matches the old flat-water level;
## if the fish ride above the water on the playtest, lower KOI_Y.
const KOI_Y := 0.17
const LILYPAD_Y := 0.20

var _plan: RefCounted = null
var _builder: RefCounted = null
var _koi: Array = []
var _tv_room_id := -1

static func apply(wing: Node3D, plan: RefCounted, builder: RefCounted) -> void:
	if not ENABLED:
		return
	var theme := new()
	theme.name = "JapaneseTheme"
	theme.add_to_group("japanese_theme")
	wing.add_child(theme)
	theme._plan = plan
	theme._builder = builder
	theme._tv_room_id = int(plan.tv_room_id)
	theme._build()

static func _mat(color: Color, roughness := 0.85, emission := Color(0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat

static func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material, group := "") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	if not group.is_empty():
		instance.add_to_group(group)
	return instance

static func _cyl(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material, group := "") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	if not group.is_empty():
		instance.add_to_group(group)
	return instance

## Load a pack model, or null (with a warning) if it is missing so a
## bad zip never breaks the whole wing.
static func _load_model(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("JapaneseTheme: model missing: %s" % path)
		return null
	var scene: PackedScene = load(path)
	if scene == null:
		push_warning("JapaneseTheme: model did not load: %s" % path)
		return null
	return scene.instantiate() as Node3D

static func _biggest_mesh(node: Node3D) -> MeshInstance3D:
	var best: MeshInstance3D = null
	var best_size := 0.0
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var s: float = mesh.get_aabb().size.length()
		if s > best_size:
			best_size = s
			best = mesh
	return best

func _build() -> void:
	_shoji_panels()
	_torii()
	_lanterns()
	_blossom()
	_bamboo()
	_garden_corner()
	_tatami()
	_reception()
	_bonsai()
	_clamp_piece_sizes()

## Safety net (Phase 2): no theme piece may ever render giant. Every
## Phase 1 model measures correctly at its coded scale, but a bad
## .import or a re-export surprise on another machine must never fill
## a room with a 10 m model again — clamp any piece whose world size
## exceeds MAX_PIECE_SIZE down to it and warn, instead of trusting
## the authored scale blindly.
const MAX_PIECE_SIZE := 5.0
func _clamp_piece_sizes() -> void:
	for child in get_children():
		if not child is Node3D:
			continue
		var node := child as Node3D
		var box := AABB()
		var first := true
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			# Local-space AABB of this mesh inside the piece node:
			# walk up from the mesh to the piece, accumulating transforms.
			# (Node3D has no get_relative_transform() in Godot 4.7.)
			var t := Transform3D.IDENTITY
			var n: Node = mi
			while n != node and n != null:
				if n is Node3D:
					t = (n as Node3D).transform * t
				n = n.get_parent()
			if n != node:
				continue
			var wa: AABB = t * mi.get_aabb()
			if first:
				box = wa
				first = false
			else:
				box = box.merge(wa)
		if first:
			continue
		var world_size := box.size * node.scale
		var m := maxf(maxf(world_size.x, world_size.y), world_size.z)
		if m > MAX_PIECE_SIZE:
			var f := MAX_PIECE_SIZE / m
			push_warning("JapaneseTheme: clamping oversized piece %s (%.1f m -> %.1f m)" % [node.name, m, MAX_PIECE_SIZE])
			node.scale *= f

func _room(id: int) -> Dictionary:
	for room in _plan.rooms:
		if int(room.id) == id:
			return room
	return {}

func _has_room(id: int) -> bool:
	return not _room(id).is_empty()

func _tv_room() -> Dictionary:
	if _tv_room_id >= 0:
		return _room(_tv_room_id)
	return {}

## Public rooms that get shoji panels: the standard ones plus the
## TV Room when the wing has one.
func _shoji_room_ids() -> Array:
	var ids := PUBLIC_ROOMS.duplicate()
	if _tv_room_id >= 0:
		ids.append(_tv_room_id)
	return ids

## One shoji panel per public room, on the longest wall stretch that
## is free of photo frames, windows and door arches. GDScript-built
## (warm paper + oak lattice) — the Quaternius shoji GLB cannot ship
## in the public repo (see the licence note at the top of this file).
func _shoji_panels() -> void:
	var paper := _mat(Color(0.93, 0.89, 0.78), 0.9, Color(0.45, 0.38, 0.25), 0.35)
	var oak: Material = _builder.oak
	for room_id in _shoji_room_ids():
		var spot := _shoji_spot(room_id)
		if spot.is_empty():
			continue
		var panel := Node3D.new()
		panel.name = "ShojiPanel"
		panel.position = spot.at
		panel.rotation.y = spot.yaw
		panel.add_to_group("japanese_shoji")
		add_child(panel)
		_box(panel, Vector3.ZERO, Vector3(2.4, 2.2, 0.04), paper)
		# Oak lattice: border + 2 verticals + 3 horizontals, proud of
		# the paper on the room side.
		for x in [-1.17, -0.4, 0.4, 1.17]:
			_box(panel, Vector3(x, 0, 0.035), Vector3(0.06, 2.2, 0.03), oak)
		for y in [-1.07, -0.55, 0, 0.55, 1.07]:
			_box(panel, Vector3(0, y, 0.035), Vector3(2.34, 0.06, 0.03), oak)

func _shoji_spot(room_id: int) -> Dictionary:
	var best := {}
	var best_len := 0.0
	for edge in _plan.boundaries:
		if int(edge.room) != room_id:
			continue
		var intervals: Array[Vector2] = [Vector2(edge.start + 0.1, edge.end - 0.1)]
		for opening in _builder.edge_openings(edge, true):
			intervals = _builder.cut_intervals(intervals, opening)
		for slot in _builder.slots:
			if int(slot.room) != room_id:
				continue
			var at: Vector3 = slot.at
			var on_wall := absf(at.x - edge.value) < 0.3 if edge.axis == 0 else absf(at.z - edge.value) < 0.3
			if not on_wall:
				continue
			var along: float = at.z if edge.axis == 0 else at.x
			var half := float(slot.max_width) * 0.5 + 0.34
			intervals = _builder.cut_intervals(intervals, Vector2(along - half, along + half))
		for span in intervals:
			var length := span.y - span.x
			if length < 3.0 or length <= best_len:
				continue
			best_len = length
			var center := (span.x + span.y) * 0.5
			best = {
				"at": _builder.edge_point(edge, center, 1.7) + Vector3(edge.inward) * 0.06,
				"yaw": atan2(edge.inward.x, edge.inward.z),
			}
	return best

## Vermilion torii on the Arrival Gallery's main walkway, just north
## of the spawn — the visitor sees it the moment they arrive.
## GDScript-built (see the licence note at the top of this file).
func _torii() -> void:
	var vermilion := _mat(Color(0.72, 0.14, 0.08), 0.5)
	var dark := _mat(Color(0.12, 0.1, 0.09), 0.6)
	var stone := _mat(Color(0.55, 0.55, 0.52), 0.9)
	var gate := Node3D.new()
	gate.name = "ToriiGate"
	gate.position = Vector3(0, 0, 8)
	gate.add_to_group("japanese_torii")
	add_child(gate)
	for x in [-1.8, 1.8]:
		_box(gate, Vector3(x, 0.075, 0), Vector3(0.5, 0.15, 0.5), stone)
		_cyl(gate, Vector3(x, 1.7, 0), 0.18, 3.2, vermilion)
		_box(gate, Vector3(x, 3.5, 0), Vector3(0.5, 0.1, 0.5), dark)
	_box(gate, Vector3(0, 3.3, 0), Vector3(4.6, 0.28, 0.4), dark)
	_box(gate, Vector3(0, 3.0, 0), Vector3(4.0, 0.22, 0.3), vermilion)
	_box(gate, Vector3(0, 2.55, 0), Vector3(3.9, 0.18, 0.24), vermilion)

## Warm lanterns: metal-and-glass hanging lanterns (Kay Lousberg,
## CC0) on the entrance walkway, red paper chochin (Sophie Kim,
## CC-BY) with glowing paper in the TV Room. Each gets a real warm
## light; the chochin paper is emissive (the test reads the meta).
func _lanterns() -> void:
	var dark := _mat(Color(0.12, 0.1, 0.09), 0.6)
	var glow_paper := _mat(Color(0.95, 0.3, 0.16), 0.9, Color(1.0, 0.38, 0.16), 1.4)
	var spots: Array = [
		{"at": Vector3(0, 3.9, 3), "ceiling": 6.0, "kind": "hanging"},
		{"at": Vector3(0, 3.9, 12), "ceiling": 6.0, "kind": "hanging"},
	]
	if _tv_room_id >= 0:
		var tv_rect := Rect2()
		for r: Rect2 in _tv_room().rects:
			if r.get_area() > tv_rect.get_area():
				tv_rect = r
		var tcx := tv_rect.get_center().x
		var tcz := tv_rect.get_center().y
		spots.append_array([
			{"at": Vector3(tcx - 2.0, 2.6, tcz - 1.5), "ceiling": 4.5, "kind": "chochin"},
			{"at": Vector3(tcx + 2.0, 2.6, tcz + 1.5), "ceiling": 4.5, "kind": "chochin"},
		])
	for spot in spots:
		var at: Vector3 = spot.at
		var ceiling_y: float = spot.ceiling
		var lantern := Node3D.new()
		lantern.name = "PaperLantern"
		lantern.position = at
		lantern.add_to_group("japanese_lanterns")
		add_child(lantern)
		if spot.kind == "hanging":
			var model := _load_model(HANGING_LANTERN_GLB)
			if model == null:
				lantern.queue_free()
				continue
			# The GLB's origin is its top: it hangs 1.31 m below.
			lantern.add_child(model)
			var cord_len := ceiling_y - at.y
			if cord_len > 0.05:
				_cyl(lantern, Vector3(0, cord_len * 0.5, 0), 0.012, cord_len, dark)
			var light := OmniLight3D.new()
			light.position = Vector3(0, -1.0, 0)
			light.light_color = Color(1.0, 0.72, 0.42)
			light.light_energy = 0.9
			light.omni_range = 6.0
			light.omni_attenuation = 0.8
			lantern.add_child(light)
			var glass: Material = null
			var mesh := _biggest_mesh(model)
			if mesh != null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
				glass = mesh.mesh.surface_get_material(0)
			lantern.set_meta("paper_material", glass)
		else:
			var model := _load_model(CHOCHIN_GLB)
			if model == null:
				lantern.queue_free()
				continue
			model.scale = Vector3.ONE * 0.7
			lantern.add_child(model)
			# The big globe is the paper: make it glow.
			var globe := _biggest_mesh(model)
			if globe != null:
				globe.material_override = glow_paper
			var cord_len := ceiling_y - (at.y + 0.26)
			if cord_len > 0.05:
				_cyl(lantern, Vector3(0, 0.26 + cord_len * 0.5, 0), 0.012, cord_len, dark)
			var light := OmniLight3D.new()
			light.position = Vector3.ZERO
			light.light_color = Color(1.0, 0.72, 0.42)
			light.light_energy = 0.9
			light.omni_range = 6.0
			light.omni_attenuation = 0.8
			lantern.add_child(light)
			lantern.set_meta("paper_material", glow_paper)

## Real cherry blossom trees (konta johanna, CC-BY). Centimetre-
## scale as imported: 0.018 gives a ~2.7 m tree at the entrance,
## 0.015 a smaller one in the garden corner.
func _blossom() -> void:
	for spec in [[Vector3(-4.5, 0, 2), 0.018], [Vector3(4.5, 0, 2), 0.018], [Vector3(-21.5, 0, 38.5), 0.015]]:
		var tree := _load_model(CHERRY_GLB)
		if tree == null:
			continue
		tree.name = "CherryBlossom"
		tree.position = spec[0]
		tree.scale = Vector3.ONE * spec[1]
		tree.add_to_group("japanese_blossom")
		add_child(tree)

## Bamboo planters: dark wood troughs with green segmented stalks.
## GDScript-built (see the licence note at the top of this file).
## The mid planter sits at (-16.0, 41.0), not (-17.5, 41.5), so it
## clears the zen garden.
func _bamboo() -> void:
	var wood := _mat(Color(0.3, 0.22, 0.14), 0.8)
	var soil := _mat(Color(0.2, 0.15, 0.1), 1.0)
	var green := _mat(Color(0.25, 0.5, 0.25), 0.7)
	var light_green := _mat(Color(0.4, 0.65, 0.35), 0.7)
	for at in [Vector3(-22.5, 0, 38), Vector3(-16.0, 0, 41.0), Vector3(-23, 0, 12)]:
		var planter := Node3D.new()
		planter.name = "BambooPlanter"
		planter.position = at
		planter.add_to_group("japanese_bamboo")
		add_child(planter)
		_box(planter, Vector3(0, 0.175, 0), Vector3(1.4, 0.35, 0.45), wood)
		_box(planter, Vector3(0, 0.36, 0), Vector3(1.3, 0.05, 0.35), soil)
		for i in 5:
			var x := -0.5 + float(i) * 0.25
			var height := 1.5 + float((i * 37) % 4) * 0.2
			var tilt := deg_to_rad(float((i * 53) % 7) - 3.0)
			var stalk := _cyl(planter, Vector3(x, 0.38 + height * 0.5, 0), 0.035, height, green)
			stalk.rotation.z = tilt
			_cyl(planter, Vector3(x + sin(tilt) * height * 0.5, 0.38 + height * 0.5, 0), 0.042, 0.04, light_green)

## Koi pond + zen garden in the Garden Lounge's south-west corner:
## real pond basin (Poly by Google, CC-BY), GDScript koi swimming
## slow circles, GDScript lilypads, real sand bed with rake lines,
## GDScript rocks, stone toro lanterns (Flopsi, CC-BY) and post
## lanterns (Kay, CC0).
func _garden_corner() -> void:
	var pond_center := Vector3(-21.2, 0, 40.3)
	var pond := _load_model(POND_GLB)
	if pond != null:
		pond.name = "KoiPond"
		# The basin's base sits 0.10 below its origin.
		pond.position = pond_center + Vector3(0, 0.10, 0)
		pond.add_to_group("koi_pond")
		add_child(pond)
	# Three koi, GDScript-built, slow circles in the pond.
	var koi_colors := [Color(0.95, 0.45, 0.15), Color(0.95, 0.95, 0.9), Color(0.9, 0.25, 0.2)]
	for i in 3:
		var koi := Node3D.new()
		koi.name = "Koi"
		koi.add_to_group("koi_fish")
		add_child(koi)
		var body := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.14
		sphere.height = 0.28
		body.mesh = sphere
		body.material_override = _mat(koi_colors[i], 0.6)
		body.scale = Vector3(1.0, 0.65, 2.0)
		koi.add_child(body)
		_box(koi, Vector3(0, 0, -0.3), Vector3(0.1, 0.02, 0.18), _mat(koi_colors[i], 0.6))
		_koi.append({
			"node": koi,
			"center": pond_center,
			"rx": 0.9 - float(i) * 0.15,
			"rz": 0.55 - float(i) * 0.08,
			"speed": 0.12 + float(i) * 0.03,
			"phase": float(i) * 2.1,
		})
	# Two lilypads, GDScript-built flat discs on the water.
	var lily := _mat(Color(0.25, 0.5, 0.2), 0.7)
	for pad_at in [Vector3(-21.9, LILYPAD_Y, 40.9), Vector3(-20.4, LILYPAD_Y, 39.7)]:
		var pad := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.18
		disc.bottom_radius = 0.18
		disc.height = 0.02
		pad.mesh = disc
		pad.material_override = lily
		pad.position = pad_at
		pad.name = "Lilypad"
		add_child(pad)
	# Zen garden: real sand bed, rake lines, GDScript rocks.
	var zen := Node3D.new()
	zen.name = "ZenGarden"
	zen.position = Vector3(-18, 0, 40.3)
	zen.add_to_group("japanese_zen")
	add_child(zen)
	_box(zen, Vector3(0, 0.025, 0), Vector3(2.4, 0.05, 1.8), _builder.sand_bed)
	var sand_dark := _mat(Color(0.78, 0.72, 0.6), 1.0)
	for i in 6:
		_box(zen, Vector3(0, 0.055, -0.7 + float(i) * 0.28), Vector3(2.3, 0.008, 0.03), sand_dark)
	var rock_mat := _mat(Color(0.5, 0.5, 0.48), 0.95)
	for rock_at in [Vector3(-0.6, 0.1, -0.3), Vector3(0.5, 0.14, 0.4), Vector3(0.1, 0.08, 0.1)]:
		var rock := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.22
		sphere.height = 0.44
		rock.mesh = sphere
		rock.material_override = rock_mat
		rock.scale = Vector3(1.2, 0.55, 0.9)
		rock.position = rock_at
		zen.add_child(rock)
	# Stone toro lanterns (Flopsi, CC-BY): the origin sits 2/3 up
	# the lamp, so the node rides 1.10 m up at scale 0.5.
	for lamp_at in [Vector3(-20.5, 0, 38.8), Vector3(-19.8, 0, 41.3)]:
		var lamp := _load_model(STONE_LAMP_GLB)
		if lamp == null:
			continue
		lamp.name = "StoneLamp"
		lamp.position = lamp_at + Vector3(0, 1.10, 0)
		lamp.scale = Vector3.ONE * 0.5
		lamp.add_to_group("japanese_stone_lamps")
		add_child(lamp)
	# Post lanterns (Kay Lousberg, CC0) on the garden path, arms
	# reaching toward the pond, each with a warm light at the head.
	for post_at in [Vector3(-22.8, 0, 37.5), Vector3(-18.2, 0, 38.2)]:
		var post := _load_model(POST_LANTERN_GLB)
		if post == null:
			continue
		post.name = "PostLantern"
		post.position = post_at
		post.scale = Vector3.ONE * 0.5
		post.rotation.y = atan2(pond_center.x - post_at.x, pond_center.z - post_at.z)
		post.add_to_group("japanese_lanterns")
		add_child(post)
		var light := OmniLight3D.new()
		light.position = Vector3(0, 1.35, 0.35)
		light.light_color = Color(1.0, 0.72, 0.42)
		light.light_energy = 0.7
		light.omni_range = 4.0
		light.omni_attenuation = 0.8
		post.add_child(light)

## Tatami entrance mat with the real tatami PBR texture (the TV
## Room floor itself is real tatami now, laid by the builder).
func _tatami() -> void:
	var entrance_mat := Node3D.new()
	entrance_mat.name = "TatamiMat"
	entrance_mat.position = Vector3(0, 0, 3)
	entrance_mat.add_to_group("japanese_tatami")
	add_child(entrance_mat)
	_box(entrance_mat, Vector3.ZERO, Vector3(3.6, 0.04, 1.8), _builder.tatami_floor)

## Reception counter against the west wall of the Arrival Gallery,
## facing east into the room. Code-built oak + dark wood (the
## Quaternius counter GLB cannot ship in the public repo — see the
## licence note at the top of this file). A small shaded table lamp
## (CreativeTrio, CC0) stands on top at one end.
func _reception() -> void:
	var oak: Material = _builder.oak
	var dark := _mat(Color(0.16, 0.12, 0.09), 0.7)
	var gold := _mat(Color(0.85, 0.65, 0.25), 0.4, Color(0.4, 0.3, 0.1), 0.4)
	var counter := Node3D.new()
	counter.name = "ReceptionCounter"
	counter.position = Vector3(-5.0, 0, 16.0)
	counter.rotation.y = PI / 2
	counter.add_to_group("japanese_reception")
	add_child(counter)
	_box(counter, Vector3(0, 0.525, 0), Vector3(2.2, 1.05, 0.9), dark)
	_box(counter, Vector3(0, 1.09, 0), Vector3(2.4, 0.08, 1.0), oak)
	_box(counter, Vector3(0, 0.95, 0.46), Vector3(2.2, 0.03, 0.02), gold)
	var lamp := _load_model(TABLE_LAMP_GLB)
	if lamp != null:
		lamp.name = "CounterLamp"
		lamp.position = Vector3(-0.8, 1.13, 0)
		lamp.scale = Vector3.ONE * 1.35
		counter.add_child(lamp)

## Hero sakura bonsai (Gronert, CC-BY, 75k tris — one instance
## only) in the TV Room's north-east corner, clear of the screens.
## The pot hangs 0.78 below the origin, so the node rides that high.
func _bonsai() -> void:
	if _tv_room_id < 0:
		return
	var bonsai := _load_model(BONSAI_GLB)
	if bonsai == null:
		return
	bonsai.name = "SakuraBonsai"
	bonsai.position = Vector3(14.2, 0.78, 0.9)
	bonsai.add_to_group("japanese_bonsai")
	add_child(bonsai)

func _process(delta: float) -> void:
	# Koi swim slow circles in the pond, just under the water.
	# GDScript fish: the long axis is Z, so rotation.y = -phase
	# keeps the body tangent to the circle, head leading.
	for koi in _koi:
		koi.phase += koi.speed * delta
		var node: Node3D = koi.node
		node.position = (koi.center as Vector3) + Vector3(cos(koi.phase) * koi.rx, KOI_Y, sin(koi.phase) * koi.rz)
		node.rotation.y = -koi.phase
