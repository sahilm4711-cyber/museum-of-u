extends Node3D
## Garden birds (Phase 2, Eternal Sakura Realm §4.2).
##
## GDScript-built birds for the garden — no GLB, no licence question.
## Technique ported from threejs-procedural-animals
## (majidmanzarpour/threejs-procedural-animals, MIT): build an animal
## from a body plan, not a model file — an elongated ellipsoid body, a
## head + beak, limbs as tapered segments, wings as flattened planes
## hinged at the shoulder. The gait is a sinusoid: wings flap at the
## shoulder hinge, the body bobs, the head turns. Godot has no SDF
## mesher and no IK gait solver, so the SDF/IK half of that repo is
## deliberately NOT ported — a few primitives + a _process flap is the
## crowd-tier equivalent, and it reads fine at garden distance.
##
## - A white crane standing by the atrium pond (tall legs, long neck,
##   red crown, black wingtips) — it stands, bobs its head, and
##   occasionally stretches one wing.
## - Two small songbirds: one perched on the atrium bridge railing, one
##   on the gate torii's tie beam. They perch, flap briefly every few
##   seconds, and hop in place.
##
## Single spawn hook: GardenBirds.install(wing, plan), called by
## gallery_builder.build(). Single enable point: ENABLED below.

const ENABLED := true

## Atrium centre (same as SakuraAtrium.CENTRE) — the crane stands east
## of the pond, outside the pond rim.
const CRANE_POS := Vector3(-10.5, 0, 33.5)
## Bridge railing top (bridge y 2.5 + railing ~0.55) and gate tie-beam
## top (beam centre 4.2 + 0.15) — the songbirds perch on these.
const SONGBIRD_ATRIUM := Vector3(-15, 3.08, 37.35)
const SONGBIRD_GATE := Vector3(2.0, 4.38, -8)

var _birds: Array = []

static func install(wing: Node3D, _plan: RefCounted) -> void:
	if not ENABLED:
		return
	var birds := new()
	birds.name = "GardenBirds"
	birds.add_to_group("garden_birds")
	wing.add_child(birds)
	birds._build()

static func _mat(color: Color, roughness := 0.85, emission := Color(0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

func _sphere(parent: Node3D, at: Vector3, radius: float, mat: Material, stretch := Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 12
	sph.rings = 6
	instance.mesh = sph
	instance.material_override = mat
	instance.position = at
	instance.scale = stretch
	parent.add_child(instance)
	return instance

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

func _cone(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material, dir: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius
	cone.height = height
	cone.radial_segments = 8
	instance.mesh = cone
	instance.material_override = mat
	instance.position = at
	# Cylinder points +Y; rotate it to point along `dir`.
	var d := dir.normalized()
	var up := Vector3.UP
	if absf(d.dot(up)) > 0.9:
		up = Vector3.FORWARD
	var basis := Basis.looking_at(d, up, true)
	instance.basis = basis
	parent.add_child(instance)
	return instance

## Build one bird from the body plan. Returns the bird node; its wing
## pivots and head are stored in _birds for the _process animation.
## `size` is the body length in metres. `long_neck` makes a crane.
func _bird(at: Vector3, yaw: float, size: float, body_mat: Material, wing_mat: Material, long_neck: bool, bird_name: String) -> Node3D:
	var bird := Node3D.new()
	bird.name = bird_name
	bird.position = at
	bird.rotation.y = yaw
	add_child(bird)
	var r := size * 0.5
	# Body: elongated ellipsoid, tail end slightly raised.
	_sphere(bird, Vector3(0, r * 0.9, 0), r, body_mat, Vector3(0.55, 0.5, 1.0))
	# Tail: a flat fan at the back.
	_box(bird, Vector3(0, r * 0.95, -r * 1.05), Vector3(r * 0.7, r * 0.12, r * 0.9), wing_mat)
	# Neck + head. A crane's neck is a long thin cylinder; a songbird's
	# is a short sphere blend.
	var head_y := r * 1.15
	var head_z := r * 0.75
	if long_neck:
		_cyl(bird, Vector3(0, r * 1.6, r * 0.7), r * 0.14, r * 1.6, body_mat, 8)
		head_y = r * 2.5
		head_z = r * 0.75
	_sphere(bird, Vector3(0, head_y, head_z), r * 0.34, body_mat)
	# Beak: a cone pointing forward from the head.
	_cone(bird, Vector3(0, head_y, head_z + r * 0.45), r * 0.12, r * 0.9, _mat(Color("e8a33d"), 0.6), Vector3.FORWARD)
	# Red crown (crane only).
	if long_neck:
		_sphere(bird, Vector3(0, head_y + r * 0.28, head_z), r * 0.16, _mat(Color("c0392b"), 0.6))
	# Wings: flattened boxes on pivot nodes at the shoulders, so the
	# flap is a pivot rotation (insect-world's wing-as-pivot pattern).
	var pivots: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * r * 0.45, r * 1.05, 0)
		bird.add_child(pivot)
		# Wing mesh offset outward so its inner edge sits at the pivot.
		_box(pivot, Vector3(side * r * 0.85, 0, -r * 0.1), Vector3(r * 1.7, r * 0.08, r * 0.9), wing_mat)
		pivots.append(pivot)
	# Legs (crane only): two thin dark cylinders down to the ground.
	if long_neck:
		for side in [-1.0, 1.0]:
			_cyl(bird, Vector3(side * r * 0.3, -r * 0.9, 0), r * 0.06, r * 1.8, _mat(Color("2b2b2b"), 0.8), 6)
	return bird

func _build() -> void:
	var white := _mat(Color("f2efe8"), 0.8)
	var black := _mat(Color("1c1a18"), 0.7)
	var blue := _mat(Color("5b8dd9"), 0.8)
	var brown := _mat(Color("8a6b4a"), 0.85)
	# The crane by the pond — 0.55 m body, ~1.1 m tall, facing the pond.
	var crane := _bird(CRANE_POS, PI * 0.85, 0.55, white, black, true, "Crane")
	_birds.append({"node": crane, "kind": "crane", "timer": 4.0, "flap": 0.0, "base_y": CRANE_POS.y, "base_yaw": PI * 0.85, "pivots": _wing_pivots(crane)})
	# Songbird on the atrium bridge railing (blue) and on the gate torii
	# tie beam (brown). Small: 0.18 m bodies.
	var sb1 := _bird(SONGBIRD_ATRIUM, -PI * 0.5, 0.18, blue, blue, false, "SongbirdAtrium")
	_birds.append({"node": sb1, "kind": "songbird", "timer": 2.0, "flap": 0.0, "base_y": SONGBIRD_ATRIUM.y, "base_yaw": -PI * 0.5, "pivots": _wing_pivots(sb1)})
	var sb2 := _bird(SONGBIRD_GATE, PI, 0.18, brown, brown, false, "SongbirdGate")
	_birds.append({"node": sb2, "kind": "songbird", "timer": 5.0, "flap": 0.0, "base_y": SONGBIRD_GATE.y, "base_yaw": PI, "pivots": _wing_pivots(sb2)})

## The wing pivots are the bird's only plain Node3D children (every
## other child is a MeshInstance3D).
static func _wing_pivots(bird: Node3D) -> Array:
	var pivots: Array = []
	for ch in bird.get_children():
		if ch is Node3D and not (ch is MeshInstance3D):
			pivots.append(ch)
	return pivots

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for b in _birds:
		var bird: Node3D = b.node
		b.timer -= delta
		if b.timer <= 0.0:
			# Start a flap bout, then reset the timer (4–9 s of perching).
			b.flap = 1.0 if b.kind == "songbird" else 1.6
			b.timer = 4.0 + fmod(t * 1.7 + float(b.node.get_instance_id() % 7), 5.0)
		var pivots: Array = b.pivots
		if b.flap > 0.0:
			b.flap -= delta
			var w := sin(t * 22.0) * 0.85
			if pivots.size() >= 2:
				(pivots[0] as Node3D).rotation.z = w
				(pivots[1] as Node3D).rotation.z = -w
			# A songbird hops while it flaps; the crane just stretches.
			if b.kind == "songbird":
				bird.position.y = b.base_y + absf(sin(t * 22.0)) * 0.05
		else:
			if pivots.size() >= 2:
				(pivots[0] as Node3D).rotation.z = 0.0
				(pivots[1] as Node3D).rotation.z = 0.0
			bird.position.y = b.base_y
		# Slow head turn around the base yaw (absolute, never drifting).
		bird.rotation.y = b.base_yaw + sin(t * 0.3 + float(b.node.get_instance_id() % 5)) * 0.15
