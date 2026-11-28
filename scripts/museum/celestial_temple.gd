extends Node3D
## Celestial Temple pavilion (Phase 2, Eternal Sakura Realm §4.1).
##
## A small code-built Japanese temple pavilion standing east of the
## Eternal Gate pathway — the "celestial temple" of the entry grounds.
## Built entirely from GDScript primitives, using two techniques ported
## from the sources Pro sent:
## - golden-temple (Leonxlnx/golden-temple, MIT): the roof rise profile
##   P(d) = s0*d + (s1-s0)*D*(d/D)^(k+1)/(k+1) — gentle at the eave,
##   steeper toward the ridge — and the sori warp (upturned eave corners).
##   The roof is laid in stepped tile courses that follow the profile,
##   with small upturned corner pieces at the four eave corners.
## - building_tools (ranjian0/building_tools, MIT): the whole pavilion is
##   parameter-driven (footprint, pillar height, roof depth/rise) instead
##   of hand-placed meshes — walls/pillars -> altar -> roof, in that order.
## Golden-hour warmth (golden-temple's sun colour RGB 1.0, 0.70, 0.43) is
## used as a LOCAL warm light inside the pavilion, not as a global sun
## change — the museum sun stays as Phase 1 tuned it.
##
## The pavilion sits clear of the walkway, the water channels, the hero
## tree and the teleport landing point. No collision on the platform or
## pillars (it stands outside the walking route); the player walks to it
## on a short stone path from the main pathway.
##
## Single spawn hook: CelestialTemple.install(wing, plan), called by
## gallery_builder.build(). Single enable point: ENABLED below.

const ENABLED := true

## Pavilion centre — east of the gate path, clear of the hero tree.
const TEMPLE_POS := Vector3(8, 0, -14)
## Parameter-driven footprint (building_tools style).
const FOOT_W := 4.6
const FOOT_D := 3.6
const PILLAR_H := 2.2
const EAVE_Y := 2.6
## Roof profile parameters (golden-temple makeProfile): slope s0 at the
## eave increasing to s1 at the ridge over depth D, power k.
const ROOF_D := 1.6
const ROOF_S0 := 0.35
const ROOF_S1 := 1.3
const ROOF_K := 1.5
const ROOF_COURSES := 6
## Sori warp: how much the eave corners lift and flare out.
const SORI_LIFT := 0.22
const SORI_FLARE := 0.3

static func install(wing: Node3D, _plan: RefCounted) -> void:
	if not ENABLED:
		return
	var temple := new()
	temple.name = "CelestialTemple"
	temple.add_to_group("celestial_temple")
	wing.add_child(temple)
	temple._build()

static func _mat(color: Color, roughness := 0.85, emission := Color(0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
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

## Roof rise profile, ported from golden-temple hall-roof.js makeProfile:
## P(d) is the roof height above the eave at depth d from the eave.
static func _roof_p(d: float) -> float:
	var t := clampf(d / ROOF_D, 0.0, 1.0)
	return ROOF_S0 * d + (ROOF_S1 - ROOF_S0) * ROOF_D * pow(t, ROOF_K + 1.0) / (ROOF_K + 1.0)

func _build() -> void:
	_platform()
	_pillars_and_altar()
	_roof()
	_golden_light()
	_path()

func _platform() -> void:
	var stone := _mat(Color("8a8580"), 0.9)
	var stone_dark := _mat(Color("6e6963"), 0.9)
	# Low stone platform (visual only — outside the walking route).
	_box(self, TEMPLE_POS + Vector3(0, 0.1, 0), Vector3(FOOT_W + 0.6, 0.2, FOOT_D + 0.6), stone)
	_box(self, TEMPLE_POS + Vector3(0, 0.22, 0), Vector3(FOOT_W + 0.2, 0.06, FOOT_D + 0.2), stone_dark)
	# Two steps on the west face (toward the main path).
	_box(self, TEMPLE_POS + Vector3(-(FOOT_W * 0.5 + 0.55), 0.05, 0), Vector3(0.5, 0.1, 1.6), stone_dark)
	_box(self, TEMPLE_POS + Vector3(-(FOOT_W * 0.5 + 0.3), 0.15, 0), Vector3(0.5, 0.1, 1.6), stone)

func _pillars_and_altar() -> void:
	var vermilion := _mat(Color("c0392b"), 0.7)
	var gold := _mat(Color("d4af37"), 0.35, Color("ffdf80"), 0.6)
	var wood_dark := _mat(Color("5d4226"), 0.85)
	var base := TEMPLE_POS + Vector3(0, 0.25, 0)
	# Four vermilion pillars with gold bases and caps.
	for x in [-1.6, 1.6]:
		for z in [-1.2, 1.2]:
			_cyl(self, base + Vector3(x, PILLAR_H * 0.5, z), 0.18, PILLAR_H, vermilion, 12)
			_box(self, base + Vector3(x, 0.08, z), Vector3(0.5, 0.16, 0.5), gold)
			_cyl(self, base + Vector3(x, PILLAR_H + 0.06, z), 0.24, 0.12, gold, 12)
	# Cross beams under the roof.
	_box(self, base + Vector3(0, PILLAR_H + 0.15, -1.2), Vector3(3.9, 0.18, 0.22), wood_dark)
	_box(self, base + Vector3(0, PILLAR_H + 0.15, 1.2), Vector3(3.9, 0.18, 0.22), wood_dark)
	_box(self, base + Vector3(-1.6, PILLAR_H + 0.15, 0), Vector3(0.22, 0.18, 2.9), wood_dark)
	_box(self, base + Vector3(1.6, PILLAR_H + 0.15, 0), Vector3(0.22, 0.18, 2.9), wood_dark)
	# Small altar with a gold finial inside.
	var altar := _mat(Color("3a2f28"), 0.8)
	_box(self, base + Vector3(0, 0.5, 0), Vector3(1.4, 1.0, 0.8), altar)
	_box(self, base + Vector3(0, 1.05, 0), Vector3(1.6, 0.1, 1.0), gold)
	_cyl(self, base + Vector3(0, 1.45, 0), 0.09, 0.6, gold, 8)
	_sphere_finial(self, base + Vector3(0, 1.85, 0), 0.14, gold)

func _sphere_finial(parent: Node3D, at: Vector3, radius: float, mat: Material) -> MeshInstance3D:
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

func _roof() -> void:
	var tile := _mat(Color("2a3247"), 0.6)
	var tile_dark := _mat(Color("1d2436"), 0.6)
	var gold := _mat(Color("d4af37"), 0.35, Color("ffdf80"), 0.6)
	var ridge_y := EAVE_Y + _roof_p(ROOF_D)
	# Two slopes (front +Z, back -Z), each laid in stepped tile courses
	# that follow the profile — the courses read as roof tiles.
	var signs: Array[float] = [1.0, -1.0]
	for sign in signs:
		for i in ROOF_COURSES:
			var d0 := float(i) * ROOF_D / float(ROOF_COURSES)
			var d1 := float(i + 1) * ROOF_D / float(ROOF_COURSES)
			var y0 := EAVE_Y + _roof_p(d0)
			var y1 := EAVE_Y + _roof_p(d1)
			var run := d1 - d0
			var rise := y1 - y0
			var course_len := sqrt(run * run + rise * rise) + 0.08
			var zc := sign * (FOOT_D * 0.5 - (d0 + d1) * 0.5)
			var yc := (y0 + y1) * 0.5
			var course := _box(self, TEMPLE_POS + Vector3(0, yc, zc), Vector3(FOOT_W + 0.4, 0.07, course_len), tile if i % 2 == 0 else tile_dark, "temple_roof")
			# Positive X-rotation tilts +Z down; the front slope's +Z
			# end (the eave) is the low end, the back slope mirrors it.
			course.rotation.x = sign * atan2(rise, run)
	# Ridge beam + gold ridge caps along the top.
	_box(self, TEMPLE_POS + Vector3(0, ridge_y + 0.05, 0), Vector3(FOOT_W + 0.5, 0.16, 0.3), gold)
	_cyl(self, TEMPLE_POS + Vector3(0, ridge_y + 0.22, 0), 0.12, 0.5, gold, 8)
	_sphere_finial(self, TEMPLE_POS + Vector3(0, ridge_y + 0.55, 0), 0.16, gold)
	# Sori warp: upturned eave corners — small thin boxes at the four
	# corners, tilted up and flared outward, so the eaves lift at the tips.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var corner := _box(self, TEMPLE_POS + Vector3(sx * (FOOT_W * 0.5 + 0.05), EAVE_Y + SORI_LIFT * 0.5, sz * (FOOT_D * 0.5 - 0.05)), Vector3(0.7, 0.06, 0.8), tile_dark, "temple_sori")
			corner.rotation.x = -sz * 0.5
			corner.rotation.z = sx * 0.35

func _golden_light() -> void:
	# Golden-hour warmth, golden-temple's sun colour, as local lights.
	var warm := Color(1.0, 0.70, 0.43)
	var light := OmniLight3D.new()
	light.position = TEMPLE_POS + Vector3(0, 2.0, 0)
	light.light_color = warm
	light.light_energy = 0.8
	light.omni_range = 6.0
	add_child(light)
	# Two small hanging lanterns under the eaves.
	var paper := _mat(Color("ffd9a0"), 0.6, Color("ffbe6e"), 1.2)
	for i in 2:
		var x := -1.0 if i == 0 else 1.0
		var lamp := Node3D.new()
		lamp.name = "TempleLantern%d" % i
		lamp.position = TEMPLE_POS + Vector3(x, 2.3, 0)
		add_child(lamp)
		var body := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.16
		sph.height = 0.37
		sph.radial_segments = 12
		sph.rings = 6
		body.mesh = sph
		body.material_override = paper
		lamp.add_child(body)
		var l2 := OmniLight3D.new()
		l2.light_color = warm
		l2.light_energy = 0.4
		l2.omni_range = 3.0
		lamp.add_child(l2)

func _path() -> void:
	# Short stone path from the main pathway (x 1.2) to the temple steps.
	var slab := _mat(Color("b8ab98"), 0.9)
	for i in 4:
		_box(self, Vector3(2.2 + float(i) * 1.0, 0.03, -12.0), Vector3(0.9, 0.06, 1.2), slab)
