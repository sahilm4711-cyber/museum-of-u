extends Node3D
## Garden animals (animal-model search, 2026-11-28).
##
## Gobkit CC0 only. The Quaternius deer / fox / cat that won their
## slots on paper CANNOT ship in the public repo — Quaternius
## published the "Quaternius Asset License v1.0" on 2026-08-28, which
## permits use in a product but forbids redistributing the asset
## files themselves, and those files were downloaded after that date.
## Those three slots stay empty until a clean-licence source is
## found; the pack's Quaternius Shiba is blocked the same way, so
## Momo stays GDScript-built (see docs/JAPANESE_GRAPHICS.md).
##
## What lives here, all in the Garden Lounge by the koi pond (wing-
## local coords, same in every wing — the theme builds the pond in
## every wing at the same local spot):
## - Kingfisher (kawasemi, the classic Japanese garden bird), perched
##   by the pond, idle bob + head turn.
## - Duck, floating on the pond, idle clip, slow circle drift
##   (the one Gobkit GLB that renders correctly — see below).
## - Glass frog, on the pond edge, breathing + throat pulse.
## - Hare (usagi, the moon rabbit), in the garden by the zen area,
##   ear twitch + breathing.
## All four face +Z as placed, so the yaw turns them toward the pond
## / room centre. No collision, nothing blocks the player, the dog,
## the doors or the TVs. The duck is the only one that moves (slow
## circle in _process); the rest idle in place. Full wandering
## animal AI is Phase 7 work.
##
## 2026-11-28 COURT FIX — the kingfisher / frog / hare GLBs are
## BROKEN and were the court fault (giant brown mass + pale-green
## boxes): their meshes are 0.03-0.06 units but their skeletons'
## bones sit ~1.0-1.26 units out, so when skinned the mesh vertices
## are displaced to the bone positions and the node's 4.0x / 8.0x
## scale blows each animal up to a 4-8 m coloured blob (brown boar
## = the brown mass, green frog = the green boxes, dark kingfisher
## = the dark mass). The raycast / AABB probes could not see it —
## they read the static mesh vertices, not the skinned render.
## The Duck GLB does NOT have this fault (its skeleton and mesh are
## both in millimetres, so it renders at the right 0.36 m) and stays
## a GLB. The other three are rebuilt here from primitives
## (GardenBirds pattern: body plan, no model file, no licence
## question), at the same positions / yaws / sizes as the GLBs
## they replace. See tests/test_court_fix.gd.
##
## Single spawn hook: GardenAnimals.install(wing, plan), called by
## gallery_builder.build(). Single enable point: ENABLED below.

const ENABLED := true
const DUCK_GLB := "res://assets/models/animals/duck-gobkit.glb"

var _drifters: Array = []
var _idlers: Array = []

static func install(wing: Node3D, plan: RefCounted) -> void:
	if not ENABLED:
		return
	var garden := new()
	garden.name = "GardenAnimals"
	garden.add_to_group("garden_animals")
	wing.add_child(garden)
	garden._spawn(plan)

static func _load_model(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("GardenAnimals: model missing: %s" % path)
		return null
	var scene: PackedScene = load(path)
	if scene == null:
		push_warning("GardenAnimals: model did not load: %s" % path)
		return null
	return scene.instantiate() as Node3D

## Play the first clip whose name contains `wanted` (Gobkit clips
## are lowercase: idle, walk, attack, dead), looped. Falls back to
## the first clip on the player. Returns the clip name, or "".
static func _play_clip(animal: Node3D, wanted: String) -> String:
	var players := animal.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return ""
	var player: AnimationPlayer = players[0]
	var names := player.get_animation_list()
	var pick := ""
	for clip_name in names:
		if wanted.to_lower() in clip_name.to_lower():
			pick = clip_name
			break
	if pick.is_empty() and not names.is_empty():
		pick = names[0]
	if pick.is_empty():
		return ""
	var clip := player.get_animation(pick)
	if clip != null:
		clip.loop_mode = Animation.LOOP_LINEAR
	player.play(pick)
	return pick

# ---------------------------------------------------------------- helpers
# (GardenBirds pattern: primitives + a _process idle, no model file.)

static func _mat(color: Color, roughness := 0.85, emission := Color(0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

static func _sphere(parent: Node3D, at: Vector3, radius: float, mat: Material, stretch := Vector3.ONE) -> MeshInstance3D:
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

static func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.material_override = mat
	instance.position = at
	instance.rotation = rot
	parent.add_child(instance)
	return instance

static func _cyl(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material, sides := 8) -> MeshInstance3D:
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

static func _cone(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material, dir: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius
	cone.height = height
	cone.radial_segments = 8
	instance.mesh = cone
	instance.material_override = mat
	instance.position = at
	var d := dir.normalized()
	var up := Vector3.UP
	if absf(d.dot(up)) > 0.9:
		up = Vector3.FORWARD
	instance.basis = Basis.looking_at(d, up, true)
	parent.add_child(instance)
	return instance

# ------------------------------------------------------------------ spawn

func _spawn(_plan: RefCounted) -> void:
	var pond_center := Vector3(-21.2, 0, 40.3)
	_build_kingfisher(Vector3(-20.0, 0, 39.0), pond_center)
	# Duck floats on the pond: its authored origin sits ~0.25 m above its
	# feet (geometry spans y -0.25..+0.22 at scale 0.001), so node y 0.17
	# put its feet 0.08 m UNDER the floor. 0.55 puts the feet at the
	# water line (~0.30) inside the 0.83 m pond basin. (Phase 2 fix.)
	# The Duck GLB is the one Gobkit animal that renders correctly
	# (skeleton and mesh both in millimetres), so it stays a GLB.
	_add_duck(pond_center + Vector3(0, 0.55, 0), pond_center)
	_build_frog(Vector3(-20.5, 0.20, 40.8), pond_center)
	_build_hare(Vector3(-17.0, 0, 39.5), Vector3(-18, 0, 40.3))

func _add_duck(at: Vector3, face_at: Vector3) -> void:
	var animal := _load_model(DUCK_GLB)
	if animal == null:
		return
	animal.name = "Duck"
	animal.position = at
	animal.scale = Vector3.ONE * 0.001
	animal.rotation.y = atan2(face_at.x - at.x, face_at.z - at.z)
	animal.add_to_group("garden_animal")
	animal.set_meta("species", "Duck")
	add_child(animal)
	var clip := _play_clip(animal, "idle")
	animal.set_meta("clip", clip)
	_drifters.append({
		"node": animal,
		"center": at,
		"rx": 0.6,
		"rz": 0.4,
		"speed": 0.1,
		"phase": 0.0,
	})

## Kingfisher, GDScript-built (~0.22 m long): blue back + wings,
## orange belly, white throat, long black beak, red legs. Perched
## by the pond, facing it. Bobs gently and turns its head.
func _build_kingfisher(at: Vector3, face_at: Vector3) -> void:
	var blue := _mat(Color("2e6da8"), 0.8)
	var blue_dark := _mat(Color("1d4e79"), 0.8)
	var orange := _mat(Color("e07b2a"), 0.8)
	var white := _mat(Color("f2efe8"), 0.8)
	var black := _mat(Color("1c1a18"), 0.7)
	var red := _mat(Color("c0392b"), 0.7)
	var bird := Node3D.new()
	bird.name = "Kingfisher"
	bird.position = at
	bird.rotation.y = atan2(face_at.x - at.x, face_at.z - at.z)
	bird.add_to_group("garden_animal")
	bird.set_meta("species", "Kingfisher")
	add_child(bird)
	# Body: blue ellipsoid, orange belly patch underneath-front.
	_sphere(bird, Vector3(0, 0.11, 0), 0.075, blue, Vector3(0.75, 0.8, 1.25))
	_sphere(bird, Vector3(0, 0.085, 0.03), 0.06, orange, Vector3(0.7, 0.6, 1.0))
	# Head + white throat + long beak + dark eye stripe.
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.19, 0.07)
	bird.add_child(head)
	_sphere(head, Vector3.ZERO, 0.05, blue)
	_sphere(head, Vector3(0, -0.02, 0.035), 0.03, white, Vector3(0.8, 0.7, 0.6))
	_cone(head, Vector3(0, -0.005, 0.10), 0.012, 0.11, black, Vector3.FORWARD)
	_sphere(head, Vector3(-0.035, 0.015, 0.03), 0.008, black)
	_sphere(head, Vector3(0.035, 0.015, 0.03), 0.008, black)
	# Wings: flattened blue boxes on the sides; tail: flat blue fan.
	_box(bird, Vector3(-0.055, 0.12, -0.01), Vector3(0.015, 0.07, 0.13), blue_dark)
	_box(bird, Vector3(0.055, 0.12, -0.01), Vector3(0.015, 0.07, 0.13), blue_dark)
	_box(bird, Vector3(0, 0.10, -0.11), Vector3(0.07, 0.015, 0.09), blue_dark)
	# Thin red legs.
	_cyl(bird, Vector3(-0.025, 0.03, 0), 0.006, 0.06, red, 6)
	_cyl(bird, Vector3(0.025, 0.03, 0), 0.006, 0.06, red, 6)
	_idlers.append({"node": bird, "kind": "kingfisher", "head": head, "base_y": at.y, "phase": 0.0})

## Glass frog, GDScript-built (~0.12 m): bright green flattened body,
## pale belly, big dark eyes on top, long folded legs splayed out.
## Sits on the pond edge, facing the pond. Breathes + throat pulse.
func _build_frog(at: Vector3, face_at: Vector3) -> void:
	var green := _mat(Color("58b368"), 0.7)
	var green_dark := _mat(Color("3d8a4a"), 0.7)
	var pale := _mat(Color("d8e8c8"), 0.8)
	var dark := _mat(Color("1c1a18"), 0.6)
	var frog := Node3D.new()
	frog.name = "Frog"
	frog.position = at
	frog.rotation.y = atan2(face_at.x - at.x, face_at.z - at.z)
	frog.add_to_group("garden_animal")
	frog.set_meta("species", "Frog")
	add_child(frog)
	# Flattened body + pale belly underneath.
	var body := _sphere(frog, Vector3(0, 0.035, 0), 0.055, green, Vector3(1.0, 0.45, 1.25))
	_sphere(frog, Vector3(0, 0.018, 0.01), 0.045, pale, Vector3(0.9, 0.3, 1.1))
	# Big eyes on top, with white highlights.
	_sphere(frog, Vector3(-0.028, 0.06, 0.04), 0.018, dark)
	_sphere(frog, Vector3(0.028, 0.06, 0.04), 0.018, dark)
	_sphere(frog, Vector3(-0.024, 0.068, 0.052), 0.006, pale)
	_sphere(frog, Vector3(0.032, 0.068, 0.052), 0.006, pale)
	# Folded legs: thighs splayed sideways, shins forward, tiny feet.
	for side in [-1.0, 1.0]:
		_cyl(frog, Vector3(side * 0.055, 0.02, -0.02), 0.012, 0.07, green_dark, 6).rotation.z = side * 1.1
		_cyl(frog, Vector3(side * 0.075, 0.015, 0.035), 0.008, 0.06, green_dark, 6).rotation.x = 1.0
		_cyl(frog, Vector3(side * 0.05, 0.02, 0.05), 0.010, 0.05, green_dark, 6).rotation.z = side * 1.2
	_idlers.append({"node": frog, "kind": "frog", "body": body, "base_y": at.y, "phase": 1.3})

## Hare (usagi, moon rabbit), GDScript-built (~0.35 m long): warm
## brown-grey body, long upright ears with pink inner, white fluffy
## tail, folded hind legs. Sits in the garden by the zen area,
## facing it. Ear twitch + breathing.
func _build_hare(at: Vector3, face_at: Vector3) -> void:
	var brown := _mat(Color("8a6b4a"), 0.9)
	var brown_dark := _mat(Color("6b5138"), 0.9)
	var cream := _mat(Color("e8dcc8"), 0.9)
	var pink := _mat(Color("e8a0a8"), 0.8)
	var dark := _mat(Color("1c1a18"), 0.6)
	var white := _mat(Color("f2efe8"), 0.9)
	var hare := Node3D.new()
	hare.name = "Hare"
	hare.position = at
	hare.rotation.y = atan2(face_at.x - at.x, face_at.z - at.z)
	hare.add_to_group("garden_animal")
	hare.set_meta("species", "Hare")
	add_child(hare)
	# Body: brown ellipsoid, cream belly patch, white tail puff.
	var body := _sphere(hare, Vector3(0, 0.11, 0), 0.11, brown, Vector3(0.75, 0.8, 1.25))
	_sphere(hare, Vector3(0, 0.08, 0.05), 0.08, cream, Vector3(0.65, 0.55, 1.0))
	_sphere(hare, Vector3(0, 0.13, -0.13), 0.045, white)
	# Head + long ears (pink inner) + nose + eyes.
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.20, 0.11)
	hare.add_child(head)
	_sphere(head, Vector3.ZERO, 0.07, brown)
	_sphere(head, Vector3(0, -0.02, 0.05), 0.02, pink)
	_sphere(head, Vector3(-0.035, 0.02, 0.05), 0.012, dark)
	_sphere(head, Vector3(0.035, 0.02, 0.05), 0.012, dark)
	var ear_l := Node3D.new()
	ear_l.name = "EarLeft"
	ear_l.position = Vector3(-0.035, 0.06, -0.01)
	head.add_child(ear_l)
	_sphere(ear_l, Vector3(0, 0.07, 0), 0.028, brown, Vector3(0.7, 1.6, 0.5))
	_sphere(ear_l, Vector3(0, 0.07, 0.012), 0.016, pink, Vector3(0.6, 1.5, 0.4))
	var ear_r := Node3D.new()
	ear_r.name = "EarRight"
	ear_r.position = Vector3(0.035, 0.06, -0.01)
	head.add_child(ear_r)
	_sphere(ear_r, Vector3(0, 0.07, 0), 0.028, brown, Vector3(0.7, 1.6, 0.5))
	_sphere(ear_r, Vector3(0, 0.07, 0.012), 0.016, pink, Vector3(0.6, 1.5, 0.4))
	# Folded hind legs + small front legs.
	_sphere(hare, Vector3(-0.075, 0.06, -0.02), 0.05, brown_dark, Vector3(0.7, 0.8, 1.3))
	_sphere(hare, Vector3(0.075, 0.06, -0.02), 0.05, brown_dark, Vector3(0.7, 0.8, 1.3))
	_cyl(hare, Vector3(-0.04, 0.04, 0.09), 0.016, 0.08, brown_dark, 6).rotation.x = 0.5
	_cyl(hare, Vector3(0.04, 0.04, 0.09), 0.016, 0.08, brown_dark, 6).rotation.x = 0.5
	_idlers.append({"node": hare, "kind": "hare", "head": head, "ear_l": ear_l, "ear_r": ear_r, "body": body, "base_y": at.y, "phase": 2.1})

func _process(delta: float) -> void:
	# The duck floats in a slow circle on the pond, head leading.
	for drifter in _drifters:
		drifter.phase += drifter.speed * delta
		var node: Node3D = drifter.node
		var vx: float = -sin(drifter.phase) * drifter.rx
		var vz: float = cos(drifter.phase) * drifter.rz
		var center: Vector3 = drifter.center
		node.position = Vector3(center.x + cos(drifter.phase) * drifter.rx, center.y, center.z + sin(drifter.phase) * drifter.rz)
		node.rotation.y = atan2(vx, vz)
	# Idle life for the GDScript animals (wall-clock, like the birds):
	# kingfisher bobs + turns its head, frog breathes, hare twitches
	# its ears and breathes. All small, slow, never drifting.
	var t := Time.get_ticks_msec() / 1000.0
	for idler in _idlers:
		var node: Node3D = idler.node
		if not is_instance_valid(node):
			continue
		var ph: float = float(idler.phase)
		match String(idler.kind):
			"kingfisher":
				node.position.y = float(idler.base_y) + sin(t * 1.4 + ph) * 0.008
				if idler.has("head") and is_instance_valid(idler.head):
					(idler.head as Node3D).rotation.y = sin(t * 0.5 + ph) * 0.5
			"frog":
				if idler.has("body") and is_instance_valid(idler.body):
					var s := 1.0 + sin(t * 2.2 + ph) * 0.04
					(idler.body as Node3D).scale = Vector3(1.0, 0.45 * s, 1.25)
			"hare":
				if idler.has("body") and is_instance_valid(idler.body):
					var bs := 1.0 + sin(t * 1.1 + ph) * 0.03
					(idler.body as Node3D).scale = Vector3(0.75, 0.8 * bs, 1.25)
				if idler.has("ear_l") and is_instance_valid(idler.ear_l):
					(idler.ear_l as Node3D).rotation.x = sin(t * 0.9 + ph) * 0.12
				if idler.has("ear_r") and is_instance_valid(idler.ear_r):
					(idler.ear_r as Node3D).rotation.x = sin(t * 0.9 + ph + 0.7) * 0.12
				if idler.has("head") and is_instance_valid(idler.head):
					(idler.head as Node3D).rotation.y = sin(t * 0.4 + ph) * 0.25
