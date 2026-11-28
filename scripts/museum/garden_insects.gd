extends Node3D
## Garden insects (Phase 2, Eternal Sakura Realm §4.2).
##
## GDScript-built insects for the atrium pond — no model files.
## Technique ported from insect-world (xr843/insect-world, MIT): a wing
## is a thin mesh mounted on a pivot Node3D at the wing root, and
## flapping = rotating the pivot, never deforming the mesh. The
## dragonfly has TWO wing pairs (fore + hind) on separate pivots, like
## the repo's dragonfly builder (fore + hind WingSpecs, each with its
## own pivot via registerWing). Hover = a fast small flap + a gentle
## vertical bob + a slow drift. The 63-species field guide and the
## life-cycle (egg → larva → pupa → adult) staging are deliberately
## NOT ported — this is a garden, not a field guide.
##
## - One dragonfly over the atrium pond: iridescent teal body, two wing
##   pairs beating fast, hovering with a slow drift and an occasional
##   dart to a new spot over the water.
## - Two fireflies: small warm glowing orbs drifting slowly near the
##   gate garden and the atrium bamboo, their glow pulsing.
##
## Single spawn hook: GardenInsects.install(wing, plan), called by
## gallery_builder.build(). Single enable point: ENABLED below.

const ENABLED := true

## Atrium centre (same as SakuraAtrium.CENTRE).
const POND_CENTRE := Vector3(-15, 0, 33)
const DRAGONFLY_Y := 1.6
const FIREFLY_SPOTS: Array[Vector3] = [
	Vector3(0, 1.3, -12),
	Vector3(-18, 1.1, 36),
]

var _dragonfly: Node3D = null
var _fore_pivots: Array = []
var _hind_pivots: Array = []
var _fireflies: Array = []
var _dart_timer := 4.0
var _dart_target := Vector3.ZERO

static func install(wing: Node3D, _plan: RefCounted) -> void:
	if not ENABLED:
		return
	var insects := new()
	insects.name = "GardenInsects"
	insects.add_to_group("garden_insects")
	wing.add_child(insects)
	insects._build()

static func _mat(color: Color, roughness := 0.5, emission := Color(0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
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

func _cyl(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material, sides := 8) -> MeshInstance3D:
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
	sph.radial_segments = 10
	sph.rings = 6
	instance.mesh = sph
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

## One wing on a pivot at the thorax: the mesh is offset outward so its
## inner edge sits at the pivot, and flapping rotates the pivot.
func _wing(parent: Node3D, at: Vector3, length: float, width: float, mat: Material, side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	var blade := _box(pivot, Vector3(side * length * 0.5, 0, 0), Vector3(length, 0.008, width), mat)
	blade.rotation.y = side * 0.25
	return pivot

func _build() -> void:
	_build_dragonfly()
	_build_fireflies()
	_dart_target = POND_CENTRE + Vector3(0, DRAGONFLY_Y, 0)

func _build_dragonfly() -> void:
	var body_mat := _mat(Color("1f8a70"), 0.3, Color("2fd6a8"), 0.5)
	var wing_mat := _mat(Color(0.9, 0.97, 1.0, 0.45), 0.1)
	wing_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dragonfly = Node3D.new()
	_dragonfly.name = "Dragonfly"
	_dragonfly.position = POND_CENTRE + Vector3(0, DRAGONFLY_Y, 0)
	add_child(_dragonfly)
	# Body: a long thin cylinder lying flat (rotate Z 90° so +Y -> +X),
	# with a small head sphere at the front.
	var body := _cyl(_dragonfly, Vector3.ZERO, 0.025, 0.45, body_mat, 8)
	body.rotation.z = PI * 0.5
	_sphere(_dragonfly, Vector3(0.26, 0, 0), 0.05, body_mat)
	# Two wing pairs on pivots at the thorax: fore (longer, forward) and
	# hind (shorter, back). Each side gets its own pivot.
	for side in [-1.0, 1.0]:
		_fore_pivots.append(_wing(_dragonfly, Vector3(0.08, 0.02, 0), 0.38, 0.09, wing_mat, side))
		_hind_pivots.append(_wing(_dragonfly, Vector3(-0.06, 0.02, 0), 0.32, 0.09, wing_mat, side))

func _build_fireflies() -> void:
	for i in FIREFLY_SPOTS.size():
		var at: Vector3 = FIREFLY_SPOTS[i]
		var glow := _mat(Color("d8f79a"), 0.4, Color("c9f26b"), 1.2)
		var fly := Node3D.new()
		fly.name = "Firefly%d" % i
		fly.position = at
		add_child(fly)
		var orb := _sphere(fly, Vector3.ZERO, 0.045, glow)
		_fireflies.append({"node": fly, "orb": orb, "mat": glow, "base": at, "phase": float(i) * 2.4})

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# Dragonfly: fast small wing-beat on both pairs (fore and hind beat
	# slightly out of phase, like the real insect), a gentle bob, and a
	# slow drift over the pond with an occasional dart.
	if _dragonfly != null:
		var beat := sin(t * 38.0) * 0.55
		for i in _fore_pivots.size():
			(_fore_pivots[i] as Node3D).rotation.x = beat
			(_hind_pivots[i] as Node3D).rotation.x = sin(t * 38.0 + 0.9) * 0.55
		_dart_timer -= delta
		if _dart_timer <= 0.0:
			# Pick a new hover spot over the pond (inside the rim).
			var a := fmod(t * 1.3, TAU)
			_dart_target = POND_CENTRE + Vector3(cos(a) * 1.8, DRAGONFLY_Y + sin(t * 0.7) * 0.3, sin(a) * 1.8)
			_dart_timer = 4.0 + fmod(t, 3.0)
		var cur := _dragonfly.position
		_dragonfly.position = cur.lerp(_dart_target, delta * 0.8)
		_dragonfly.position.y = _dart_target.y + sin(t * 2.2) * 0.12
		_dragonfly.rotation.y = sin(t * 0.5) * 0.6
	# Fireflies: slow drift + a pulsing glow.
	for f in _fireflies:
		var fly: Node3D = f.node
		var base: Vector3 = f.base
		fly.position = base + Vector3(sin(t * 0.4 + f.phase) * 0.5, sin(t * 0.7 + f.phase) * 0.25, cos(t * 0.33 + f.phase) * 0.5)
		var pulse := 0.7 + sin(t * 2.0 + f.phase) * 0.6
		(f.mat as StandardMaterial3D).emission_energy_multiplier = pulse
