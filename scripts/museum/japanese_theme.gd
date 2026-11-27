extends Node3D
## Whole-museum Japanese theme (Pro, 2026-11-28).
##
## One theme node per wing, installed by gallery_builder.build() after
## the wing geometry is built. Everything is GDScript-built from the
## existing materials (the builder's oak, plus plain StandardMaterials)
## — no external assets, and the wing generator itself is untouched.
## Single enable point: ENABLED below. Set it false and the museum
## builds exactly as before (the builder and manager only call apply()
## when it is true).
##
## What it adds, per wing:
## - Wood floors: warm oak overlays on every public room's floor,
##   cut around the skylight so the daylight pool on the floor stays.
## - Shoji panels: warm paper panels with an oak lattice frame, one
##   per public room, mounted on a wall stretch that is free of photo
##   frames, windows and door arches.
## - Entrance torii: a vermilion gate with dark caps on the main
##   walkway of the Arrival Gallery, just north of the spawn.
## - Paper lanterns: warm glowing lanterns (emissive paper + a real
##   warm light) along the entrance walkway and in the TV Room.
## - Cherry blossom: pink-blossom trees flanking the entrance and one
##   in the garden corner.
## - Bamboo: planters of green segmented stalks along gallery walls
##   and around the garden corner.
## - Koi pond + zen garden: in the Garden Lounge's south-west corner —
##   a stone-rimmed pond with three koi swimming slow circles, raked
##   sand and rocks beside it.
## - Tatami: straw-green mats with dark borders covering the TV Room
##   floor and a mat at the entrance.
## - Warmer light: the manager tints the sun warm when the theme is
##   on (see museum_manager.gd), and the lanterns add warm points.
##
## Nothing here has collision and nothing blocks the player, the dog,
## the doors or the TVs. The koi are the only animated pieces (slow
## circles in _process); everything else is static.

const ENABLED := true
const PUBLIC_ROOMS := [0, 1, 2, 3, 7]
const TV_ROOM_NAME := "TV Room"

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

func _build() -> void:
	_wood_floors()
	_shoji_panels()
	_torii()
	_lanterns()
	_blossom()
	_bamboo()
	_garden_corner()
	_tatami()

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

## Warm oak overlays on the public rooms' floors, cut around each
## room's skylight so the daylight pool stays visible. The TV Room is
## skipped — it is fully tatami instead.
func _wood_floors() -> void:
	var oak: Material = _builder.oak
	for room_id in PUBLIC_ROOMS:
		var room := _room(room_id)
		if room.is_empty():
			continue
		var sky: Rect2 = room.sky
		for rect: Rect2 in room.rects:
			var strips: Array[Rect2] = [rect]
			var overlap := rect.intersection(sky)
			if overlap.has_area():
				strips = [
					Rect2(rect.position, Vector2(overlap.position.x - rect.position.x, rect.size.y)),
					Rect2(Vector2(overlap.end.x, rect.position.y), Vector2(rect.end.x - overlap.end.x, rect.size.y)),
					Rect2(Vector2(overlap.position.x, rect.position.y), Vector2(overlap.size.x, overlap.position.y - rect.position.y)),
					Rect2(Vector2(overlap.position.x, overlap.end.y), Vector2(overlap.size.x, rect.end.y - overlap.end.y)),
				]
			for strip in strips:
				if strip.size.x < 0.1 or strip.size.y < 0.1:
					continue
				_box(self, Vector3(strip.get_center().x, 0.012, strip.get_center().y),
					Vector3(strip.size.x, 0.024, strip.size.y), oak, "japanese_wood_floor")

## One shoji panel per public room, on the longest wall stretch that
## is free of photo frames, windows and door arches.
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

## Warm paper lanterns: emissive paper + a real warm light each.
func _lanterns() -> void:
	var paper := _mat(Color(0.98, 0.9, 0.75), 0.9, Color(1.0, 0.72, 0.4), 1.6)
	var dark := _mat(Color(0.12, 0.1, 0.09), 0.6)
	var spots: Array = [
		[Vector3(0, 2.6, 3), 6.0],
		[Vector3(0, 2.6, 12), 6.0],
	]
	if _tv_room_id >= 0:
		var tv_rect := Rect2()
		for r: Rect2 in _tv_room().rects:
			if r.get_area() > tv_rect.get_area():
				tv_rect = r
		var tcx := tv_rect.get_center().x
		var tcz := tv_rect.get_center().y
		spots.append_array([
			[Vector3(tcx - 2.0, 2.6, tcz - 1.5), 4.5],
			[Vector3(tcx + 2.0, 2.6, tcz + 1.5), 4.5],
		])
	for spot in spots:
		var at: Vector3 = spot[0]
		var ceiling_y: float = spot[1]
		var lantern := Node3D.new()
		lantern.name = "PaperLantern"
		lantern.position = at
		lantern.add_to_group("japanese_lanterns")
		add_child(lantern)
		var cord_len := ceiling_y - (at.y + 0.32)
		if cord_len > 0.05:
			_cyl(lantern, Vector3(0, 0.32 + cord_len * 0.5, 0), 0.012, cord_len, dark)
		var globe := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.3
		sphere.height = 0.66
		globe.mesh = sphere
		globe.material_override = paper
		globe.scale = Vector3(1, 1.1, 1)
		lantern.add_child(globe)
		_cyl(lantern, Vector3(0, 0.33, 0), 0.08, 0.05, dark)
		_cyl(lantern, Vector3(0, -0.33, 0), 0.08, 0.05, dark)
		var light := OmniLight3D.new()
		light.position = Vector3.ZERO
		light.light_color = Color(1.0, 0.72, 0.42)
		light.light_energy = 0.9
		light.omni_range = 6.0
		light.omni_attenuation = 0.8
		lantern.add_child(light)
		lantern.set_meta("paper_material", paper)

## Cherry blossom trees: dark branches, pink petal clusters.
func _blossom() -> void:
	var bark := _mat(Color(0.25, 0.16, 0.12), 0.9)
	var pink := _mat(Color(0.95, 0.7, 0.8), 0.8)
	for at in [Vector3(-4.5, 0, 2), Vector3(4.5, 0, 2), Vector3(-21.5, 0, 38.5)]:
		var tree := Node3D.new()
		tree.name = "CherryBlossom"
		tree.position = at
		tree.add_to_group("japanese_blossom")
		add_child(tree)
		_cyl(tree, Vector3(0, 0.8, 0), 0.09, 1.6, bark)
		var branch_tips: Array[Vector3] = []
		for i in 3:
			var yaw := TAU * float(i) / 3.0 + 0.5
			var dir := Vector3(cos(yaw), 0.9, sin(yaw)).normalized()
			var branch := _cyl(tree, Vector3(0, 1.9, 0) + dir * 0.55, 0.05, 1.2, bark)
			branch.rotation = Vector3(dir.z * 0.7, 0, -dir.x * 0.7)
			branch_tips.append(Vector3(0, 1.9, 0) + dir * 1.1)
		branch_tips.append(Vector3(0, 2.5, 0))
		for tip in branch_tips:
			for j in 3:
				var offset := Vector3(cos(float(j) * 2.1) * 0.22, sin(float(j) * 1.3) * 0.14, sin(float(j) * 2.1) * 0.22)
				var petal := MeshInstance3D.new()
				var sphere := SphereMesh.new()
				sphere.radius = 0.09
				sphere.height = 0.18
				petal.mesh = sphere
				petal.material_override = pink
				petal.scale = Vector3(1, 0.6, 1)
				petal.position = tip + offset
				tree.add_child(petal)

## Bamboo planters: dark wood troughs with green segmented stalks.
func _bamboo() -> void:
	var wood := _mat(Color(0.3, 0.22, 0.14), 0.8)
	var soil := _mat(Color(0.2, 0.15, 0.1), 1.0)
	var green := _mat(Color(0.25, 0.5, 0.25), 0.7)
	var light_green := _mat(Color(0.4, 0.65, 0.35), 0.7)
	for at in [Vector3(-22.5, 0, 38), Vector3(-17.5, 0, 41.5), Vector3(-23, 0, 12)]:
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

## Koi pond + zen garden in the Garden Lounge's south-west corner.
func _garden_corner() -> void:
	var pond_center := Vector3(-21.2, 0, 40.3)
	var stone := _mat(Color(0.6, 0.6, 0.58), 0.9)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.25, 0.5, 0.75, 0.85)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.08
	var pond := Node3D.new()
	pond.name = "KoiPond"
	pond.position = pond_center
	pond.add_to_group("koi_pond")
	add_child(pond)
	_box(pond, Vector3(0, 0.11, -0.95), Vector3(2.8, 0.22, 0.2), stone)
	_box(pond, Vector3(0, 0.11, 0.95), Vector3(2.8, 0.22, 0.2), stone)
	_box(pond, Vector3(-1.3, 0.11, 0), Vector3(0.2, 0.22, 1.7), stone)
	_box(pond, Vector3(1.3, 0.11, 0), Vector3(0.2, 0.22, 1.7), stone)
	_box(pond, Vector3(0, 0.16, 0), Vector3(2.6, 0.06, 1.6), water)
	var koi_colors := [Color(0.95, 0.45, 0.15), Color(0.95, 0.95, 0.9), Color(0.9, 0.25, 0.2)]
	for i in 3:
		var koi := Node3D.new()
		koi.name = "Koi"
		koi.add_to_group("koi_fish")
		pond.add_child(koi)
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
			"rx": 0.9 - float(i) * 0.15,
			"rz": 0.55 - float(i) * 0.08,
			"speed": 0.12 + float(i) * 0.03,
			"phase": float(i) * 2.1,
		})
	# Zen garden: raked sand with rocks, beside the pond.
	var sand_mat := _mat(Color(0.85, 0.8, 0.68), 1.0)
	var sand_dark := _mat(Color(0.78, 0.72, 0.6), 1.0)
	var rock_mat := _mat(Color(0.5, 0.5, 0.48), 0.95)
	var zen := Node3D.new()
	zen.name = "ZenGarden"
	zen.position = Vector3(-18, 0, 40.3)
	zen.add_to_group("japanese_zen")
	add_child(zen)
	_box(zen, Vector3(0, 0.025, 0), Vector3(2.4, 0.05, 1.8), sand_mat)
	for i in 6:
		_box(zen, Vector3(0, 0.055, -0.7 + float(i) * 0.28), Vector3(2.3, 0.008, 0.03), sand_dark)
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

## Tatami: the whole TV Room floor, plus a mat at the entrance.
func _tatami() -> void:
	var straw := _mat(Color(0.55, 0.6, 0.35), 0.95)
	var border := _mat(Color(0.15, 0.14, 0.1), 0.9)
	if _tv_room_id >= 0:
		var tv_rect := Rect2()
		for r: Rect2 in _tv_room().rects:
			if r.get_area() > tv_rect.get_area():
				tv_rect = r
		var field_w := tv_rect.size.x - 0.6
		var field_d := tv_rect.size.y - 0.6
		var field := Node3D.new()
		field.name = "TatamiField"
		field.position = Vector3(tv_rect.get_center().x, 0, tv_rect.get_center().y)
		field.add_to_group("japanese_tatami")
		add_child(field)
		_box(field, Vector3.ZERO, Vector3(field_w, 0.04, field_d), straw)
		for z in [-(field_d / 2 - 0.04), field_d / 2 - 0.04]:
			_box(field, Vector3(0, 0.005, z), Vector3(field_w, 0.045, 0.08), border)
		for x in [-field_w / 3.0, 0, field_w / 3.0]:
			_box(field, Vector3(x, 0.005, 0), Vector3(0.08, 0.045, field_d), border)
	var entrance_mat := Node3D.new()
	entrance_mat.name = "TatamiMat"
	entrance_mat.position = Vector3(0, 0, 3)
	entrance_mat.add_to_group("japanese_tatami")
	add_child(entrance_mat)
	_box(entrance_mat, Vector3.ZERO, Vector3(3.6, 0.04, 1.8), straw)
	_box(entrance_mat, Vector3(0, 0.005, 0), Vector3(0.08, 0.045, 1.8), border)

func _process(delta: float) -> void:
	# Koi swim slow circles in the pond, just under the water.
	for koi in _koi:
		koi.phase += koi.speed * delta
		var node: Node3D = koi.node
		var at := Vector3(cos(koi.phase) * koi.rx, 0.17, sin(koi.phase) * koi.rz)
		node.position = at
		node.rotation.y = -koi.phase
