extends Node3D
## Heart of Sakura atrium (Phase 2, Eternal Sakura Realm §4.2).
##
## The spectacular central space of the museum, built in the existing
## connecting court of the Garden Lounge (wing-local coords, centre
## (-15, 0, 30) — the court the original magnolia stands in). The
## magnolia stays; the atrium grows around it to the south:
## - one enormous ancient sakura tree (GDScript-built, ~4 m — the court
##   ceiling is 4.5 m — trunk, spreading branches, pink blossom canopy,
##   glowing jade roots, petals orbiting it, soft glowing particles);
## - a circular pond around the tree's island, with two small waterfalls
##   feeding it from the north and east;
## - floating lanterns above the pond (warm, bobbing gently);
## - crystal decorations (cyan, softly glowing) around the pond edge;
## - an elegant staircase along the court's east wall up to a mezzanine
##   bridge spanning the court's south side, with railings — the player
##   can walk up and look down at the pond and the tree, so the tree is
##   visible from the ground floor AND from above;
## - a large skylight: a bright emissive panel on the ceiling above the
##   tree plus a soft light shaft (a translucent cone) falling on it —
##   the ceiling mesh itself is untouched (no hole cut in the shell).
##
## Nothing blocks the doors, the teleport landing points or the
## magnolia benches: the pond is south of the court centre, the stairs
## hug the east wall, the bridge runs along the south edge at 2.5 m
## (the player walks under it on the ground). Steps and bridge deck
## have real collision (StaticBody3D); the pond rim is low (0.35 m)
## and the player can step over it — the water itself has no collision.
## Palette: sakura pink, soft ivory, natural wood brown, warm gold,
## deep midnight blue (waterfalls), jade green (roots), crystal cyan —
## gold and magic are selective, not everything glows.
##
## Single spawn hook: SakuraAtrium.install(wing, plan), called by
## gallery_builder.build(). Single enable point: ENABLED below.

const ENABLED := true

## Atrium centre (the pond + tree island) — south of the magnolia.
const CENTRE := Vector3(-15, 0, 33)
const POND_RADIUS := 3.4
## Mezzanine bridge height and line (south edge of the court).
const BRIDGE_Y := 2.5
const BRIDGE_Z := 38.0
const BRIDGE_X0 := -21.0
const BRIDGE_X1 := -9.0

var _bobbers: Array = []
var _petals: GPUParticles3D = null
## Self-assembling reveal (threejs-architecture-effects, MIT): the
## atrium's crystals + floating lanterns rise/slide into place the
## first time the player comes within range — one shared progress
## value, each piece with a short travel distance, in structural order
## (crystals first, then lanterns). No alpha-fading, no whole-storey
## scaling, and everything already has its final support before the
## reveal starts. One-way: once revealed, it stays revealed.
var _reveal := 0.0
var _reveal_started := false
var _reveal_items: Array = []
var _player: Node3D = null

const REVEAL_RANGE := 12.0
const LANTERN_DROP := 0.6
const CRYSTAL_SLIDE := 0.5

static func install(wing: Node3D, _plan: RefCounted) -> void:
	if not ENABLED:
		return
	var atrium := new()
	atrium.name = "SakuraAtrium"
	atrium.add_to_group("sakura_atrium")
	wing.add_child(atrium)
	atrium._build()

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

func _sphere(parent: Node3D, at: Vector3, radius: float, mat: Material, squash := 1.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0 * squash
	sph.radial_segments = 16
	sph.rings = 8
	instance.mesh = sph
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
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

func _build() -> void:
	_pond()
	_tree()
	_waterfalls()
	_floating_lanterns()
	_crystals()
	_skylight()
	_stairs_and_bridge()
	_orbiting_petals()
	_ceiling()

func _pond() -> void:
	var stone := _mat(Color("8a8580"), 0.9)
	var water := _mat(Color("1d4e6b"), 0.12, Color("3fa9c9"), 0.3)
	# Circular basin: water disc + low stone rim (12 segments).
	_cyl(self, CENTRE + Vector3(0, 0.12, 0), POND_RADIUS, 0.24, water, 24)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var at := CENTRE + Vector3(cos(a) * (POND_RADIUS + 0.15), 0.17, sin(a) * (POND_RADIUS + 0.15))
		var rim := _box(self, at, Vector3(1.9, 0.34, 0.35), stone)
		rim.rotation.y = -a + PI / 2.0
	# Tree island in the middle.
	_cyl(self, CENTRE + Vector3(0, 0.2, 0), 1.1, 0.4, stone, 16)
	var soil := _mat(Color("4a3423"), 0.95)
	_cyl(self, CENTRE + Vector3(0, 0.38, 0), 0.95, 0.08, soil, 16)

func _tree() -> void:
	var bark := _mat(Color("4a3226"), 0.9)
	# Canopy emission kept low (0.12/0.10): the old 0.25/0.20 glow made
	# the crown read as one flat pink blob instead of blossom.
	var blossom := _mat(Color("f4a7c3"), 0.85, Color("ff9ec7"), 0.12)
	var blossom_deep := _mat(Color("e87ea8"), 0.85, Color("ff8fb8"), 0.10)
	var jade := _mat(Color("2e8b6a"), 0.5, Color("7fe0b0"), 0.9)
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.5)
	var base := CENTRE + Vector3(0, 0.4, 0)
	# Trunk: three stacked tapering segments, slightly leaning.
	_cyl(self, base + Vector3(0, 0.7, 0), 0.34, 1.4, bark, 12)
	_cyl(self, base + Vector3(0.12, 1.9, 0.05), 0.24, 1.2, bark, 12)
	_cyl(self, base + Vector3(0.28, 2.8, 0.1), 0.16, 1.0, bark, 12)
	# Branches reaching out from the top of the trunk.
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.4
		var dir := Vector3(cos(a), 0.55, sin(a)).normalized()
		var branch := _cyl(self, base + Vector3(0.3, 3.1, 0.1) + dir * 0.8, 0.09, 1.7, bark, 8)
		branch.rotation = Vector3(dir.z * 1.1, 0, -dir.x * 1.1)
	# Blossom canopy: a smaller, higher crown that reads as a tree top,
	# not one giant blob. Old crown: main sphere r 1.5 at y 3.5 (3 m
	# wide, bottom at 2.57 — just above head height, top 4.43 kissing
	# the ceiling) — it filled the whole upper view as a pink mass.
	# New crown: main r 1.1 at y 3.4 (top 4.08, clear of the ceiling
	# beams at 4.13), satellites spread so the crown has gaps and shape.
	_sphere(self, CENTRE + Vector3(0, 3.4, 0), 1.1, blossom, 0.62)
	_sphere(self, CENTRE + Vector3(0.9, 3.2, 0.35), 0.75, blossom_deep, 0.6)
	_sphere(self, CENTRE + Vector3(-0.85, 3.25, -0.4), 0.8, blossom, 0.6)
	_sphere(self, CENTRE + Vector3(0.25, 3.6, -0.75), 0.7, blossom_deep, 0.6)
	_sphere(self, CENTRE + Vector3(-0.4, 3.1, 0.75), 0.65, blossom, 0.6)
	# Glowing roots: jade rings + gold flecks spreading from the trunk.
	_cyl(self, CENTRE + Vector3(0, 0.45, 0), 1.25, 0.1, jade, 20)
	_cyl(self, CENTRE + Vector3(0, 0.43, 0), 0.85, 0.1, gold, 20)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var root := _box(self, CENTRE + Vector3(cos(a) * 1.5, 0.44, sin(a) * 1.5), Vector3(0.7, 0.08, 0.22), jade)
		root.rotation.y = -a

func _waterfalls() -> void:
	# Two small waterfalls feeding the pond: three thin translucent
	# midnight-blue streams falling from a stone lip into the water
	# (north + east). The old single 0.9 m-wide ribbon (alpha 0.75,
	# emission 0.55) read as a glowing cyan slab / photo frame, not
	# water — narrow streams with lower alpha + emission read as
	# falling water. No alpha mesh is used for the shaft (see
	# _skylight: alpha falls back to opaque white on some drivers).
	var water := _mat(Color("2e6f8e"), 0.1, Color("6fd3f2"), 0.35)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.18, 0.44, 0.56, 0.5)
	var stone := _mat(Color("8a8580"), 0.9)
	var stream_idx := 0
	for spot in [Vector3(CENTRE.x, 0, CENTRE.z - POND_RADIUS - 0.9), Vector3(CENTRE.x + POND_RADIUS + 0.9, 0, CENTRE.z)]:
		# Stone lip the water pours over.
		_box(self, spot + Vector3(0, 1.15, 0), Vector3(1.2, 0.3, 0.5), stone)
		_box(self, spot + Vector3(-0.7, 0.6, 0), Vector3(0.25, 1.2, 0.5), stone)
		_box(self, spot + Vector3(0.7, 0.6, 0), Vector3(0.25, 1.2, 0.5), stone)
		# Three thin falling streams (0.12 m wide, 0.15 m apart),
		# each slightly tilted, so the fall reads as water.
		# Unique names: Godot renames duplicate siblings, so the
		# test counts by the "WaterfallStream_*" pattern.
		for k in [-1, 0, 1]:
			var fall := _box(self, spot + Vector3(float(k) * 0.3, 0.6, 0), Vector3(0.12, 1.15, 0.05), water)
			fall.rotation.x = 0.08
			fall.name = "WaterfallStream_%d" % stream_idx
			stream_idx += 1

func _floating_lanterns() -> void:
	var paper := _mat(Color("ffd9a0"), 0.6, Color("ffbe6e"), 1.2)
	var cap := _mat(Color("8a2f24"), 0.7)
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.5
		var at := CENTRE + Vector3(cos(a) * 2.2, 2.6 + float(i % 2) * 0.5, sin(a) * 2.2)
		var lamp := Node3D.new()
		lamp.name = "AtriumLantern%d" % i
		lamp.position = at
		add_child(lamp)
		# Paper body + caps + a warm light.
		_sphere(lamp, Vector3.ZERO, 0.28, paper, 1.15)
		_cyl(lamp, Vector3(0, 0.32, 0), 0.1, 0.08, cap, 8)
		_cyl(lamp, Vector3(0, -0.32, 0), 0.1, 0.08, cap, 8)
		var light := OmniLight3D.new()
		light.light_color = Color("ffd9a0")
		light.light_energy = 0.7
		light.omni_range = 5.0
		lamp.add_child(light)
		_bobbers.append({"node": lamp, "base_y": at.y, "phase": float(i) * 1.7, "drop": LANTERN_DROP})

func _crystals() -> void:
	# Crystal cyan shards around the pond edge (selective magic only).
	# Six-sided TAPERED shards (wide base, sharp point) — the old
	# 4-sided straight cylinders read as flat glowing bars / frames.
	var crystal := _mat(Color("7fe3f0"), 0.15, Color("4fd8e8"), 0.9)
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.9
		var at := CENTRE + Vector3(cos(a) * (POND_RADIUS + 0.9), 0, sin(a) * (POND_RADIUS + 0.9))
		var h := 0.5 + float(i % 3) * 0.25
		var shard := _shard(self, at + Vector3(0, h * 0.5, 0), 0.14, h, crystal)
		shard.name = "CrystalShard_%d" % i
		shard.rotation = Vector3(0.12 * float(i % 2), a, 0.15 * float((i + 1) % 2))
		# Reveal: each shard starts 0.5 m toward the pond centre and
		# slides out to its final spot (a short horizontal travel, so it
		# never clips through the floor).
		var dir := Vector3(cos(a), 0, sin(a))
		_reveal_items.append({"node": shard, "final": shard.position, "start": shard.position - dir * CRYSTAL_SLIDE})
		shard.position = shard.position - dir * CRYSTAL_SLIDE

## A pointed crystal shard: a 6-sided cylinder tapering from a wide
## base to a sharp tip, so it reads as a crystal, not a flat bar.
func _shard(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.02
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 6
	instance.mesh = cyl
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

func _skylight() -> void:
	# Small skylight panel set into the beamed ceiling (see _ceiling),
	# NOT a giant slab: the old 3.6 x 3.6 m panel at emission 1.6 read
	# as a huge white slab, and the transparent light-shaft cylinder
	# (r 1.7, 3.4 m tall, alpha 0.16, unshaded) is REMOVED — under some
	# drivers its alpha falls back to opaque white, i.e. a giant white
	# column in the middle of the room. The warm OmniLight stays.
	var sky_glow := _mat(Color("eaf6ff"), 0.4, Color("cfeaff"), 0.8)
	_box(self, CENTRE + Vector3(0, 4.38, 0), Vector3(2.4, 0.06, 2.4), sky_glow)
	var light := OmniLight3D.new()
	light.position = CENTRE + Vector3(0, 3.6, 0)
	light.light_color = Color("eaf6ff")
	light.light_energy = 0.8
	light.omni_range = 7.0
	add_child(light)
	# Oculus shaft (Pantheon feeling, low-poly): a real SpotLight
	# shining straight down from the skylight onto the pond/tree —
	# no translucent shaft mesh (alpha falls back to opaque white
	# on some drivers, see the removed cylinder above). The spot
	# pools warm light on the water + tree and throws the tree's
	# shadow outward, so standing in the atrium reads as standing
	# under a dome with light falling in the centre.
	var oculus := SpotLight3D.new()
	oculus.position = CENTRE + Vector3(0, 4.3, 0)
	oculus.rotation.x = -PI * 0.5
	oculus.light_color = Color("fff2d8")
	oculus.light_energy = 2.0
	oculus.spot_range = 8.0
	oculus.spot_angle = 35.0
	oculus.shadow_enabled = true
	add_child(oculus)

## One octagonal coffer ring (8 chord boxes) around a centre point,
## used for the shallow dome rosette. `trim` is the thin gold edge
## on each chord's outer face. Names are unique (ring*8+i) so the
## test can count them by the "DomeCoffer_*" pattern.
func _coffer_ring(parent: Node3D, centre: Vector3, radius: float, mat: Material, trim: Material, ring: int) -> void:
	var chord := 2.0 * radius * sin(PI / 8.0)
	for i in 8:
		var a := TAU * float(i) / 8.0 + PI / 8.0
		var dir := Vector3(cos(a), 0, sin(a))
		var at := centre + dir * radius
		var seg := _box(parent, at, Vector3(chord, 0.06, 0.5), mat)
		seg.rotation.y = -a + PI * 0.5
		seg.name = "DomeCoffer_%d" % (ring * 8 + i)
		var edge := _box(parent, at + dir * 0.26, Vector3(chord, 0.07, 0.06), trim)
		edge.rotation.y = -a + PI * 0.5
		edge.name = "DomeCofferTrim_%d" % (ring * 8 + i)

func _stairs_and_bridge() -> void:
	var wood := _mat(Color("7a5a38"), 0.8)
	var wood_dark := _mat(Color("5d4226"), 0.85)
	# Gold trim emission 0.15 (was 0.4): the old bright gold made the
	# 12 m railing read as one continuous glowing yellow beam.
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.15)
	# Elegant staircase along the court's east wall (x -7.5), rising
	# from the floor at z 30 to the bridge at z 38. 10 visual steps sit
	# on ONE smooth ramp collider — a plain CharacterBody3D cannot step
	# up 0.25 m ledges, so the ramp is what the player actually walks
	# on; the steps follow the ramp surface (tops 0.06 above it) so the
	# player's feet never clip through them.
	var stair_x := -7.5
	for i in 10:
		var z := 30.5 + float(i) * 0.75
		var ramp_y := (z - 30.0) / 8.0 * BRIDGE_Y
		_box(self, Vector3(stair_x, ramp_y + 0.06 - 0.125, z), Vector3(1.4, 0.25, 0.8), wood if i % 2 == 0 else wood_dark)
	# Gold nosing on each step edge (thin, visual only).
	for i in 10:
		var z := 30.5 + float(i) * 0.75
		var ramp_y := (z - 30.0) / 8.0 * BRIDGE_Y
		_box(self, Vector3(stair_x, ramp_y + 0.06, z + 0.38), Vector3(1.4, 0.03, 0.05), gold)
	# The ramp: 8 m of run (z 30..38), rising 0 to 2.5 m, 1.4 m wide.
	# Its sloped length is sqrt(8^2 + 2.5^2) so both ends land exactly
	# flush (floor at the bottom, bridge top at the top).
	var ramp_len := sqrt(8.0 * 8.0 + BRIDGE_Y * BRIDGE_Y)
	var ramp_angle := atan2(BRIDGE_Y, 8.0)
	var ramp := _box(self, Vector3(stair_x, BRIDGE_Y * 0.5, 34.0), Vector3(1.4, 0.15, ramp_len), wood_dark)
	ramp.rotation.x = -ramp_angle
	var ramp_body := StaticBody3D.new()
	var ramp_shape := CollisionShape3D.new()
	var ramp_box := BoxShape3D.new()
	ramp_box.size = Vector3(1.4, 0.15, ramp_len)
	ramp_shape.shape = ramp_box
	ramp_body.add_child(ramp_shape)
	ramp.add_child(ramp_body)
	# Mezzanine bridge deck along the south edge. Its TOP is flush with
	# the top step (BRIDGE_Y), so the player walks on without a ledge.
	_solid(self, Vector3((BRIDGE_X0 + BRIDGE_X1) * 0.5, BRIDGE_Y - 0.075, BRIDGE_Z), Vector3(BRIDGE_X1 - BRIDGE_X0, 0.15, 1.4), wood)
	# Railings on the north side (facing the pond) + both ends.
	# Segmented, not one 12 m bar: the old single gold box read as a
	# long yellow beam crossing the whole screen. Vertical posts every
	# 1.5 m break the line so it reads as a railing.
	var rail_y := BRIDGE_Y + 0.55
	var rail_z := BRIDGE_Z - 0.65
	var rail_x0 := (BRIDGE_X0 + BRIDGE_X1) * 0.5
	_box(self, Vector3(rail_x0, rail_y, rail_z), Vector3(BRIDGE_X1 - BRIDGE_X0, 0.06, 0.06), gold)
	_box(self, Vector3(rail_x0, rail_y - 0.28, rail_z), Vector3(BRIDGE_X1 - BRIDGE_X0, 0.04, 0.04), wood_dark)
	for i in 9:
		var px := BRIDGE_X0 + float(i) * (BRIDGE_X1 - BRIDGE_X0) / 8.0
		_box(self, Vector3(px, BRIDGE_Y + 0.28, rail_z), Vector3(0.07, 0.55, 0.07), wood_dark)
	for x in [BRIDGE_X0 + 0.1, (BRIDGE_X0 + BRIDGE_X1) * 0.5, BRIDGE_X1 - 0.1]:
		_box(self, Vector3(x, BRIDGE_Y + 0.55, BRIDGE_Z - 0.65), Vector3(0.08, 1.0, 0.08), wood_dark)
	_box(self, Vector3(BRIDGE_X0 + 0.05, BRIDGE_Y + 0.55, BRIDGE_Z), Vector3(0.08, 1.0, 1.4), wood_dark)
	_box(self, Vector3(BRIDGE_X1 - 0.05, BRIDGE_Y + 0.55, BRIDGE_Z), Vector3(0.08, 1.0, 1.4), wood_dark)
	# A small viewing platform where the stairs meet the bridge.
	_solid(self, Vector3(stair_x, BRIDGE_Y - 0.075, BRIDGE_Z - 0.7), Vector3(1.6, 0.15, 1.4), wood_dark)

func _ceiling() -> void:
	# Flat beamed ceiling over the court. The court has a barrel-vault
	# roof whose underside is one huge featureless brown oak surface —
	# from the approach it filled the whole upper view and read as a
	# giant brown WALL, not a ceiling. A warm plaster panel at the wall
	# top (y 4.45, just under the 4.5 m wall top) hides the vault, and
	# five dark-wood beams give it the structure of a Japanese beamed
	# ceiling (the same flat-ceiling language as the entrance). The
	# skylight (2.4 m, y 4.38) sits just under the panel between the
	# beams at z 32 and z 36; the canopy top (4.08) and the magnolia
	# (0.7 scale, ~3.85 m) both clear the beams (underside 4.13).
	# Bridge headroom: deck top 2.5 m, panel underside 4.4 m = 1.9 m.
	var plaster := _mat(Color("efe6d4"), 0.9)
	var beam_wood := _mat(Color("5a3d22"), 0.85)
	_box(self, Vector3(-15, 4.45, 31), Vector3(18, 0.1, 18), plaster)
	for z in [23.0, 27.0, 31.0, 35.0, 39.0]:
		_box(self, Vector3(-15, 4.28, z), Vector3(18, 0.3, 0.3), beam_wood)
	# Pantheon feeling, low-poly (no scan, no photoreal): a shallow
	# coffered dome rosette around the skylight, centred over the
	# pond/tree. Three octagonal rings step up 0.07 m each (r 1.9 /
	# 2.6 / 3.3 m) with 8 gold-trimmed radial ribs — from the floor
	# it reads as a dome with a coffered pattern and circular
	# symmetry, the pond + tree + lanterns radiating from its centre.
	# The rings sit at/below the panel (y 4.45) so they are visible
	# from the floor; nothing here uses alpha (see _skylight).
	var ivory := _mat(Color("f2ead8"), 0.9)
	var gold_trim := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.15)
	for ring in 3:
		var r := 1.9 + float(ring) * 0.7
		var y := 4.45 + float(ring) * 0.07
		_coffer_ring(self, CENTRE + Vector3(0, y, 0), r, ivory, gold_trim, ring)
	for i in 8:
		var a := TAU * float(i) / 8.0
		var dir := Vector3(cos(a), 0, sin(a))
		var rib := _box(self, CENTRE + Vector3(0, 4.44, 0) + dir * 2.6, Vector3(0.12, 0.05, 1.9), gold_trim)
		rib.rotation.y = -a + PI * 0.5
	# Warm light over the bridge / north end: the court's north end
	# (bridge + north wall) sat in deep shadow and read as one flat
	# dark-brown mass. This fills it so the wood reads as wood.
	var north_light := OmniLight3D.new()
	north_light.position = Vector3(-15, 3.0, 39)
	north_light.light_color = Color("ffd9a0")
	north_light.light_energy = 0.9
	north_light.omni_range = 9.0
	add_child(north_light)

func _orbiting_petals() -> void:
	_petals = GPUParticles3D.new()
	_petals.name = "AtriumPetals"
	# 120 FPS mode halves the orbiting petals (derived override — the
	# stored settings are untouched and the full count comes back
	# when the limit leaves 120).
	_petals.amount = 35 if GameSettings.fps_120_active() else 70
	_petals.lifetime = 8.0
	_petals.preprocess = 8.0
	_petals.explosiveness = 0.0
	_petals.randomness = 0.5
	_petals.emitting = true
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	mat.emission_ring_axis = Vector3(0, 1, 0)
	mat.emission_ring_radius = 2.2
	mat.emission_ring_inner_radius = 1.2
	mat.emission_ring_height = 1.5
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 25.0
	mat.initial_velocity_min = 0.1
	mat.initial_velocity_max = 0.35
	mat.gravity = Vector3(0, -0.18, 0)
	mat.orbit_velocity_min = 0.25
	mat.orbit_velocity_max = 0.5
	mat.scale_min = 0.05
	mat.scale_max = 0.1
	mat.color = Color("ffb7d5")
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.01, 0.08)
	var draw_mat := StandardMaterial3D.new()
	draw_mat.albedo_color = Color("ffb7d5")
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = draw_mat
	_petals.draw_pass_1 = box
	_petals.process_material = mat
	_petals.position = CENTRE + Vector3(0, 2.6, 0)
	_petals.visibility_aabb = AABB(Vector3(-5, -3, -5), Vector3(10, 7, 10))
	add_child(_petals)

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# Reveal trigger: the first time the player comes within range,
	# animate the shared progress value 0 -> 1 (one-way, deterministic).
	if not _reveal_started:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player != null and _player.global_position.distance_to(to_global(CENTRE)) < REVEAL_RANGE:
			_reveal_started = true
			var tw := create_tween()
			tw.tween_property(self, "_reveal", 1.0, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Lanterns: bob + rise from their drop distance as the reveal runs.
	for b in _bobbers:
		var node: Node3D = b.node
		var drop := float(b.get("drop", 0.0))
		node.position.y = b.base_y - (1.0 - _reveal) * drop + sin(t * 0.4 + b.phase) * 0.25
	# Crystals: slide out from the pond edge as the reveal runs.
	for item in _reveal_items:
		var node: Node3D = item.node
		node.position = (item.start as Vector3).lerp(item.final as Vector3, _reveal)
