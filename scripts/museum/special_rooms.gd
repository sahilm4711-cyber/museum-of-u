extends Node3D
## Phase 5 — the six special environments (master-prompt §5.1-5.6).
##
## South annex off the Eternal Gate, wing-local coords (z < 0 is south
## of the front door). The gate's front ramp descends to ground y 0 at
## z ~ -12.5, and the walkway starts there:
## - central walkway x -2..2, z -31..-56, stone slab, top y 0
##   (the tunnel floor covers z -12..-31);
## - 5.1 Sakura Tunnel x -3.5..3.5, z -12..-31 (the walkway's first
##   stretch, enclosed by trellis walls + blossom canopy); its floor
##   meets the gate ramp foot at z -12, so the walkway proper runs
##   z -31..-56 only — no two top faces ever overlap.
## - 5.2 Infinity Mirror Room x -20..-6, z -32..-44 (door east, x -6);
## - 5.3 Underwater Exhibition x -20..-6, z -46..-58 (door east, x -6);
## - 5.4 Ancient Secret Library x 6..20, z -32..-44 (door west, x 6),
##   with a real 4x4 m concealed room behind its north bookshelf
##   (x 11..15, z -44..-48) behind a WORKING sliding bookshelf;
## - 5.5 Festival Realm x 6..20, z -48..-58 (door west, x 6);
## - 5.6 Mountain Observation Room x -6..6, z -58..-70 (door north,
##   z -58), panoramic south windows facing the mountains.
##
## Every room has its OWN floor slab with collision, walls 4.5 m high
## with collision, and a ceiling with collision. There is NO outdoor
## ground plane and NO fall safety here, so the walkway, tunnel floor,
## room floors and door connectors all meet at top y 0 with no gaps
## and no lips, and the walkway + connector edges are guard-railed
## (see _walkway) so the player cannot step off the route into the
## void beside it.
##
## The concealed room juts 2 m into the strip between the library
## and the festival room (z -44..-48, x 11..15): the festival room
## is 10 m deep (z -48..-58) and its north wall (z -48) has a gap
## x 11..15 that the concealed room's own south wall fills exactly,
## so the pocket is whole and sealed from the festival side, entered
## only through the library. The strips between the room pairs
## (west z -44..-46, east z -44..-48) are sealed by _gap_seals().
## The celestial temple sits at (8, 0, -14) — clear of the walkway and
## of every room here.
##
## Reflections are FAKED everywhere (metallic low-roughness materials
## + emissive patterns + mirrored geometry). There are NO
## ReflectionProbes in this file — the mirror room must not kill the
## 120 FPS target. The mountain room's sunrise/sunset is a slow LOCAL
## cycle of its own lights/sky tint only; the global sun is untouched
## (full weather/day-night is Phase 7). Library artifacts are DISPLAY
## ONLY — the collectibles/inventory system is Phase 6, none is
## invented here. Everything is GDScript-built except the festival
## lanterns (Phase 1 GLBs already in the repo: red-lantern-sophie-kim,
## CC-BY, and hanging-lantern-kay-lousberg, CC0). No Quaternius, no
## Mixamo, no RenderPeople, no house model, no scans, no multiplayer.
##
## Single spawn hook: SpecialRooms.install(wing, plan), called by
## gallery_builder.build() after the realms install. Single enable
## point: ENABLED below.

const ENABLED := true

const CHOCHIN_GLB := "res://assets/models/japanese/red-lantern-sophie-kim.glb"
const HANGING_LANTERN_GLB := "res://assets/models/japanese/hanging-lantern-kay-lousberg.glb"
const TeleportMap = preload("res://scripts/museum/teleport_map.gd")

const WALL_H := 4.5
const DOOR_W := 1.4
const DOOR_H := 2.2
const WALL_T := 0.3

## Sliding-bookshelf travel (closed x offset 0 -> open +3.2 m east).
const SHELF_SLIDE := 3.2
const SHELF_TWEEN_TIME := 1.2
const SHELF_INTERACT_RANGE := 3.0
## Mountain room local day cycle (seconds for one full loop).
const CYCLE_SECONDS := 150.0

## Mountain room Fuji vista (Phase 6 restore, Pro 2026-11-29).
const FUJI_GLB := "res://assets/models/japanese/mount-fuji-crater-snow.glb"
const FUJI_SCALE := 0.0374
## Group origin: the peak lands on x/z 0; the tile's highest edge
## (+125.9 model units) is sunk to the vista-plane level (y -1.0).
## 540 m out, apex ~5.1 deg elevation: a VERY distant landmark
## (Pro: "Mount Fuji ko bahot door dikhana") — the cone fits the
## window with sky on both sides and above it, instead of filling
## the glass edge-to-edge like a nearby hill (the z -430 try did).
const FUJI_POS := Vector3(0, -5.71, -600)
## Measured peak position in the imported scene (Godot Y-up).
const FUJI_PEAK_LOCAL := Vector3(-165.24, 1496.56, -114.53)
## Snow covers the upper half of the visible cone (north-face
## renders); the train must stay below this line.
const FUJI_SNOW_FRACTION := 0.5
const VISTA_PLANE_Y := -1.0
## Railway: viaduct deck top y 3.45 at z -200 (140 m from the
## room — far enough that the train top, ~5.8 m, sits at ~1.7 deg
## elevation, well below the Fuji's snow line at ~2.4 deg).
const TRAIN_TRACK_Z := -200.0
const TRAIN_FLOOR_Y := 3.45
const TRAIN_PERIOD := 55.0
const TRAIN_PASS := 24.0
const TRAIN_RANGE := 150.0

var _koi: Array = []
var _caustics: Array = []
var _clouds: Array = []
var _cycle_t := 0.0
var _cycle_light: OmniLight3D = null
var _cycle_panel_mat: StandardMaterial3D = null
var _train: Node3D = null
var _train_t := 0.0

var _shelf: Node3D = null
var _shelf_open := false
var _shelf_moving := false
var _shelf_tween: Tween = null
var _player: Node3D = null
## Phase 6 — the concealed room joins the teleport map only once
## its bookshelf has first been opened (§7.4).
var _shelf_discovered := false

static func install(wing: Node3D, plan: RefCounted) -> void:
	if not ENABLED:
		return
	var rooms := new()
	rooms.name = "SpecialRooms"
	rooms.add_to_group("special_rooms")
	wing.add_child(rooms)
	rooms._build(plan)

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

static func _glass_mat(color: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.1
	return m

static func _load_model(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("SpecialRooms: model missing: %s" % path)
		return null
	var scene: PackedScene = load(path)
	if scene == null:
		push_warning("SpecialRooms: model did not load: %s" % path)
		return null
	return scene.instantiate() as Node3D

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

## A tapered cone (apex at the top): top_radius is a near-point so the
## profile reads as a mountain peak, never a flat-topped cylinder.
func _cone(parent: Node3D, at: Vector3, bottom_radius: float, height: float, mat: Material, sides := 12, top_radius := 0.03) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = top_radius
	cone.bottom_radius = bottom_radius
	cone.height = height
	cone.radial_segments = sides
	instance.mesh = cone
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

## A solid box the player can stand/walk on (mesh + StaticBody3D).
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

## Invisible collider only (no mesh): keeps open-frame furniture
## solid without rendering a block.
func _collider(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	parent.add_child(body)
	return body

func _light(parent: Node3D, at: Vector3, color: Color, energy: float, range_m: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_m
	parent.add_child(light)
	return light

func _sign(parent: Node3D, at: Vector3, text: String, color: Color, facing := "z", side := 1.0, text_scale := 1.0) -> void:
	# The plaque faces the room's approach axis and the billboarded
	# label sits on the approach side of it — a plaque thin in the
	# wrong axis reads as a brown slab across the text (or hides it
	# behind the board) from the doorway.
	# text_scale shrinks plaque + label together (e.g. 0.45 for a
	# sign inside a 4 m pocket, where full size fills the frame).
	var wood := _mat(Color("5a3d22"), 0.85)
	if facing == "x":
		_box(parent, at, Vector3(0.08, 0.5 * text_scale, 2.2 * text_scale), wood)
	else:
		_box(parent, at, Vector3(2.2 * text_scale, 0.5 * text_scale, 0.08), wood)
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.004 * text_scale
	label.modulate = color
	label.outline_size = 12
	label.outline_modulate = Color(0, 0, 0, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if facing == "x":
		label.position = at + Vector3(0.07 * side, 0, 0)
	else:
		label.position = at + Vector3(0, 0, 0.07 * side)
	parent.add_child(label)

# --- generic room shell -------------------------------------------------
# Walls run along the room rect edges (thickness WALL_T, centred on the
# edge). `door_wall` is "E"/"W"/"N"/"S" and `door_c` is the door centre
# along that wall. `z0_gap` is an extra [x0, x1] gap in the z0 wall
# (more-negative z), `z1_gap` the same for the z1 wall. Door gaps
# get a lintel y 2.2..4.5.
func _wall_run_x(parent: Node3D, z: float, x0: float, x1: float, gaps: Array, mat: Material) -> void:
	var edges: Array[float] = [x0]
	for g in gaps:
		edges.append(float(g[0]))
		edges.append(float(g[1]))
	edges.append(x1)
	edges.sort()
	for i in range(0, edges.size() - 1, 2):
		var a: float = edges[i]
		var b: float = edges[i + 1]
		if b - a < 0.01:
			continue
		_solid(parent, Vector3((a + b) * 0.5, WALL_H * 0.5, z), Vector3(b - a, WALL_H, WALL_T), mat)
	for g in gaps:
		var a: float = g[0]
		var b: float = g[1]
		_solid(parent, Vector3((a + b) * 0.5, (DOOR_H + WALL_H) * 0.5, z), Vector3(b - a, WALL_H - DOOR_H, WALL_T), mat)

func _wall_run_z(parent: Node3D, x: float, z0: float, z1: float, gaps: Array, mat: Material) -> void:
	var edges: Array[float] = [z0]
	for g in gaps:
		edges.append(float(g[0]))
		edges.append(float(g[1]))
	edges.append(z1)
	edges.sort()
	for i in range(0, edges.size() - 1, 2):
		var a: float = edges[i]
		var b: float = edges[i + 1]
		if b - a < 0.01:
			continue
		_solid(parent, Vector3(x, WALL_H * 0.5, (a + b) * 0.5), Vector3(WALL_T, WALL_H, b - a), mat)
	for g in gaps:
		var a: float = g[0]
		var b: float = g[1]
		_solid(parent, Vector3(x, (DOOR_H + WALL_H) * 0.5, (a + b) * 0.5), Vector3(WALL_T, WALL_H - DOOR_H, b - a), mat)

# Floor/ceiling slab.
func _slab(parent: Node3D, cx: float, cz: float, w: float, d: float, y_centre: float, thick: float, mat: Material) -> void:
	_solid(parent, Vector3(cx, y_centre, cz), Vector3(w, thick, d), mat)

func _room_shell(room: Node3D, cx: float, cz: float, w: float, d: float, door_wall: String, door_c: float, floor_mat: Material, wall_mat: Material, ceil_mat: Material, z0_gap := Vector2.ZERO, z1_gap := Vector2.ZERO) -> void:
	var x0 := cx - w * 0.5
	var x1 := cx + w * 0.5
	var z0 := cz - d * 0.5
	var z1 := cz + d * 0.5
	_slab(room, cx, cz, w, d, -0.15, 0.3, floor_mat)
	_slab(room, cx, cz, w, d, WALL_H + 0.1, 0.2, ceil_mat)
	var d0 := door_c - DOOR_W * 0.5
	var d1 := door_c + DOOR_W * 0.5
	var g0: Array = []
	if z0_gap != Vector2.ZERO:
		g0.append([z0_gap.x, z0_gap.y])
	if door_wall == "N":
		g0.append([d0, d1])
	var g1: Array = []
	if z1_gap != Vector2.ZERO:
		g1.append([z1_gap.x, z1_gap.y])
	if door_wall == "S":
		g1.append([d0, d1])
	_wall_run_x(room, z0, x0, x1, g0, wall_mat)
	_wall_run_x(room, z1, x0, x1, g1, wall_mat)
	_wall_run_z(room, x0, z0, z1, [[d0, d1]] if door_wall == "W" else [], wall_mat)
	_wall_run_z(room, x1, z0, z1, [[d0, d1]] if door_wall == "E" else [], wall_mat)

# A wooden guard rail with continuous collision (posts + top/mid
# rails for the look, one invisible collider box for the blocking).
func _rail_x(parent: Node3D, z: float, x0: float, x1: float, mat: Material) -> void:
	var length := absf(x1 - x0)
	var cx := (x0 + x1) * 0.5
	_box(parent, Vector3(cx, 1.0, z), Vector3(length, 0.08, 0.12), mat)
	_box(parent, Vector3(cx, 0.55, z), Vector3(length, 0.06, 0.08), mat)
	var posts := maxi(2, int(length / 1.5) + 1)
	for i in posts:
		var x := x0 + float(i) * length / float(posts - 1)
		_box(parent, Vector3(x, 0.5, z), Vector3(0.08, 1.0, 0.08), mat)
	_collider(parent, Vector3(cx, 0.5, z), Vector3(length, 1.0, 0.12))

func _rail_z(parent: Node3D, x: float, z0: float, z1: float, mat: Material) -> void:
	var length := absf(z1 - z0)
	var cz := (z0 + z1) * 0.5
	_box(parent, Vector3(x, 1.0, cz), Vector3(0.12, 0.08, length), mat)
	_box(parent, Vector3(x, 0.55, cz), Vector3(0.08, 0.06, length), mat)
	var posts := maxi(2, int(length / 1.5) + 1)
	for i in posts:
		var z := z0 + float(i) * length / float(posts - 1)
		_box(parent, Vector3(x, 0.5, z), Vector3(0.08, 1.0, 0.08), mat)
	_collider(parent, Vector3(x, 0.5, cz), Vector3(0.12, 1.0, length))

func _connector(cx: float, cz: float, w: float, d: float, mat: Material) -> void:
	# Short slab from a room door to the walkway, top y 0.
	_solid(self, Vector3(cx, -0.15, cz), Vector3(w, 0.3, d), mat)

func _build(_plan: RefCounted) -> void:
	_walkway()
	_tunnel()
	_mirror_room()
	_underwater_room()
	_library()
	_festival_room()
	_mountain_room()
	_gap_seals()

# Seals the strips between the room pairs that would otherwise be
# open voids with no floor: west z -44..-46 (mirror/underwater) and
# east z -44..-48 (library/festival, where the concealed room juts
# in). Filler walls on both x edges + ceiling slabs over the strips,
# so no side of any room looks into a hole and nothing can be fallen
# into from above.
func _gap_seals() -> void:
	var wall_mat := _mat(Color("4a3a28"), 0.85)
	var ceil_mat := _mat(Color("3a2f22"), 0.9)
	_solid(self, Vector3(-6, 2.25, -45), Vector3(0.3, 4.5, 2), wall_mat)
	_solid(self, Vector3(-20, 2.25, -45), Vector3(0.3, 4.5, 2), wall_mat)
	_solid(self, Vector3(-13, 4.6, -45), Vector3(14, 0.2, 2), ceil_mat)
	_solid(self, Vector3(6, 2.25, -46), Vector3(0.3, 4.5, 4), wall_mat)
	_solid(self, Vector3(20, 2.25, -46), Vector3(0.3, 4.5, 4), wall_mat)
	_solid(self, Vector3(8.5, 4.6, -46), Vector3(5, 0.2, 4), ceil_mat)
	_solid(self, Vector3(17.5, 4.6, -46), Vector3(5, 0.2, 4), ceil_mat)

func _walkway() -> void:
	var stone := _mat(Color("8a8580"), 0.9)
	# The tunnel floor (z -12..-31) meets the gate ramp foot, so the
	# walkway proper runs z -31..-56 only — one slab, top y 0.
	_solid(self, Vector3(0, -0.15, -43.5), Vector3(4, 0.3, 25), stone)
	# Door connectors (top y 0, 1.6 m wide so the 1.4 m doorway
	# always lands on slab).
	var slab := _mat(Color("b8ab98"), 0.9)
	_connector(-4, -38, 4, 1.6, slab)
	_connector(-4, -52, 4, 1.6, slab)
	_connector(4, -38, 4, 1.6, slab)
	_connector(4, -52, 4, 1.6, slab)
	_connector(0, -57, 1.6, 2, slab)
	# Guard rails: the walkway has no ground beside it, so both
	# edges are railed from the tunnel mouth (z -31) to the mountain
	# connector (z -56), with gaps only where the door connectors
	# join. Connector edges are railed too, so the whole route from
	# the gate to every room is enclosed.
	var rail_mat := _mat(Color("3d2812"), 0.9)
	for x in [-2.0, 2.0]:
		for seg in [[-31.0, -37.3], [-38.7, -51.3], [-52.7, -56.0]]:
			_rail_z(self, x, seg[0], seg[1], rail_mat)
	for dz in [-38.0, -52.0]:
		for side in [-1.0, 1.0]:
			var rx0 := 2.0 if side > 0.0 else -6.0
			var rx1 := 6.0 if side > 0.0 else -2.0
			_rail_x(self, dz + side * 0.8, rx0, rx1, rail_mat)
	for x in [-0.8, 0.8]:
		_rail_z(self, x, -58.0, -56.0, rail_mat)

# --- 5.1 Sakura Tunnel ------------------------------------------------
func _tunnel() -> void:
	var room := Node3D.new()
	room.name = "SakuraTunnel"
	room.add_to_group("sakura_tunnel")
	add_child(room)
	# Reflective pathway: low-roughness stone (the walkway's first
	# stretch, x -3.5..3.5, z -12..-31, top y 0).
	var floor_mat := _mat(Color("b8ab98"), 0.22, Color(0, 0, 0), 0.0, 0.15)
	_solid(room, Vector3(0, -0.15, -21.5), Vector3(7, 0.3, 19), floor_mat)
	# Trellis side walls (2.2 m, solid) + arch beams + blossom canopy.
	var wood := _mat(Color("5a3d22"), 0.85)
	var trellis := _mat(Color("7a5a34"), 0.85)
	for x in [-3.5, 3.5]:
		_solid(room, Vector3(x, 1.1, -21.5), Vector3(0.2, 2.2, 19), trellis)
		# Lattice rails along the top of each wall.
		_box(room, Vector3(x, 2.3, -21.5), Vector3(0.24, 0.12, 19), wood)
	for z in [-16.0, -22.0, -28.0]:
		_box(room, Vector3(0, 3.0, z), Vector3(7.4, 0.25, 0.3), wood)
	# Cherry trees both sides (GDScript-built: trunk + blossom
	# spheres, clean low-poly): 6 per side, 3 m apart.
	var trunk_mat := _mat(Color("4a3220"), 0.9)
	var bloom_a := _mat(Color("f4a7c3"), 0.85, Color("ff9ec7"), 0.25)
	var bloom_b := _mat(Color("ffb7d5"), 0.85, Color("ffb7d5"), 0.3)
	for side in [-1.0, 1.0]:
		for i in 6:
			var z := -14.5 - float(i) * 3.0
			var base := Vector3(side * 2.9, 0, z)
			_cyl(room, base + Vector3(0, 0.9, 0), 0.09, 1.8, trunk_mat, 8)
			_sphere(room, base + Vector3(0, 2.1, 0), 0.75, bloom_a if i % 2 == 0 else bloom_b)
			_sphere(room, base + Vector3(side * -0.45, 2.5, 0.3), 0.55, bloom_b if i % 2 == 0 else bloom_a)
			_sphere(room, base + Vector3(side * 0.4, 2.45, -0.35), 0.5, bloom_a)
	# Blossom canopy overhead between the arches: pink spheres
	# bridging the tunnel so it reads enclosed from inside.
	for i in 9:
		var z := -14.0 - float(i) * 2.0
		var x := -1.8 + float(i % 3) * 1.8
		_sphere(room, Vector3(x, 3.5 + float(i % 2) * 0.25, z), 0.9, bloom_a if i % 2 == 0 else bloom_b)
	# Falling petals (GPUParticles3D, gate/atrium pattern) + subtle
	# wind: the process material drifts +x as well as down.
	var petals := GPUParticles3D.new()
	petals.name = "TunnelPetals"
	petals.amount = 45 if GameSettings.fps_120_active() else 90
	petals.lifetime = 9.0
	petals.preprocess = 9.0
	petals.explosiveness = 0.0
	petals.randomness = 0.6
	petals.emitting = true
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.35, -1, 0.1)
	mat.spread = 35.0
	mat.initial_velocity_min = 0.25
	mat.initial_velocity_max = 0.6
	mat.gravity = Vector3(0.12, -0.25, 0)
	mat.damping_min = 0.0
	mat.damping_max = 0.2
	mat.scale_min = 0.05
	mat.scale_max = 0.11
	mat.color = Color("ffb7d5")
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.01, 0.08)
	var draw_mat := StandardMaterial3D.new()
	draw_mat.albedo_color = Color("ffb7d5")
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = draw_mat
	petals.draw_pass_1 = box
	petals.process_material = mat
	petals.position = Vector3(0, 4.0, -22)
	petals.visibility_aabb = AABB(Vector3(-5, -4.5, -11), Vector3(10, 9, 22))
	room.add_child(petals)
	# Soft pink lighting: 3 warm-pink lights down the tunnel.
	for z in [-16.0, -22.0, -28.0]:
		_light(room, Vector3(0, 2.6, z), Color("ffb7d5"), 0.7, 6.0)
	_sign(room, Vector3(0, 3.3, -13.4), "Sakura Tunnel", Color("f4c8d8"))

# --- 5.2 Infinity Mirror Room -----------------------------------------
# FAKE reflections only: metallic low-roughness panels + emissive orb
# rows + dimmer "reflection" discs on the reflective floor. Zero
# ReflectionProbes in this room (and in this whole file).
func _mirror_room() -> void:
	var room := Node3D.new()
	room.name = "MirrorRoom"
	room.add_to_group("mirror_room")
	add_child(room)
	var floor_mat := _mat(Color("14161f"), 0.15, Color(0, 0, 0), 0.0, 0.6)
	var wall_mat := _mat(Color("2a2f45"), 0.7)
	var ceil_mat := _mat(Color("1a1d2e"), 0.8)
	_room_shell(room, -13, -38, 14, 12, "E", -38, floor_mat, wall_mat, ceil_mat)
	# Reflective wall panels (metallic 1.0, roughness 0.08) on the
	# north, west and south walls + one under the ceiling.
	var mirror := _mat(Color("c8d4e0"), 0.08, Color(0, 0, 0), 0.0, 1.0)
	var p_n := _box(room, Vector3(-13, 1.6, -43.82), Vector3(4, 2.5, 0.06), mirror, "mirror_panels")
	var p_w := _box(room, Vector3(-19.82, 1.6, -38), Vector3(0.06, 2.5, 4), mirror, "mirror_panels")
	var p_s := _box(room, Vector3(-13, 1.6, -32.18), Vector3(4, 2.5, 0.06), mirror, "mirror_panels")
	var p_c := _box(room, Vector3(-13, 4.42, -38), Vector3(4, 0.06, 4), mirror, "mirror_panels")
	for p in [p_n, p_w, p_s, p_c]:
		p.add_to_group("mirror_panels")
	# Elegant glowing patterns: thin gold emissive frames around
	# each panel + a gold floor inlay grid.
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.5)
	for at in [Vector3(-13, 2.9, -43.8), Vector3(-13, 0.3, -43.8)]:
		_box(room, at, Vector3(4.2, 0.08, 0.08), gold)
	_box(room, Vector3(-13, 0.05, -38), Vector3(6, 0.04, 0.08), gold)
	_box(room, Vector3(-13, 0.05, -38), Vector3(0.08, 0.04, 8), gold)
	# Repeated light installations: two rows of 5 glowing orbs at
	# y 3.8, each with a dimmer "reflection" disc on the floor below
	# it — the mirrored geometry that sells the infinite depth.
	var orb_mat := _mat(Color("eaf6ff"), 0.3, Color("bfe3ff"), 2.2)
	var orb_dim := _mat(Color("9fc8e8"), 0.4, Color("7fb8e8"), 0.7)
	for row_z in [-36.0, -40.0]:
		for i in 5:
			var x := -17.0 + float(i) * 2.0
			var orb := _sphere(room, Vector3(x, 3.8, row_z), 0.12, orb_mat)
			orb.add_to_group("mirror_lights")
			var disc := _cyl(room, Vector3(x, 0.03, row_z), 0.12, 0.02, orb_dim, 12)
			disc.add_to_group("mirror_lights")
	# Two cool lights only — the orbs carry the look.
	_light(room, Vector3(-13, 3.2, -36), Color("dfefff"), 1.1, 9.0)
	_light(room, Vector3(-13, 3.2, -40), Color("dfefff"), 1.1, 9.0)
	_sign(room, Vector3(-13, 2.9, -37.0), "Infinity Mirror Room", Color("a8d8f0"), "x", 1.0)

# --- 5.3 Underwater Exhibition ----------------------------------------
func _underwater_room() -> void:
	var room := Node3D.new()
	room.name = "UnderwaterRoom"
	room.add_to_group("underwater_room")
	add_child(room)
	var floor_mat := _mat(Color("1a4258"), 0.6)
	var wall_mat := _mat(Color("123a4d"), 0.7)
	var ceil_mat := _mat(Color("0a2030"), 0.8)
	_room_shell(room, -13, -52, 14, 12, "E", -52, floor_mat, wall_mat, ceil_mat)
	# Glass tunnel: a walk-through glass corridor x -15..-11,
	# z -47..-57, glass walls 2.6 m high + glass ceiling. The east
	# glass wall has a gap aligned with the room door (z -52.7..-51.3).
	var glass := _glass_mat(Color(0.7, 0.85, 0.9), 0.25)
	_solid(room, Vector3(-15, 1.3, -52), Vector3(0.1, 2.6, 10), glass)
	_solid(room, Vector3(-11, 1.3, -49.15), Vector3(0.1, 2.6, 3.7), glass)
	_solid(room, Vector3(-11, 1.3, -54.85), Vector3(0.1, 2.6, 3.7), glass)
	_solid(room, Vector3(-11, 2.4, -52), Vector3(0.1, 0.4, 1.4), glass)
	_solid(room, Vector3(-13, 2.65, -52), Vector3(4.1, 0.1, 10.1), glass)
	# Water volumes either side of the tunnel (translucent blue,
	# no collision — the glass keeps the player dry).
	var water := _mat(Color(0.25, 0.62, 0.8), 0.25, Color(0.3, 0.7, 0.9), 0.45)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.25, 0.62, 0.8, 0.35)
	_box(room, Vector3(-17.5, 2.25, -52), Vector3(5, 4.5, 12), water, "underwater_water")
	_box(room, Vector3(-8.5, 2.25, -52), Vector3(5, 4.5, 12), water, "underwater_water")
	# Koi + aquatic wildlife (GDScript fish, japanese_theme pattern):
	# 3 koi west, 2 koi + 1 small blue fish east, slow ellipses.
	var koi_colors := [Color(0.95, 0.45, 0.15), Color(0.95, 0.95, 0.9), Color(0.9, 0.25, 0.2)]
	for i in 5:
		var west := i < 3
		var centre := Vector3(-17.5 if west else -8.5, 1.2, -52)
		var fish := Node3D.new()
		fish.name = "Koi"
		fish.add_to_group("koi_fish")
		room.add_child(fish)
		var col: Color = koi_colors[i % 3] if west else Color(0.35, 0.6, 0.95)
		var body := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.18
		sphere.height = 0.36
		body.mesh = sphere
		# Faint self-glow so the fish read through two layers of
		# glass + water in the dim room.
		body.material_override = _mat(col, 0.6, col, 0.35)
		body.scale = Vector3(1.0, 0.65, 2.0)
		fish.add_child(body)
		_box(fish, Vector3(0, 0, -0.36), Vector3(0.12, 0.02, 0.22), _mat(col, 0.6, col, 0.35))
		_koi.append({"node": fish, "centre": centre, "rx": 1.6 - float(i % 3) * 0.3, "rz": 3.5 - float(i % 2) * 0.8, "speed": 0.12 + float(i) * 0.03, "phase": float(i) * 2.1, "y": 1.2})
	# Aquatic plants: green cones/swaying blades on the room floor
	# in both water volumes, seen through the glass.
	var plant := _mat(Color("1e6b4a"), 0.7)
	var plant_light := _mat(Color("3a9a6a"), 0.7)
	for i in 10:
		var west := i % 2 == 0
		var at := Vector3((-18.8 if west else -7.2) + float(i % 3) * 0.5, 0, -49.0 - float(i / 2) * 1.4)
		var h := 1.0 + float(i % 3) * 0.4
		var blade := _cyl(room, at + Vector3(0, h * 0.5, 0), 0.07, h, plant if i % 2 == 0 else plant_light, 6)
		blade.rotation.z = 0.12 * float((i % 3) - 1)
	# Water caustics, faked: emissive strips on the tunnel FLOOR
	# whose glow pulses in _process (no shader, no real caustics).
	# Floor-level, so they read as light patterns on the ground
	# rather than fluorescent tubes on the ceiling.
	var caustic_mat := _mat(Color("4fd8e8"), 0.2, Color("4fd8e8"), 0.8)
	for i in 4:
		var strip := _box(room, Vector3(-13.55 + float(i % 2) * 1.1, 0.04, -49.5 - float(i) * 1.8), Vector3(0.8, 0.04, 0.3), caustic_mat)
		strip.add_to_group("underwater_caustics")
		_caustics.append({"mat": caustic_mat, "phase": float(i) * 1.7})
	# Gentle bubbles rising in both water volumes.
	for x in [-17.5, -8.5]:
		var bubbles := GPUParticles3D.new()
		bubbles.name = "Bubbles"
		bubbles.amount = 20
		bubbles.lifetime = 6.0
		bubbles.preprocess = 6.0
		bubbles.explosiveness = 0.0
		bubbles.randomness = 0.8
		bubbles.emitting = true
		var bm := ParticleProcessMaterial.new()
		bm.direction = Vector3(0, 1, 0)
		bm.spread = 15.0
		bm.initial_velocity_min = 0.15
		bm.initial_velocity_max = 0.4
		bm.gravity = Vector3(0, 0.1, 0)
		bm.scale_min = 0.03
		bm.scale_max = 0.07
		bm.color = Color(0.8, 0.95, 1.0)
		var bmesh := SphereMesh.new()
		bmesh.radius = 0.05
		bmesh.height = 0.1
		var bdraw := StandardMaterial3D.new()
		bdraw.albedo_color = Color(0.8, 0.95, 1.0, 0.7)
		bdraw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmesh.material = bdraw
		bubbles.draw_pass_1 = bmesh
		bubbles.process_material = bm
		bubbles.position = Vector3(x, 0.5, -52)
		bubbles.visibility_aabb = AABB(Vector3(-3, -0.5, -6), Vector3(6, 5, 12))
		room.add_child(bubbles)
	# Blue atmospheric lighting: 2 in the water, 2 cyan in the tunnel
	# (the second one so the tunnel's far end is not a black wall).
	_light(room, Vector3(-17.5, 3.2, -52), Color("3fa9c9"), 1.4, 8.0)
	_light(room, Vector3(-8.5, 3.2, -52), Color("3fa9c9"), 1.4, 8.0)
	_light(room, Vector3(-13, 2.2, -52), Color("7fe3f0"), 1.2, 6.0)
	_light(room, Vector3(-13, 2.2, -55.5), Color("7fe3f0"), 0.8, 5.0)
	_sign(room, Vector3(-13, 2.9, -51.0), "Underwater Exhibition", Color("a8d8f0"), "x", 1.0)

# --- 5.4 Ancient Secret Library ---------------------------------------
func _library() -> void:
	var room := Node3D.new()
	room.name = "SecretLibrary"
	room.add_to_group("secret_library")
	add_child(room)
	var floor_mat := _mat(Color("6b4a2a"), 0.8)
	var wall_mat := _mat(Color("4a3220"), 0.85)
	var ceil_mat := _mat(Color("3a2a1a"), 0.9)
	# North wall carries an extra 1.2 m gap (x 12.4..13.6) — the
	# concealed doorway, covered by the sliding bookshelf.
	_room_shell(room, 13, -38, 14, 12, "W", -38, floor_mat, wall_mat, ceil_mat, Vector2(12.4, 13.6))
	# Tall wooden bookshelves (3.4 m): open frames with book rows.
	# West wall keeps the door gap (z -38.7..-37.3) clear; east wall
	# keeps the north-east corner clear for the slid-open bookshelf.
	var wood := _mat(Color("5a3d22"), 0.85)
	var wood_dark := _mat(Color("3d2812"), 0.9)
	var spine_colors := [Color("8a2f24"), Color("1f2a52"), Color("2e6b4a"), Color("d4af37"), Color("5a3d22"), Color("6b2a5a")]
	var shelf_spots: Array = [
		[Vector3(6.6, 0, -34.2), 0.0, 0.0], [Vector3(6.6, 0, -41.8), 0.0, 0.0],
		[Vector3(9.0, 0, -32.6), 1.0, 1.0], [Vector3(12.0, 0, -32.6), 1.0, 1.0], [Vector3(15.0, 0, -32.6), 1.0, 1.0],
		[Vector3(19.4, 0, -34.2), 0.0, 1.0], [Vector3(19.4, 0, -40.5), 0.0, 1.0],
	]
	for s in shelf_spots:
		_bookshelf(room, s[0], float(s[1]), wood, wood_dark, spine_colors, float(s[2]))
	# Ancient scrolls: rolled paper cylinders on a reading table.
	var paper := _mat(Color("efe6d4"), 0.9)
	var table := Vector3(13, 0, -35.5)
	_box(room, table + Vector3(0, 0.4, 0), Vector3(2.0, 0.08, 1.0), wood)
	for x in [-0.8, 0.8]:
		_box(room, table + Vector3(x, 0.2, 0), Vector3(0.08, 0.4, 0.8), wood_dark)
	for i in 3:
		var at := table + Vector3(-0.6 + float(i) * 0.6, 0.52, -0.2 + float(i % 2) * 0.4)
		var roll := _cyl(room, at, 0.07, 0.7, paper, 10)
		roll.rotation.z = PI * 0.5
		roll.rotation.y = 0.3 * float(i)
	# Ladders leaning on the west and east shelves.
	for at in [Vector3(7.0, 0, -34.2), Vector3(19.0, 0, -40.5)]:
		var ladder := Node3D.new()
		ladder.name = "LibraryLadder"
		ladder.add_to_group("library_ladders")
		ladder.position = at
		ladder.rotation.z = 0.18
		room.add_child(ladder)
		for side in [-0.25, 0.25]:
			_box(ladder, Vector3(side, 1.6, 0), Vector3(0.06, 3.2, 0.06), wood_dark)
		for i in 6:
			_box(ladder, Vector3(0, 0.35 + float(i) * 0.5, 0), Vector3(0.5, 0.05, 0.05), wood)
	# Rare artifacts on pedestals — DISPLAY ONLY (Phase 6 owns
	# collectibles/inventory; nothing here is pickable).
	var stone := _mat(Color("8a8580"), 0.9)
	var gold := _mat(Color("d4af37"), 0.35, Color("ffdf80"), 0.6)
	var crystal := _mat(Color("7fe3f0"), 0.15, Color("4fd8e8"), 0.9)
	var artifact_spots: Array = [
		[Vector3(11, 0, -38), "vase"], [Vector3(13, 0, -40), "crystal"], [Vector3(15, 0, -38), "scroll"],
	]
	for a in artifact_spots:
		var at: Vector3 = a[0]
		_solid(room, at + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6), stone)
		if a[1] == "vase":
			_cyl(room, at + Vector3(0, 1.25, 0), 0.16, 0.5, gold, 12)
			_cyl(room, at + Vector3(0, 1.52, 0), 0.09, 0.08, gold, 12)
		elif a[1] == "crystal":
			var shard := _cyl(room, at + Vector3(0, 1.35, 0), 0.14, 0.7, crystal, 6)
			shard.rotation.z = 0.15
		else:
			var roll := _cyl(room, at + Vector3(0, 1.15, 0), 0.07, 0.7, paper, 10)
			roll.rotation.z = PI * 0.5
	# Warm lighting: 3 warm lights + 1 spot over the pedestals.
	_light(room, Vector3(9, 3.4, -35), Color("ffd9a0"), 0.8, 7.0)
	_light(room, Vector3(17, 3.4, -41), Color("ffd9a0"), 0.8, 7.0)
	_light(room, Vector3(13, 3.4, -38), Color("ffd9a0"), 0.7, 7.0)
	var spot := SpotLight3D.new()
	spot.position = Vector3(13, 4.2, -39)
	spot.rotation.x = -PI * 0.5
	spot.light_color = Color("ffe8c0")
	spot.light_energy = 1.2
	spot.spot_range = 8.0
	spot.spot_angle = 30.0
	room.add_child(spot)
	_sign(room, Vector3(13, 2.9, -36.0), "Ancient Secret Library", Color("f4d58d"), "x", -1.0)
	# The concealed room + sliding bookshelf (built last, on top).
	_concealed_room(room)
	_sliding_bookshelf(room)

# One tall shelf unit. `along_x == 1` means the unit runs along x
# (against a north/south wall); otherwise along z. The carcass is an
# open frame; a single invisible collider keeps it solid.
# `flip == 1` turns the unit 180° so its books face the room instead
# of the wall (east and south shelves, whose backs would otherwise
# face the room).
func _bookshelf(room: Node3D, at: Vector3, along_x: float, wood: Material, wood_dark: Material, spine_colors: Array, flip := 0.0) -> void:
	var shelf := Node3D.new()
	shelf.name = "LibraryShelf"
	shelf.position = at
	shelf.add_to_group("library_shelves")
	room.add_child(shelf)
	if flip > 0.5:
		shelf.rotation.y = PI
	var w := 2.2
	var d := 0.6
	# Back panel + side posts + top.
	if along_x > 0.5:
		_box(shelf, Vector3(0, 1.7, -d * 0.5 + 0.03), Vector3(w, 3.4, 0.06), wood_dark)
		_collider(shelf, Vector3(0, 1.7, 0), Vector3(w, 3.4, d))
	else:
		_box(shelf, Vector3(-d * 0.5 + 0.03, 1.7, 0), Vector3(0.06, 3.4, w), wood_dark)
		_collider(shelf, Vector3(0, 1.7, 0), Vector3(d, 3.4, w))
	for end in [-1.0, 1.0]:
		if along_x > 0.5:
			_box(shelf, Vector3(end * (w * 0.5 - 0.05), 1.7, 0), Vector3(0.1, 3.4, d), wood)
		else:
			_box(shelf, Vector3(0, 1.7, end * (w * 0.5 - 0.05)), Vector3(d, 3.4, 0.1), wood)
	# 4 boards + book-spine strips + a few individual books per row.
	for r in 4:
		var y := 0.5 + float(r) * 0.75
		if along_x > 0.5:
			_box(shelf, Vector3(0, y, 0), Vector3(w - 0.2, 0.06, d - 0.1), wood)
			_box(shelf, Vector3(0, y + 0.3, 0.05), Vector3(w - 0.3, 0.55, 0.3), _mat(spine_colors[r % spine_colors.size()]))
			for b in 3:
				_box(shelf, Vector3(-0.7 + float(b) * 0.35, y + 0.32, 0.05), Vector3(0.12, 0.6, 0.32), _mat(spine_colors[(r + b + 1) % spine_colors.size()]))
		else:
			_box(shelf, Vector3(0, y, 0), Vector3(d - 0.1, 0.06, w - 0.2), wood)
			_box(shelf, Vector3(0.05, y + 0.3, 0), Vector3(0.3, 0.55, w - 0.3), _mat(spine_colors[r % spine_colors.size()]))
			for b in 3:
				_box(shelf, Vector3(0.05, y + 0.32, -0.7 + float(b) * 0.35), Vector3(0.32, 0.6, 0.12), _mat(spine_colors[(r + b + 1) % spine_colors.size()]))

# The concealed room: a real 4x4 m pocket (x 11..15, z -44..-48)
# behind the library's north wall, with its own floor, walls,
# ceiling and a small hoard. Entered only through the north-wall
# doorway (x 12.4..13.6) when the bookshelf slides aside.
func _concealed_room(room: Node3D) -> void:
	var pocket := Node3D.new()
	pocket.name = "ConcealedRoom"
	pocket.add_to_group("concealed_room")
	room.add_child(pocket)
	var stone := _mat(Color("6e6258"), 0.95)
	var gold := _mat(Color("d4af37"), 0.35, Color("ffdf80"), 0.7)
	_solid(pocket, Vector3(13, -0.15, -46), Vector3(4, 0.3, 4), stone)
	_solid(pocket, Vector3(13, 4.6, -46), Vector3(4, 0.2, 4), stone)
	_solid(pocket, Vector3(11, 2.25, -46), Vector3(0.3, 4.5, 4), stone)
	_solid(pocket, Vector3(15, 2.25, -46), Vector3(0.3, 4.5, 4), stone)
	_solid(pocket, Vector3(13, 2.25, -48), Vector3(4.0, 4.5, 0.3), stone)
	# Hoard: a gold chest + two small artifact pedestals.
	_solid(pocket, Vector3(13, 0.3, -47.2), Vector3(1.0, 0.6, 0.6), gold)
	_box(pocket, Vector3(13, 0.65, -47.2), Vector3(1.0, 0.12, 0.6), _mat(Color("8a2f24"), 0.7))
	_solid(pocket, Vector3(11.8, 0.4, -45.2), Vector3(0.5, 0.8, 0.5), stone)
	_cyl(pocket, Vector3(11.8, 1.05, -45.2), 0.12, 0.5, gold, 8)
	_solid(pocket, Vector3(14.2, 0.4, -45.2), Vector3(0.5, 0.8, 0.5), stone)
	_cyl(pocket, Vector3(14.2, 1.05, -45.2), 0.12, 0.5, _mat(Color("7fe3f0"), 0.15, Color("4fd8e8"), 0.9), 6)
	_light(pocket, Vector3(13, 3.4, -46), Color("ffd9a0"), 1.4, 6.0)
	# Sign above the pocket doorway, SHRUNK (scale 0.45): at full
	# size the billboarded text filled the whole 4 m pocket frame
	# and overlapped the HUD buttons. Small plaque + text, still
	# readable from the pocket entrance, well clear of the doorway.
	_sign(pocket, Vector3(13, 2.75, -44.3), "The Hidden Nook", Color("f4d58d"), "z", -1.0, 0.45)

# The sliding bookshelf: a 4 m shelf unit on the library's north
# wall (x 11..15, z -43.7) that covers the concealed doorway while
# closed and slides 3.2 m east when opened. E near the bookshelf
# toggles it (see _input); set_shelf_open() is the testable API.
func _sliding_bookshelf(room: Node3D) -> void:
	var shelf := Node3D.new()
	shelf.name = "SecretBookshelf"
	shelf.position = Vector3(13, 0, -43.7)
	shelf.add_to_group("secret_bookshelf")
	room.add_child(shelf)
	_shelf = shelf
	var wood := _mat(Color("5a3d22"), 0.85)
	var wood_dark := _mat(Color("3d2812"), 0.9)
	var spine_colors := [Color("8a2f24"), Color("1f2a52"), Color("2e6b4a"), Color("d4af37")]
	# Frame: back panel, sides, top + 4 boards + spine strips.
	_box(shelf, Vector3(0, 1.75, -0.22), Vector3(4.0, 3.5, 0.06), wood_dark)
	for end in [-1.0, 1.0]:
		_box(shelf, Vector3(end * 1.95, 1.75, 0), Vector3(0.1, 3.5, 0.5), wood)
	_box(shelf, Vector3(0, 3.45, 0), Vector3(4.0, 0.1, 0.5), wood)
	for r in 4:
		var y := 0.5 + float(r) * 0.75
		_box(shelf, Vector3(0, y, 0), Vector3(3.8, 0.06, 0.4), wood)
		_box(shelf, Vector3(0, y + 0.3, 0.05), Vector3(3.7, 0.55, 0.3), _mat(spine_colors[r % spine_colors.size()]))
	# The collider rides with the shelf (AnimatableBody3D so the
	# moving hull stays valid while the tween runs).
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.5, 0.5)
	shape.shape = box
	shape.position = Vector3(0, 1.75, 0)
	body.add_child(shape)
	shelf.add_child(body)

func is_shelf_open() -> bool:
	return _shelf_open

## Phase 6 — the fixed interaction point for the prompt + E
## range: the concealed doorway (the shelf slides away from it
## when open, so measuring to the moving shelf would strand the
## prompt — "E Close bookshelf" must work from the doorway).
## z -43.3: 0.15 m in FRONT of the closed shelf's south face
## (collider z -43.95..-43.45). An aim inside the shelf would
## make the LOS ray hit the shelf face and kill the prompt.
func shelf_aim_point() -> Vector3:
	if _shelf == null:
		return Vector3(13, 1.5, -43.3)
	return (_shelf.get_parent() as Node3D).to_global(Vector3(13, 1.5, -43.3))

func shelf_closed_x() -> float:
	return 13.0

func shelf_open_x() -> float:
	return 13.0 + SHELF_SLIDE

func set_shelf_open(open: bool, instant := false) -> void:
	if _shelf == null or not is_instance_valid(_shelf):
		return
	_shelf_open = open
	# Phase 6 — first opening puts the concealed room on the
	# teleport map (§7.4). Registers for instant opens too.
	if open and not _shelf_discovered:
		_shelf_discovered = true
		TeleportMap.register_discovered_secret("Hidden Nook", Vector3(13, 0.04, -46))
	if _shelf_tween != null and _shelf_tween.is_valid():
		_shelf_tween.kill()
	_shelf_moving = not instant
	if instant:
		_shelf.position.x = shelf_open_x() if open else shelf_closed_x()
		_shelf_moving = false
		return
	_shelf_tween = create_tween()
	_shelf_tween.tween_property(_shelf, "position:x", shelf_open_x() if open else shelf_closed_x(), SHELF_TWEEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shelf_tween.tween_callback(func() -> void: _shelf_moving = false)

func toggle_shelf() -> void:
	set_shelf_open(not _shelf_open)

func _input(event: InputEvent) -> void:
	# E near the bookshelf slides it (the player script also sees
	# the same KEY_E press, but finds no door/frame/TV/dog there,
	# so it no-ops). Proximity + a closed tween guard only.
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo or key_event.physical_keycode != KEY_E:
		return
	if _shelf == null or not is_instance_valid(_shelf) or _shelf_moving:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	if _player.global_position.distance_to(shelf_aim_point()) > SHELF_INTERACT_RANGE:
		return
	toggle_shelf()

# --- 5.5 Festival Realm -------------------------------------------------
func _festival_room() -> void:
	var room := Node3D.new()
	room.name = "FestivalRealm"
	room.add_to_group("festival_room")
	add_child(room)
	var floor_mat := _mat(Color("7a5a34"), 0.8)
	var wall_mat := _mat(Color("8a2f24"), 0.75)
	var ceil_mat := _mat(Color("2a1a12"), 0.9)
	# 10 m deep (z -48..-58): the concealed room occupies z -44..-48
	# behind this room, and its south wall (z -48) fills the z1 gap
	# x 11..15 exactly, so the pocket stays whole and sealed from
	# this side. Door on the west wall (x 6) at z -52.
	_room_shell(room, 13, -53, 14, 10, "W", -52, floor_mat, wall_mat, ceil_mat, Vector2.ZERO, Vector2(11, 15))
	# Lanterns: real Phase 1 GLBs (chochin red + hanging), with a
	# GDScript paper-lantern fallback if a GLB is ever missing.
	# The middle north-row chochin sits at z -48.2, not -49.2: at
	# -49.2 it hung directly in front of the "Festival Realm"
	# sign from the entrance and blocked the "a" ("Rea•lm").
	var glow_paper := _mat(Color("ff6b5e"), 0.6, Color("ff8a7a"), 1.2)
	var dark := _mat(Color("1c1a18"), 0.6)
	var lantern_spots: Array = [
		[Vector3(9.5, 2.9, -49.2), "chochin"], [Vector3(13, 2.9, -48.2), "chochin"],
		[Vector3(16.5, 2.9, -49.2), "chochin"], [Vector3(11, 2.9, -54.5), "chochin"],
		[Vector3(15, 2.9, -54.5), "chochin"], [Vector3(13, 2.9, -51.5), "chochin"],
		[Vector3(7.5, 2.6, -49.0), "hanging"], [Vector3(18.5, 2.6, -49.0), "hanging"],
		[Vector3(7.5, 2.6, -56.5), "hanging"], [Vector3(18.5, 2.6, -56.5), "hanging"],
	]
	var lights_placed := 0
	for spec in lantern_spots:
		var at: Vector3 = spec[0]
		var kind: String = spec[1]
		var lantern := Node3D.new()
		lantern.name = "FestivalLantern"
		lantern.position = at
		lantern.add_to_group("festival_lanterns")
		room.add_child(lantern)
		var model: Node3D = null
		if kind == "chochin":
			model = _load_model(CHOCHIN_GLB)
			if model != null:
				model.scale = Vector3.ONE * 0.7
		else:
			model = _load_model(HANGING_LANTERN_GLB)
		if model != null:
			lantern.add_child(model)
		else:
			# GDScript fallback: red paper globe + dark caps.
			_sphere(lantern, Vector3.ZERO, 0.28, glow_paper)
			_cyl(lantern, Vector3(0, 0.3, 0), 0.1, 0.08, dark, 8)
			_cyl(lantern, Vector3(0, -0.3, 0), 0.1, 0.08, dark, 8)
		# Cord up to the ceiling.
		var cord_len := 4.5 - (at.y + 0.26)
		if cord_len > 0.05:
			_cyl(lantern, Vector3(0, 0.26 + cord_len * 0.5, 0), 0.012, cord_len, dark)
		# Only 3 lanterns carry a real light; the rest glow by
		# emission so the room stays cheap.
		if kind == "chochin" and lights_placed < 3:
			_light(lantern, Vector3.ZERO, Color(1.0, 0.72, 0.42), 0.9, 6.0)
			lights_placed += 1
	# Food stalls as environmental props: counter + striped awning
	# + posts + goods (dango skewers, takoyaki tray). GDScript only.
	var stall_spots: Array = [Vector3(9.5, 0, -49.6), Vector3(13, 0, -49.6), Vector3(16.5, 0, -49.6)]
	for at in stall_spots:
		_food_stall(room, at, wood_mat(), glow_paper)
	# Decorative paper ornaments: strings of red/white/gold
	# diamonds across the ceiling.
	var ornament_colors := [Color("c0392b"), Color("f4f0e6"), Color("d4af37")]
	for s in 4:
		var z := -49.5 - float(s) * 2.0
		_box(room, Vector3(13, 3.6, z), Vector3(11, 0.03, 0.03), dark)
		for i in 6:
			var x := 8.5 + float(i) * 1.8
			var orn := _box(room, Vector3(x, 3.35, z), Vector3(0.18, 0.18, 0.02), _mat(ornament_colors[(s + i) % 3], 0.7))
			orn.rotation.z = PI * 0.25
			orn.rotation.y = 0.4 * float(i % 2)
	# Beautiful evening lighting: warm orange, low and golden.
	_light(room, Vector3(10, 3.0, -50), Color("ff9a4d"), 0.9, 8.0)
	_light(room, Vector3(16, 3.0, -54), Color("ff9a4d"), 0.9, 8.0)
	_light(room, Vector3(13, 3.0, -52), Color("ffd9a0"), 0.7, 9.0)
	_sign(room, Vector3(13, 2.9, -50.0), "Festival Realm", Color("ff9a4d"), "x", -1.0)

func wood_mat() -> StandardMaterial3D:
	return _mat(Color("5a3d22"), 0.85)

func _food_stall(room: Node3D, at: Vector3, wood: Material, glow_paper: Material) -> void:
	var stall := Node3D.new()
	stall.name = "FoodStall"
	stall.position = at
	stall.add_to_group("festival_stalls")
	room.add_child(stall)
	# Counter (solid) + side posts.
	_solid(stall, Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 0.8), wood)
	for side in [-0.85, 0.85]:
		_box(stall, Vector3(side, 1.6, -0.3), Vector3(0.08, 2.2, 0.08), wood)
	# Striped awning: alternating red/white slanted panels.
	var white := _mat(Color("f4f0e6"), 0.85)
	for i in 5:
		var panel := _box(stall, Vector3(-0.8 + float(i) * 0.4, 2.25, 0), Vector3(0.4, 0.05, 1.1), glow_paper if i % 2 == 0 else white)
		panel.rotation.x = 0.35
	# Goods: a tray of takoyaki (brown spheres) + dango skewers.
	var tray := _mat(Color("3d2812"), 0.9)
	_box(stall, Vector3(-0.45, 1.05, 0), Vector3(0.7, 0.06, 0.5), tray)
	for i in 6:
		_sphere(stall, Vector3(-0.7 + float(i % 3) * 0.25, 1.12, -0.12 + float(i / 3) * 0.24), 0.06, _mat(Color("8a5a2a"), 0.8))
	for i in 3:
		var stick := _cyl(stall, Vector3(0.45, 1.15, -0.2 + float(i) * 0.2), 0.015, 0.4, _mat(Color("d8c8a8"), 0.9), 6)
		stick.rotation.x = PI * 0.5
		for j in 3:
			_sphere(stall, Vector3(0.45, 1.18, -0.2 + float(i) * 0.2 + (float(j) - 1.0) * 0.09), 0.045, _mat([Color("f4f0e6"), Color("e8a0b8"), Color("2e8b6a")][j], 0.7))

# --- 5.6 Mountain Observation Room ------------------------------------
func _mountain_room() -> void:
	var room := Node3D.new()
	room.name = "MountainRoom"
	room.add_to_group("mountain_room")
	add_child(room)
	var floor_mat := _mat(Color("6b5a44"), 0.85)
	var wall_mat := _mat(Color("4a3a28"), 0.85)
	var ceil_mat := _mat(Color("3a2f22"), 0.9)
	# Shell with the door on the north wall (z -58, centre x 0).
	# The south wall (z -70) is panoramic glass — built by hand
	# below, so the shell's south wall must not exist. Build the
	# shell with door N and then replace the south wall: the shell
	# always builds all four walls, so instead build this room's
	# shell manually here (floor + ceiling + N/E/W walls only).
	_slab(room, 0, -64, 12, 12, -0.15, 0.3, floor_mat)
	_slab(room, 0, -64, 12, 12, WALL_H + 0.1, 0.2, ceil_mat)
	_wall_run_x(room, -58, -6, 6, [[-0.7, 0.7]], wall_mat)
	_wall_run_z(room, -6, -70, -58, [], wall_mat)
	_wall_run_z(room, 6, -70, -58, [], wall_mat)
	# Panoramic south windows: sill (y 0..0.8) + header (y 3.6..4.5)
	# + pillars, with three big glass panes between them.
	_solid(room, Vector3(0, 0.4, -70), Vector3(12, 0.8, WALL_T), wall_mat)
	_solid(room, Vector3(0, 4.05, -70), Vector3(12, 0.9, WALL_T), wall_mat)
	for x in [-5.7, -2.0, 2.0, 5.7]:
		_solid(room, Vector3(x, 2.2, -70), Vector3(0.6, 2.8, WALL_T), wall_mat)
	var glass := _glass_mat(Color(0.75, 0.88, 0.95), 0.22)
	for spec in [[-3.85, 3.1], [0.0, 3.4], [3.85, 3.1]]:
		_solid(room, Vector3(spec[0], 2.2, -70), Vector3(spec[1], 2.8, 0.1), glass)
	# --- Fuji vista (Phase 6 restore, Pro 2026-11-29) ----------------
	# The old layered vista (3 far peaks + 5 foothills + 3 waterfall
	# ribbons + 6 clouds) is GONE by Pro's order: "mountain view room
	# ki window se random mountain nahi dikhne chahiye, waha se Mount
	# Fuji aur train jaati hui dikhani chahiye, baaki sab clean kardo".
	# ONE mountain only: the real Fuji GLB, very far out on the
	# horizon, and ONE faint cloud. The train runs on a low viaduct
	# in the mid-ground, below the Fuji's snow line, so the snow cap
	# stays visible above it at all times.
	# Distant ground: a flat muted plane (top y -1.0) from just past
	# the south wall to beyond the Fuji tile. Under the real
	# WoodlandGround (y -0.18, ends z -185) it is hidden; past z -185
	# it IS the ground, and it buries the Fuji tile's slab edge so
	# only the cone shows.
	_box(room, Vector3(0, -1.1, -446), Vector3(640, 0.2, 748), _mat(Color("55604f"), 1.0), "vista_ground")
	_build_fuji(room)
	_build_track(room)
	_train = _build_train(room)
	# ONE faint cloud, high above the summit (never in front of the
	# cone): it drifts slowly east like the old clouds did.
	var cloud_mat := _mat(Color("f4f6f8"), 0.95)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.albedo_color = Color(0.96, 0.97, 0.98, 0.45)
	var cloud := Node3D.new()
	cloud.name = "Cloud"
	cloud.position = Vector3(-40, 32, -300)
	cloud.add_to_group("mountain_clouds")
	room.add_child(cloud)
	_sphere(cloud, Vector3(0, 0, 0), 4.0, cloud_mat, 0.5)
	_sphere(cloud, Vector3(3.5, 0.5, 0.8), 2.8, cloud_mat, 0.5)
	_sphere(cloud, Vector3(-3.5, 0.2, -0.5), 2.5, cloud_mat, 0.5)
	_clouds.append({"node": cloud, "base_x": cloud.position.x, "speed": 0.25, "phase": 0.0})
	# Sunrise/sunset state: one local OmniLight + a sky-tint panel
	# above the windows, cycled slowly in _process. The GLOBAL sun
	# is never touched (full day/night is Phase 7).
	_cycle_light = _light(room, Vector3(0, 3.4, -64), Color("ffb36b"), 0.9, 10.0)
	_cycle_panel_mat = _mat(Color("ffb36b"), 0.6, Color("ffb36b"), 0.8)
	# Thin glow strip tucked just under the ceiling, so it reads as
	# a sky tint rather than a beam across the windows.
	_box(room, Vector3(0, 4.28, -69.8), Vector3(11, 0.35, 0.06), _cycle_panel_mat)
	# A low viewing bench + a telescope-style sighting tube (prop)
	# on a floor stand, so it does not float.
	_solid(room, Vector3(-3.5, 0.25, -62), Vector3(2.0, 0.5, 0.6), _mat(Color("5a3d22"), 0.85))
	_cyl(room, Vector3(3.5, 0.55, -66), 0.06, 1.1, _mat(Color("3d2812"), 0.9), 8)
	_cyl(room, Vector3(3.5, 1.2, -66), 0.12, 1.2, _mat(Color("2a2f45"), 0.4, Color(0, 0, 0), 0.0, 0.8), 12).rotation.x = PI * 0.5 - 0.15
	_light(room, Vector3(0, 3.2, -60), Color("ffe8c0"), 0.6, 8.0)
	_sign(room, Vector3(0, 2.9, -59.0), "Mountain Observation", Color("f4d58d"))

# --- Mount Fuji (real GLB) -------------------------------------------
# "Mount Fuji Volcano Crater with Snow - Japan" by Nate Loper,
# CC BY 4.0 (see docs/JAPANESE_GRAPHICS.md §4). A Google-Earth
# terrain tile: a rectangular slab with the cone rising from it.
# Measured on import (Godot Y-up, after the scene's own -90° X
# rotation): X -5362..5032, Y -864..1496, Z -4132..4734; peak at
# FUJI_PEAK_LOCAL. The tile's highest edge (+125.9) is sunk to the
# vista-plane level (y -1.0) so the slab edge never shows — only
# the cone rises out of the distant ground. NO Y-rotation: the +Z
# face is the snowy face (verified by renders), and the room looks
# at the Fuji from the north (+Z side). From the room's viewing
# spot (0, 1.7, -60) the peak sits ~540 m out at ~5.1 deg
# elevation — a VERY distant landmark, well under the window-top
# ray (~11 deg), with sky above it and on both sides. (First try
# at z -430 filled the glass edge-to-edge and read as a nearby
# hill; the cone's photographic snow also streaks lower than the
# 50% snow line, so the train's track moved out with the Fuji to
# keep the train clearly below the snow.)
func _build_fuji(room: Node3D) -> Node3D:
	var fuji := Node3D.new()
	fuji.name = "Fuji"
	fuji.position = FUJI_POS
	fuji.add_to_group("mountain_fuji")
	room.add_child(fuji)
	var inst := _load_model(FUJI_GLB)
	if inst == null:
		push_error("SpecialRooms: Fuji GLB missing: %s" % FUJI_GLB)
		return fuji
	inst.scale = Vector3.ONE * FUJI_SCALE
	# Centre the PEAK on the group's axis (x/z only; the group's
	# y already sinks the tile).
	inst.position = Vector3(-FUJI_PEAK_LOCAL.x, 0, -FUJI_PEAK_LOCAL.z) * FUJI_SCALE
	fuji.add_child(inst)
	return fuji

# --- Railway viaduct (mid-ground, z -200) ----------------------------
# The WoodlandGround rises to ~2-2.8 m out here, so the line runs
# on a low viaduct (deck top y 3.45) instead of at grade — the deck
# clears the highest ground along its whole run. The train on it
# tops out at y ~5.8, i.e. ~1.7 deg elevation from the room — well
# below the Fuji's snow line (~2.4 deg), so the snow cap is never
# covered. Deck + rails + pillars are static; the train moves.
func _build_track(room: Node3D) -> void:
	var deck_mat := _mat(Color("4a4440"), 0.95)
	var steel := _mat(Color("8a8f94"), 0.4, Color(0, 0, 0), 0.0, 0.6)
	var concrete := _mat(Color("6a655e"), 0.95)
	_box(room, Vector3(0, 3.2, TRAIN_TRACK_Z), Vector3(320, 0.5, 3.2), deck_mat, "mountain_track")
	for dz in [-0.75, 0.75]:
		_box(room, Vector3(0, 3.49, TRAIN_TRACK_Z + dz), Vector3(320, 0.08, 0.12), steel, "mountain_track")
	for x in [-140.0, -100.0, -60.0, -20.0, 20.0, 60.0, 100.0, 140.0]:
		_box(room, Vector3(x, 1.02, TRAIN_TRACK_Z), Vector3(1.2, 3.85, 1.6), concrete, "mountain_track")

# --- Passing train (Shinkansen-style, GDScript-built) -----------------
# 3 long white cars + blue stripe + dark window band + streamlined
# nose, ~32 m long. Cars are near-real Shinkansen proportions
# (3.0 m tall, 10 m long) so the train still reads as a train from
# the room's normal viewing spot 140 m away — the first 4-short-car
# version read as a thin stripe at that distance. It crosses the
# window view west -> east once per TRAIN_PERIOD, taking TRAIN_PASS
# seconds, then a clear gap until the next pass — never a constant
# stream. Position is a pure function of time (train_x_at /
# train_visible_at) so tests and render poses can set it exactly;
# _process just advances _train_t.
func _build_train(room: Node3D) -> Node3D:
	var train := Node3D.new()
	train.name = "MountainTrain"
	train.position = Vector3(-TRAIN_RANGE, TRAIN_FLOOR_Y, TRAIN_TRACK_Z)
	train.add_to_group("mountain_train")
	room.add_child(train)
	var body_mat := _mat(Color("f2f4f6"), 0.5)
	var stripe_mat := _mat(Color("1f5fa8"), 0.5)
	var window_mat := _mat(Color("1c2733"), 0.25, Color(0, 0, 0), 0.0, 0.6)
	var roof_mat := _mat(Color("c8ccd0"), 0.6)
	for i in 3:
		var cx := 10.0 - float(i) * 10.0
		_box(train, Vector3(cx, 1.5, 0), Vector3(10.0, 3.0, 2.8), body_mat, "mountain_train_car")
		_box(train, Vector3(cx, 1.9, 0), Vector3(9.96, 1.0, 2.84), window_mat, "mountain_train_car")
		_box(train, Vector3(cx, 0.75, 0), Vector3(9.96, 0.6, 2.84), stripe_mat, "mountain_train_car")
		_box(train, Vector3(cx, 3.06, 0), Vector3(9.8, 0.12, 2.4), roof_mat, "mountain_train_car")
	# Streamlined nose on the lead (+X) car: an 8-sided cone laid
	# on its side, apex forward.
	var nose := _cone(train, Vector3(16.25, 1.5, 0), 1.4, 2.5, body_mat, 8)
	nose.rotation.z = -PI / 2.0
	train.visible = false
	return train

## Fuji geometry helpers (world Y; measured model data, see _build_fuji).
func fuji_peak_y() -> float:
	return FUJI_POS.y + FUJI_SCALE * FUJI_PEAK_LOCAL.y

func fuji_snow_line_y() -> float:
	var peak := fuji_peak_y()
	return peak - FUJI_SNOW_FRACTION * (peak - VISTA_PLANE_Y)

## Train timing: pure functions of elapsed seconds, so tests and
## render poses can place the train exactly.
func train_visible_at(t: float) -> bool:
	return fmod(t, TRAIN_PERIOD) < TRAIN_PASS

func train_x_at(t: float) -> float:
	if not train_visible_at(t):
		return NAN
	return lerpf(-TRAIN_RANGE, TRAIN_RANGE, fmod(t, TRAIN_PERIOD) / TRAIN_PASS)

## Debug/pose hook: jump the train to time t (tests + renders).
func set_train_time(t: float) -> void:
	_train_t = t
	_update_train()

func _update_train() -> void:
	if _train == null:
		return
	_train.visible = train_visible_at(_train_t)
	if _train.visible:
		_train.position.x = train_x_at(_train_t)

# Sunrise -> day -> sunset -> dusk, from _cycle_t in [0, 1).
func cycle_phase_name() -> String:
	if _cycle_t < 0.25:
		return "sunrise"
	if _cycle_t < 0.5:
		return "day"
	if _cycle_t < 0.75:
		return "sunset"
	return "dusk"


func _apply_cycle() -> void:
	if _cycle_light == null or _cycle_panel_mat == null:
		return
	var col := Color("ffb36b")
	var energy := 0.9
	match cycle_phase_name():
		"sunrise":
			col = Color("ffb36b")
			energy = 0.9
		"day":
			col = Color("fff2d8")
			energy = 1.1
		"sunset":
			col = Color("ff7a3d")
			energy = 1.0
		"dusk":
			col = Color("8a7fd8")
			energy = 0.6
	_cycle_light.light_color = col
	_cycle_light.light_energy = energy
	_cycle_panel_mat.albedo_color = col
	_cycle_panel_mat.emission = col

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# Koi: slow ellipses in the underwater room.
	for k in _koi:
		var node: Node3D = k.node
		if not is_instance_valid(node):
			continue
		var a: float = k.phase + t * k.speed
		node.position = Vector3(k.centre.x + cos(a) * k.rx, k.y, k.centre.z + sin(a) * k.rz)
		node.rotation.y = -a
	# Caustics: gentle pulse of the emissive strips.
	for c in _caustics:
		var m: StandardMaterial3D = c.mat
		m.emission_energy_multiplier = 0.5 + 0.4 * sin(t * 0.9 + float(c.phase))
	# Clouds: slow drift east, wrapping across the window view.
	for cl in _clouds:
		var node: Node3D = cl.node
		if not is_instance_valid(node):
			continue
		var x: float = float(cl.base_x) + sin(t * 0.05 * float(cl.speed) + float(cl.phase)) * 12.0
		node.position.x = x
	# Mountain room day cycle (local lights only).
	if _cycle_light != null:
		_cycle_t = fmod(_cycle_t + delta / CYCLE_SECONDS, 1.0)
		_apply_cycle()
	# Mountain train: advance the loop clock.
	_train_t += delta
	_update_train()
