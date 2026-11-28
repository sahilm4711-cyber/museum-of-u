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
##   by the pond, idle clip.
## - Duck, floating on the pond, idle clip, slow circle drift.
## - Glass frog, on the pond edge, idle clip.
## - Hare (usagi, the moon rabbit), in the garden by the zen area,
##   idle clip.
## All four face +Z as imported (verified by the animal search), so
## the yaw turns them toward the pond / room centre. No collision,
## nothing blocks the player, the dog, the doors or the TVs. The duck
## is the only one that moves (slow circle in _process); the rest
## idle in place. Full wandering animal AI is Phase 7 work.
##
## Single spawn hook: GardenAnimals.install(wing, plan), called by
## gallery_builder.build(). Single enable point: ENABLED below.

const ENABLED := true
const KINGFISHER_GLB := "res://assets/models/animals/kingfisher-gobkit.glb"
const DUCK_GLB := "res://assets/models/animals/duck-gobkit.glb"
const FROG_GLB := "res://assets/models/animals/glassfrog-gobkit.glb"
const HARE_GLB := "res://assets/models/animals/hare-gobkit.glb"

var _drifters: Array = []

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

func _spawn(_plan: RefCounted) -> void:
	var pond_center := Vector3(-21.2, 0, 40.3)
	_add_animal("Kingfisher", KINGFISHER_GLB, Vector3(-20.0, 0, 39.0), 4.0, pond_center, "idle", false)
	# Duck floats on the pond: its authored origin sits ~0.25 m above its
	# feet (geometry spans y -0.25..+0.22 at scale 0.001), so node y 0.17
	# put its feet 0.08 m UNDER the floor. 0.55 puts the feet at the
	# water line (~0.30) inside the 0.83 m pond basin. (Phase 2 fix.)
	_add_animal("Duck", DUCK_GLB, pond_center + Vector3(0, 0.55, 0), 0.001, pond_center, "idle", true)
	_add_animal("Frog", FROG_GLB, Vector3(-20.5, 0.20, 40.8), 4.0, pond_center, "idle", false)
	_add_animal("Hare", HARE_GLB, Vector3(-17.0, 0, 39.5), 8.0, Vector3(-18, 0, 40.3), "idle", false)

func _add_animal(species: String, glb: String, at: Vector3, scale_value: float, face_at: Vector3, clip_wanted: String, drifts: bool) -> void:
	var animal := _load_model(glb)
	if animal == null:
		return
	animal.name = species
	animal.position = at
	animal.scale = Vector3.ONE * scale_value
	animal.rotation.y = atan2(face_at.x - at.x, face_at.z - at.z)
	animal.add_to_group("garden_animal")
	animal.set_meta("species", species)
	add_child(animal)
	var clip := _play_clip(animal, clip_wanted)
	animal.set_meta("clip", clip)
	if drifts:
		_drifters.append({
			"node": animal,
			"center": at,
			"rx": 0.6,
			"rz": 0.4,
			"speed": 0.1,
			"phase": 0.0,
		})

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
