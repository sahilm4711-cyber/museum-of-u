extends Node3D
## Eternal Gate (Phase 2, Eternal Sakura Realm §4.1).
##
## The monumental entrance to the museum, OUTSIDE the front door on the
## entry grounds (wing-local coords, z < 0 is south of the entrance):
## - a grand vermilion torii, bigger than the entrance-hall torii, with
##   gold caps, standing on a low stone platform;
## - large stone stairs up the front of the platform (visual steps over
##   a smooth ramp collider, so the player glides up) and a gentle ramp
##   down the back to the museum door — the walking path stays clear;
## - a beautiful central stone pathway from the gate to the door, with
##   water channels flanking it;
## - glowing stone lanterns flanking the path;
## - floating sakura petals drifting over the whole entry (GPUParticles3D);
## - a massive fantasy cherry tree behind the gate, visible from the
##   entrance door — the same konta-johanna cherry GLB as Phase 1,
##   scaled up, with a glowing root ring;
## - mountains in the distance (dark midnight-blue silhouettes on the
##   horizon, ~120 m out, clearly a backdrop, not a wall);
## - floating islands above the museum (three small designed islands, each
##   with a tiny tree and a lantern, bobbing gently — never above the
##   walkway, never blocking a door or the teleport landing points).
##
## Everything is GDScript-built except the hero tree and the lantern
## models (licence-clean Phase 1 GLBs). No collision on the islands,
## mountains or petals; the platform/stairs/ramps have real collision
## (StaticBody3D) so the player can walk the gate route. The gate,
## tree, islands and mountains repeat per wing, like everything else
## in the museum (each wing is its own copy).
##
## Single spawn hook: EternalGate.install(wing, plan), called by
## gallery_builder.build(). Single enable point: ENABLED below.

const ENABLED := true
const CHERRY_GLB := "res://assets/models/japanese/cherry-tree-konta-johanna.glb"
const STONE_LAMP_GLB := "res://assets/models/japanese/japanese-stone-lamp-flopsi.glb"

## The gate stands on the entry path, 8 m south of the front door.
const GATE_POS := Vector3(0, 0, -8)
## Hero tree behind the gate, on the entry axis — seen from the door.
const TREE_POS := Vector3(0, 0, -16)
## Floating islands hover high above the roofline, clear of the walkway.
const ISLAND_SPOTS: Array[Vector3] = [
	Vector3(-14, 11, -14),
	Vector3(10, 13, -20),
	Vector3(0, 15, -28),
]
## Distant mountain ring (backdrop only).
const MOUNTAIN_SPOTS: Array[Vector3] = [
	Vector3(-90, 0, -110),
	Vector3(-30, 0, -130),
	Vector3(40, 0, -120),
	Vector3(100, 0, -100),
	Vector3(-120, 0, -60),
	Vector3(120, 0, -50),
]

var _bobbers: Array = []
## Self-assembling reveal (threejs-architecture-effects, MIT): the
## floating islands rise into place the first time the player comes
## within range — one shared progress value, a short travel distance.
## No alpha-fading, no whole-storey scaling. One-way.
var _reveal := 0.0
var _reveal_started := false
var _player: Node3D = null

const REVEAL_RANGE := 20.0
const ISLAND_DROP := 1.0

static func install(wing: Node3D, _plan: RefCounted) -> void:
	if not ENABLED:
		return
	var gate := new()
	gate.name = "EternalGate"
	gate.add_to_group("eternal_gate")
	wing.add_child(gate)
	gate._build()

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

## A solid box the player can stand/walk on.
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

## A smooth sloped ramp the player walks up (visual steps sit on it).
## `rise` is the height change from the -Z end to the +Z end; a
## positive X-rotation tilts +Z DOWN, so the rotation is -atan2(rise, z).
func _ramp(parent: Node3D, at: Vector3, size: Vector3, rise: float, mat: Material) -> MeshInstance3D:
	var instance := _box(parent, at, size, mat)
	# Tilt the visual box to the slope; the collider matches it.
	var angle := atan2(rise, size.z)
	instance.rotation.x = -angle
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	instance.add_child(body)
	return instance

static func _load_model(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("EternalGate: model missing: %s" % path)
		return null
	var scene: PackedScene = load(path)
	if scene == null:
		push_warning("EternalGate: model did not load: %s" % path)
		return null
	return scene.instantiate() as Node3D

func _build() -> void:
	_platform_and_stairs()
	_grand_torii()
	_pathway_and_water()
	_lanterns()
	_hero_tree()
	_petals()
	_mountains()
	_islands()

func _platform_and_stairs() -> void:
	var stone := _mat(Color("8a8580"), 0.9)
	var stone_dark := _mat(Color("6e6963"), 0.9)
	# Low platform under the gate (0.3 m high, 10 x 6 m).
	_solid(self, GATE_POS + Vector3(0, 0.15, 0), Vector3(10, 0.3, 6), stone)
	# Front stairs (south face): 3 visual steps over a smooth ramp.
	# The ramp spans z -12.5 (ground) to -11 (platform top); the steps
	# ascend toward the platform so their tops sit just proud of it.
	# Ramp centre y 0.091 puts the ramp's TOP surface flush (0 at the
	# bottom, 0.30 at the platform) — the 0.12-thick box's surface sits
	# 0.06 above its centre, so centre 0.15 would leave a 6 cm lip.
	var ramp_z := GATE_POS.z - 3.0 - 0.75
	_ramp(self, Vector3(0, 0.091, ramp_z), Vector3(6, 0.12, 1.5), 0.3, stone_dark)
	for i in 3:
		_box(self, Vector3(0, 0.05 + float(i) * 0.1, GATE_POS.z - 4.5 + 0.25 + float(i) * 0.5), Vector3(6, 0.1, 0.5), stone_dark)
	# Back ramp (north face) down to the museum door path. Same flush
	# centre y as the front ramp (top surface 0.30 at the platform,
	# 0 at the path).
	_ramp(self, Vector3(0, 0.091, GATE_POS.z + 3.0 + 0.75), Vector3(6, 0.12, 1.5), -0.3, stone_dark)

func _grand_torii() -> void:
	# Bigger than the entrance-hall torii (3.2 m): 5.6 m tall, 7 m wide.
	var vermilion := _mat(Color("c0392b"), 0.7)
	var black := _mat(Color("1c1a18"), 0.6)
	var gold := _mat(Color("d4af37"), 0.35, Color("ffdf80"), 0.6)
	var base := GATE_POS + Vector3(0, 0.3, 0)
	# Pillars.
	for x in [-3.0, 3.0]:
		_cyl(self, base + Vector3(x, 2.8, 0), 0.28, 5.6, vermilion, 16)
		_box(self, base + Vector3(x, 0.1, 0), Vector3(0.8, 0.2, 0.8), black)
		_cyl(self, base + Vector3(x, 5.65, 0), 0.34, 0.18, gold, 16)
	# Top beams (slightly upturned: two boxes, the top one wider).
	_box(self, base + Vector3(0, 5.1, 0), Vector3(7.0, 0.35, 0.5), vermilion)
	_box(self, base + Vector3(0, 5.45, 0), Vector3(7.6, 0.28, 0.55), black)
	# Lower tie beam + centre plaque.
	_box(self, base + Vector3(0, 4.2, 0), Vector3(6.0, 0.3, 0.4), vermilion)
	_box(self, base + Vector3(0, 4.2, 0.28), Vector3(0.9, 0.7, 0.08), gold)

func _pathway_and_water() -> void:
	var slab := _mat(Color("b8ab98"), 0.9)
	var water := _mat(Color("2e6f8e"), 0.15, Color("3fa9c9"), 0.35)
	# Central stone pathway: gate platform to the front door (z -5..0).
	for i in 5:
		var z := -4.5 + float(i) * 1.0
		_box(self, Vector3(0, 0.03, z), Vector3(2.4, 0.06, 0.9), slab)
	# Water channels flanking the path (thin, still, reflective).
	for x in [-2.2, 2.2]:
		_box(self, Vector3(x, 0.05, -2.5), Vector3(0.9, 0.1, 5.0), water)
		# Stone edging around each channel.
		_box(self, Vector3(x - 0.55, 0.06, -2.5), Vector3(0.2, 0.12, 5.0), slab)
		_box(self, Vector3(x + 0.55, 0.06, -2.5), Vector3(0.2, 0.12, 5.0), slab)

func _lanterns() -> void:
	# Two glowing stone lanterns flanking the path, real Phase 1 GLBs.
	for x in [-3.6, 3.6]:
		var lamp := _load_model(STONE_LAMP_GLB)
		if lamp == null:
			continue
		lamp.name = "GateLantern"
		lamp.position = Vector3(x, 0, -4)
		lamp.scale = Vector3.ONE * 0.5
		lamp.position.y += 1.10
		add_child(lamp)
		var light := OmniLight3D.new()
		light.position = Vector3(x, 1.9, -4)
		light.light_color = Color("ffd9a0")
		light.light_energy = 0.9
		light.omni_range = 6.0
		add_child(light)

func _hero_tree() -> void:
	var tree := _load_model(CHERRY_GLB)
	if tree == null:
		return
	tree.name = "HeroSakura"
	# Cherry GLB is ~150 units tall; 0.06 -> ~9 m, canopy ~10 m wide.
	tree.scale = Vector3.ONE * 0.06
	tree.position = TREE_POS
	add_child(tree)
	# Glowing root ring at the base (jade + gold).
	var ring := _mat(Color("2e8b6a"), 0.5, Color("7fe0b0"), 0.8)
	_cyl(self, TREE_POS + Vector3(0, 0.08, 0), 1.6, 0.12, ring, 32)
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.5)
	_cyl(self, TREE_POS + Vector3(0, 0.05, 0), 1.1, 0.1, gold, 32)
	# Stone circle around the roots.
	var stone := _mat(Color("8a8580"), 0.9)
	for i in 8:
		var a := TAU * float(i) / 8.0
		_box(self, TREE_POS + Vector3(cos(a) * 2.0, 0.15, sin(a) * 2.0), Vector3(0.7, 0.3, 0.4), stone)

func _petals() -> void:
	var petals := GPUParticles3D.new()
	petals.name = "GatePetals"
	# 120 FPS mode halves the drifting petals (derived override — the
	# stored settings are untouched and the full count comes back
	# when the limit leaves 120).
	petals.amount = 45 if GameSettings.fps_120_active() else 90
	petals.lifetime = 9.0
	petals.preprocess = 9.0
	petals.explosiveness = 0.0
	petals.randomness = 0.6
	petals.emitting = true
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 35.0
	mat.initial_velocity_min = 0.25
	mat.initial_velocity_max = 0.6
	mat.gravity = Vector3(0, -0.25, 0)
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
	# Drift over the whole entry: gate, path and hero tree.
	petals.position = Vector3(0, 4.5, -10)
	petals.visibility_aabb = AABB(Vector3(-14, -5, -20), Vector3(28, 10, 30))
	add_child(petals)

func _mountains() -> void:
	var rock := _mat(Color("1d2b4a"), 0.95)
	var snow := _mat(Color("dfe8f2"), 0.9)
	for i in MOUNTAIN_SPOTS.size():
		var at: Vector3 = MOUNTAIN_SPOTS[i]
		var h := 26.0 + float(i % 3) * 9.0
		var w := 34.0 + float(i % 2) * 12.0
		var peak := _cyl(self, at + Vector3(0, h * 0.5, 0), w * 0.5, h, rock, 4)
		peak.rotation.y = PI / 4.0
		# Snow cap: a smaller, lighter cone on top.
		var cap := _cyl(self, at + Vector3(0, h * 0.82, 0), w * 0.18, h * 0.36, snow, 4)
		cap.rotation.y = PI / 4.0

func _islands() -> void:
	var rock := _mat(Color("6e6258"), 0.95)
	var grass := _mat(Color("4a7c4f"), 0.9)
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.5)
	for i in ISLAND_SPOTS.size():
		var at: Vector3 = ISLAND_SPOTS[i]
		var island := Node3D.new()
		island.name = "FloatingIsland%d" % i
		island.position = at
		add_child(island)
		# Rock underside (inverted cone) + grass top disc.
		var under := _cyl(island, Vector3(0, -0.9, 0), 1.6, 1.8, rock, 8)
		under.scale = Vector3(1, 1, 1)
		_cyl(island, Vector3(0, 0.1, 0), 2.0, 0.25, grass, 12)
		# A tiny tree and a small lantern on top.
		var tree := _load_model(CHERRY_GLB)
		if tree != null:
			tree.name = "IslandTree"
			tree.scale = Vector3.ONE * 0.008
			tree.position = Vector3(0.5, 0.2, 0)
			island.add_child(tree)
		var lamp := _load_model(STONE_LAMP_GLB)
		if lamp != null:
			lamp.name = "IslandLantern"
			lamp.scale = Vector3.ONE * 0.22
			lamp.position = Vector3(-0.9, 0.2 + 1.10 * 0.22, 0.3)
			island.add_child(lamp)
		var light := OmniLight3D.new()
		light.position = Vector3(-0.9, 1.2, 0.3)
		light.light_color = Color("ffd9a0")
		light.light_energy = 0.5
		light.omni_range = 4.0
		island.add_child(light)
		# Gold trim ring under the grass, so the island reads as designed.
		_cyl(island, Vector3(0, -0.05, 0), 2.05, 0.08, gold, 12)
		_bobbers.append({"node": island, "base_y": at.y, "phase": float(i) * 2.1, "drop": ISLAND_DROP})

func _process(delta: float) -> void:
	# Reveal trigger: the first time the player comes within range,
	# animate the shared progress value 0 -> 1 (one-way, deterministic).
	if not _reveal_started:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player != null and _player.global_position.distance_to(to_global(GATE_POS)) < REVEAL_RANGE:
			_reveal_started = true
			var tw := create_tween()
			tw.tween_property(self, "_reveal", 1.0, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Gentle bob for the floating islands (slow, small, never drifting),
	# rising from the drop distance as the reveal runs.
	var t := Time.get_ticks_msec() / 1000.0
	for b in _bobbers:
		var node: Node3D = b.node
		var drop := float(b.get("drop", 0.0))
		node.position.y = b.base_y - (1.0 - _reveal) * drop + sin(t * 0.35 + b.phase) * 0.35
		node.rotation.y = sin(t * 0.12 + b.phase) * 0.05
