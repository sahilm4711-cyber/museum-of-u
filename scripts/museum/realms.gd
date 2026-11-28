extends Node3D
class_name Realms
## Phase 3 — the five themed floors (master-prompt §4.3-4.7).
##
## The museum is single-storey wings driven by GalleryPlan, so the five
## "floors" are five themed realm installations, one per existing space
## (no wing-system rebuild): Ancient Japan in the Arrival Gallery,
## Living Art in the Sculpture Hall, Enchanted Traditions in the Cross
## Gallery, Enchanted Garden in the Garden Lounge (the atrium court),
## Celestial Fantasy around the celestial temple by the gate. Each realm
## has its own palette, real exhibits built from primitives (no new
## binaries, licence-clean), a floor medallion marking its ground, and
## a name sign. The living painting (Floor 2), the koi (Floor 4) and
## the floating crystals (Floor 5) move gently in _process.
## Installed from gallery_builder.build() after the theme + atrium.
## Teleport destinations live in teleport_map.gd (five gold buttons).

const ENABLED := true

const ANCIENT_JAPAN := 0
const LIVING_ART := 1
const TRADITIONS := 2
const GARDEN := 3
const CELESTIAL := 4

var _bobbers: Array = []
var _swimmers: Array = []
var _player: Node3D = null

static func install(wing: Node3D, plan: RefCounted) -> void:
	if not ENABLED:
		return
	var realms := new()
	realms.name = "Realms"
	realms.add_to_group("realms")
	wing.add_child(realms)
	realms._build(plan)

static func _mat(color: Color, roughness := 0.85, emission := Color(0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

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

func _panel_stand(at_x: float, at_z: float, bottom_y: float, mat: Material) -> void:
	# A centre post + base so a hanging panel reads as a standing
	# museum display, not a floating slab. Panels are freestanding
	# (not wall-anchored) so they survive the plan variants, whose
	# room walls move.
	_box(self, Vector3(at_x, bottom_y * 0.5, at_z), Vector3(0.07, bottom_y, 0.07), mat)
	_box(self, Vector3(at_x, 0.04, at_z), Vector3(0.5, 0.08, 0.35), mat)

func _sign(at: Vector3, text: String, color: Color) -> void:
	# Wooden plaque + a billboarded name label, so each realm is
	# readable from anywhere in its room.
	var wood := _mat(Color("5a3d22"), 0.85)
	_box(self, at, Vector3(2.2, 0.5, 0.08), wood)
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.004
	label.modulate = color
	label.outline_size = 12
	label.outline_modulate = Color(0, 0, 0, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = at + Vector3(0, 0, 0.07)
	label.no_depth_test = false
	add_child(label)

func _medallion(at: Vector3, color: Color) -> void:
	# Flat coloured disc on the floor marking the realm's ground.
	var m := _mat(color, 0.9)
	_cyl(self, at + Vector3(0, 0.02, 0), 1.1, 0.04, m, 24)

func _room_centre(plan: RefCounted, room_id: int) -> Vector3:
	var centre := Vector3.ZERO
	var count := 0
	for rect: Rect2 in plan.rooms[room_id].rects:
		centre += Vector3(rect.get_center().x, 0, rect.get_center().y)
		count += 1
	if count > 0:
		centre /= count
	return centre

func _build(plan: RefCounted) -> void:
	_realm_ancient_japan(plan)
	_realm_living_art(plan)
	_realm_traditions(plan)
	_realm_garden(plan)
	_realm_celestial(plan)

# --- Floor 1: Realm of Ancient Japan (Arrival Gallery, east side) ---
# Palette: deep vermilion, black, gold, dark wood.
func _realm_ancient_japan(plan: RefCounted) -> void:
	var c := _room_centre(plan, 0) + Vector3(4.5, 0, 3)
	var vermilion := _mat(Color("8a2f24"), 0.7)
	var black := _mat(Color("1a1a1a"), 0.6)
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.25)
	var wood := _mat(Color("5a3d22"), 0.85)
	var steel := _mat(Color("b8c0c8"), 0.25)
	var paper := _mat(Color("efe6d4"), 0.9)
	_medallion(c, Color("8a2f24"))
	_sign(c + Vector3(0, 2.6, 0), "Realm of Ancient Japan", Color("f4d58d"))
	# Samurai armour on a stand: helmet + cuirass + skirt, on a plinth.
	var base := c + Vector3(-0.9, 0, 0)
	_box(self, base + Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.9), black)
	_cyl(self, base + Vector3(0, 0.75, 0), 0.28, 0.55, vermilion, 12)
	_sphere(self, base + Vector3(0, 1.15, 0), 0.22, black, 0.8)
	_box(self, base + Vector3(0, 1.32, 0), Vector3(0.5, 0.08, 0.08), gold)
	_box(self, base + Vector3(0, 1.05, 0.3), Vector3(0.55, 0.35, 0.06), vermilion)
	# Katana on a rack: a long steel blade + dark hilt, laid level.
	var rack := c + Vector3(0.9, 0, 0)
	_box(self, rack + Vector3(0, 0.45, 0), Vector3(0.08, 0.9, 0.5), wood)
	_box(self, rack + Vector3(0, 0.9, 0), Vector3(1.15, 0.05, 0.06), steel)
	_box(self, rack + Vector3(0.62, 0.9, 0), Vector3(0.3, 0.07, 0.08), black)
	_box(self, rack + Vector3(0, 0.9, 0), Vector3(0.06, 0.06, 0.06), gold)
	# Two hanging scrolls on standing easels (freestanding, so they
	# survive the plan variants): paper + vermilion, thin in x.
	_box(self, c + Vector3(0.65, 1.5, -0.85), Vector3(0.04, 1.3, 0.45), paper)
	_box(self, c + Vector3(0.65, 2.18, -0.85), Vector3(0.05, 0.08, 0.55), vermilion)
	_box(self, c + Vector3(0.65, 0.82, -0.85), Vector3(0.05, 0.08, 0.55), vermilion)
	_box(self, c + Vector3(0.65, 1.5, -0.2), Vector3(0.04, 1.3, 0.45), vermilion)
	_box(self, c + Vector3(0.65, 2.18, -0.2), Vector3(0.05, 0.08, 0.55), gold)
	_box(self, c + Vector3(0.65, 0.82, -0.2), Vector3(0.05, 0.08, 0.55), gold)
	_panel_stand(c.x + 0.65, c.z - 0.85, 0.85, wood)
	_panel_stand(c.x + 0.65, c.z - 0.2, 0.85, wood)
	_box(self, c + Vector3(0.1, 0.35, 0.6), Vector3(1.3, 0.12, 0.8), wood)
	_box(self, c + Vector3(0.1, 0.42, 0.6), Vector3(1.1, 0.02, 0.6), paper)

# --- Floor 2: Realm of Living Art (Sculpture Hall, west side) ---
# Palette: indigo, cream, vermilion accents. The "living painting"
# has a wave crest that rises and falls gently in _process.
func _realm_living_art(plan: RefCounted) -> void:
	var c := _room_centre(plan, 1) + Vector3(-6, 0, -3)
	var indigo := _mat(Color("1f2a52"), 0.8)
	var cream := _mat(Color("efe6d4"), 0.9)
	var vermilion := _mat(Color("c0392b"), 0.7)
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.25)
	var ink := _mat(Color("141414"), 0.5)
	var wave := _mat(Color("3a6ea5"), 0.3, Color("6fa8d8"), 0.35)
	_medallion(c, Color("1f2a52"))
	_sign(c + Vector3(0, 2.6, 0), "Realm of Living Art", Color("a8c8e8"))
	# Wall art on standing easels (freestanding, so they survive the
	# plan variants): two ukiyo-e prints flanking the living painting,
	# calligraphy at the ends. All thin in x, facing east into the room.
	for i in 2:
		var at := c + Vector3(-3.4, 1.6, -1.6 + float(i) * 3.2)
		_box(self, at, Vector3(0.06, 1.1, 0.8), indigo)
		_box(self, at + Vector3(0.02, 0, 0), Vector3(0.05, 0.95, 0.65), cream)
		_box(self, at + Vector3(0.05, -0.25, 0), Vector3(0.06, 0.12, 0.6), wave)
		_box(self, at + Vector3(0.05, 0.3, 0.1), Vector3(0.06, 0.18, 0.18), vermilion)
		_panel_stand(c.x - 3.4, c.z - 1.6 + float(i) * 3.2, 1.05, gold)
	# The living painting: a large framed canvas on an easel whose wave
	# crest breathes (see _process). Gold frame, indigo sea.
	var lp := c + Vector3(-3.4, 1.7, 0)
	_box(self, lp, Vector3(0.08, 1.5, 1.6), gold)
	_box(self, lp + Vector3(0.03, 0, 0), Vector3(0.06, 1.35, 1.45), indigo)
	_box(self, lp + Vector3(0.05, 0.35, 0), Vector3(0.06, 0.5, 1.45), cream)
	var crest := _box(self, lp + Vector3(0.07, -0.3, 0), Vector3(0.06, 0.22, 1.2), wave)
	_bobbers.append({"node": crest, "base_y": crest.position.y, "phase": 0.0, "amp": 0.12})
	_panel_stand(c.x - 3.4, c.z, 0.95, gold)
	# Two calligraphy scrolls (ink brush strokes on paper) at the ends.
	_box(self, c + Vector3(-3.4, 1.5, 2.4), Vector3(0.04, 1.3, 0.45), cream)
	_box(self, c + Vector3(-3.38, 1.5, 2.4), Vector3(0.05, 0.7, 0.06), ink)
	_box(self, c + Vector3(-3.4, 1.5, -2.4), Vector3(0.04, 1.3, 0.45), cream)
	_box(self, c + Vector3(-3.38, 1.35, -2.4), Vector3(0.05, 0.4, 0.06), ink)
	_box(self, c + Vector3(-3.38, 1.75, -2.4), Vector3(0.05, 0.15, 0.06), vermilion)
	_panel_stand(c.x - 3.4, c.z + 2.4, 0.85, gold)
	_panel_stand(c.x - 3.4, c.z - 2.4, 0.85, gold)

# --- Floor 3: Realm of Enchanted Traditions (Cross Gallery, east) ---
# Palette: soft pink, cream, jade. Kimono, pottery, tea ceremony.
func _realm_traditions(plan: RefCounted) -> void:
	var c := _room_centre(plan, 3) + Vector3(7, 0, 0)
	var pink := _mat(Color("e8a0b8"), 0.8)
	var cream := _mat(Color("efe6d4"), 0.9)
	var jade := _mat(Color("2e8b6a"), 0.5, Color("7fe0b0"), 0.25)
	var wood := _mat(Color("5a3d22"), 0.85)
	var clay := _mat(Color("ad6e55"), 0.8)
	_medallion(c, Color("e8a0b8"))
	_sign(c + Vector3(0, 2.6, 0), "Realm of Enchanted Traditions", Color("f4c8d8"))
	# Kimono on a T-stand: wide sleeves + long robe, soft pink.
	var k := c + Vector3(-0.9, 0, 0)
	_cyl(self, k + Vector3(0, 0.9, 0), 0.05, 1.8, wood, 8)
	_box(self, k + Vector3(0, 1.7, 0), Vector3(0.9, 0.06, 0.06), wood)
	_box(self, k + Vector3(0, 1.05, 0), Vector3(0.55, 1.1, 0.08), pink)
	_box(self, k + Vector3(-0.42, 1.15, 0), Vector3(0.35, 0.5, 0.06), pink)
	_box(self, k + Vector3(0.42, 1.15, 0), Vector3(0.35, 0.5, 0.06), pink)
	_box(self, k + Vector3(0, 1.05, 0.06), Vector3(0.4, 0.12, 0.03), jade)
	# Pottery: three glazed vases on low plinths.
	for i in 3:
		var at := c + Vector3(0.7, 0, -0.9 + float(i) * 0.9)
		_box(self, at + Vector3(0, 0.2, 0), Vector3(0.5, 0.4, 0.5), wood)
		_cyl(self, at + Vector3(0, 0.65, 0), 0.16, 0.5, clay if i % 2 == 0 else jade, 12)
		_cyl(self, at + Vector3(0, 0.92, 0), 0.09, 0.08, clay if i % 2 == 0 else jade, 12)
	# Tea ceremony: a low table + teapot + cups on a tatami mat.
	var t := c + Vector3(0.4, 0, 1.3)
	_box(self, t + Vector3(0, 0.02, 0), Vector3(1.8, 0.04, 1.2), _mat(Color("c9b458"), 0.95))
	_box(self, t + Vector3(0, 0.2, 0), Vector3(1.2, 0.1, 0.7), wood)
	_cyl(self, t + Vector3(-0.3, 0.4, 0), 0.12, 0.22, clay, 12)
	_cyl(self, t + Vector3(0.3, 0.35, 0.15), 0.06, 0.1, cream, 10)
	_cyl(self, t + Vector3(0.3, 0.35, -0.15), 0.06, 0.1, cream, 10)

# --- Floor 4: Enchanted Garden (Garden Lounge court, SW corner) ---
# Palette: jade green, bamboo, stone. A bamboo grove + stone lantern
# path + extra koi drifting in the pond (see _process).
func _realm_garden(plan: RefCounted) -> void:
	var c := Vector3(-22, 0, 39)
	var bamboo_green := _mat(Color("5a8a3c"), 0.7)
	var bamboo_dark := _mat(Color("3d6b28"), 0.7)
	var stone := _mat(Color("8a8580"), 0.9)
	var koi_orange := _mat(Color("e8722a"), 0.4, Color("ff9a4d"), 0.25)
	var koi_white := _mat(Color("f4f0e6"), 0.4)
	_medallion(c, Color("2e8b6a"))
	_sign(c + Vector3(0, 2.6, 0), "Enchanted Garden", Color("bfe8c8"))
	# Bamboo grove: 9 tall thin poles, slightly varied, in the SW corner.
	for i in 9:
		var a := TAU * float(i) / 9.0
		var at := c + Vector3(cos(a) * 1.4, 0, sin(a) * 1.4)
		var h := 3.2 + float(i % 3) * 0.5
		_cyl(self, at + Vector3(0, h * 0.5, 0), 0.07, h, bamboo_green if i % 2 == 0 else bamboo_dark, 8)
		_cyl(self, at + Vector3(0, h * 0.5, 0), 0.085, 0.05, bamboo_dark, 8)
	# Stone lantern path: 3 small lanterns leading toward the pond.
	for i in 3:
		var at := c + Vector3(1.8 + float(i) * 1.2, 0, -1.2 - float(i) * 0.4)
		_box(self, at + Vector3(0, 0.15, 0), Vector3(0.35, 0.3, 0.35), stone)
		_cyl(self, at + Vector3(0, 0.5, 0), 0.09, 0.4, stone, 8)
		_box(self, at + Vector3(0, 0.75, 0), Vector3(0.3, 0.22, 0.3), stone)
		_box(self, at + Vector3(0, 0.92, 0), Vector3(0.38, 0.06, 0.38), stone)
	# Extra koi in the pond (the pond is at -15, 33, r 3.4): three
	# small fish that drift in slow circles (see _process).
	for i in 3:
		var a := TAU * float(i) / 3.0
		var fish := _box(self, Vector3(-15 + cos(a) * 2.0, 0.12, 33 + sin(a) * 2.0), Vector3(0.35, 0.08, 0.12), koi_orange if i % 2 == 0 else koi_white)
		_swimmers.append({"node": fish, "centre": Vector3(-15, 0.12, 33), "radius": 2.0, "angle": a, "speed": 0.12 + float(i) * 0.03})

# --- Floor 5: Celestial Fantasy Realm (around the celestial temple) ---
# Palette: midnight blue, gold, crystal cyan. A crystal garden +
# floating crystals that bob gently (see _process).
func _realm_celestial(plan: RefCounted) -> void:
	var c := Vector3(8, 0, -14)
	var midnight := _mat(Color("141b3d"), 0.7)
	var gold := _mat(Color("d4af37"), 0.4, Color("ffdf80"), 0.5)
	var crystal := _mat(Color("7fe3f0"), 0.15, Color("4fd8e8"), 0.9)
	var crystal_pink := _mat(Color("f4a7c3"), 0.3, Color("ff9ec7"), 0.6)
	_medallion(c, Color("141b3d"))
	_sign(c + Vector3(0, 3.0, 0), "Celestial Fantasy Realm", Color("a8d8f0"))
	# Crystal garden: 8 glowing shards ringing the temple, varied.
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.3
		var at := c + Vector3(cos(a) * 3.2, 0, sin(a) * 3.2)
		var h := 0.7 + float(i % 4) * 0.35
		var shard := _cyl(self, at + Vector3(0, h * 0.5, 0), 0.14, h, crystal if i % 3 != 0 else crystal_pink, 4)
		shard.rotation = Vector3(0.1 * float(i % 2), a, 0.12 * float((i + 1) % 2))
	# A low midnight platform ring under the temple.
	_cyl(self, c + Vector3(0, 0.06, 0), 2.6, 0.12, midnight, 24)
	_cyl(self, c + Vector3(0, 0.13, 0), 2.2, 0.05, gold, 24)
	# Floating crystals: 3 shards hovering above the garden, bobbing.
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.7
		var at := c + Vector3(cos(a) * 1.8, 2.6 + float(i) * 0.35, sin(a) * 1.8)
		var floater := _cyl(self, at, 0.18, 0.7, crystal_pink if i == 1 else crystal, 4)
		floater.rotation.z = 0.35
		_bobbers.append({"node": floater, "base_y": at.y, "phase": float(i) * 1.9, "amp": 0.25})

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for b in _bobbers:
		var node: Node3D = b.node
		if is_instance_valid(node):
			node.position.y = b.base_y + sin(t * 0.8 + b.phase) * b.amp
	for s in _swimmers:
		var node: Node3D = s.node
		if is_instance_valid(node):
			var a: float = s.angle + t * s.speed
			node.position = Vector3(s.centre.x + cos(a) * s.radius, 0.12, s.centre.z + sin(a) * s.radius)
			node.rotation.y = -a
