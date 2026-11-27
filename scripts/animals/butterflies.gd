extends Node3D
## Live flying butterflies, one flock per wing (Pro, 2026-11-28).
##
## GDScript-built: a small dark body with two coloured wings that
## visibly flap. Four colours — orange, blue, white, pink — picked in
## rotation so every room's butterfly looks different from its
## neighbour's. About 3–5 per wing (one per public room, plus two
## extra near the blossom and the garden corner in the entrance wing).
##
## They fly continuously: each one wanders a slow circle inside its
## own room's bounds with a soft sine bob, staying above the floor and
## below the ceiling. They never stop, never despawn while their wing
## is loaded, never block the player and never collide with anything —
## they are plain MeshInstance3Ds, purely ambient, and cost almost
## nothing (3 tiny meshes each).
##
## Single spawn hook: Butterflies.install(wing, plan), called by
## gallery_builder.build(). Single enable point: ENABLED below.

const ENABLED := true
const COLORS := [Color("ff8c1a"), Color("3a7bff"), Color("f5f5f5"), Color("ff7fb0")]
const PUBLIC_ROOMS := [0, 1, 2, 3]
## Hero butterflies (vinish.dev, CC BY 4.0 — see docs/JAPANESE_GRAPHICS.md
## for the credit lines): a real Blue Morpho and a real Monarch, each
## with a Fly animation clip. Two instances only — at ~17k tris each
## they are hero pieces, never a swarm; the cheap GDScript swarm below
## stays the everyday butterfly. The pack's 1DesignTool Blue Morpho is
## NOT used (its licence forbids redistribution).
const MORPHO_GLB := "res://assets/models/animals/butterfly-blue-morpho-vinish.glb"
const MONARCH_GLB := "res://assets/models/animals/butterfly-monarch-vinish.glb"

var _flies: Array = []
var _colour_index := 0

static func install(wing: Node3D, plan: RefCounted) -> void:
	if not ENABLED:
		return
	var flock := new()
	flock.name = "Butterflies"
	flock.add_to_group("butterflies")
	wing.add_child(flock)
	flock._spawn(plan)

func _spawn(plan: RefCounted) -> void:
	var rooms: Array = []
	for room in plan.rooms:
		# One butterfly per public room, plus the TV Room when the wing
		# has one (its id varies with the annex setting — never
		# hardcode it; read it off the plan).
		if int(room.id) in PUBLIC_ROOMS or str(room.name) == "TV Room":
			rooms.append(room)
	for room in rooms:
		var bounds := _largest_rect(room)
		if bounds.get_area() <= 0.0:
			continue
		var center := Vector3(bounds.get_center().x, 1.6, bounds.get_center().y)
		var height: float = room.height
		_add_butterfly(center, bounds, 1.0, maxf(1.4, height - 0.8), int(room.id))
	# Extra butterflies near the blossom (entrance) and the garden
	# corner (Garden Lounge), wandering inside those rooms' real
	# bounds so they never cross a wall in any wing variant.
	var room0 := _room_by_id(plan, 0)
	var room2 := _room_by_id(plan, 2)
	if room0 != null:
		_add_butterfly(Vector3(-4.5, 1.8, 2), _largest_rect(room0), 1.0, 3.0, 0)
	if room2 != null:
		_add_butterfly(Vector3(-20, 1.5, 40), _largest_rect(room2), 1.0, 3.0, 2)
	# Two hero butterflies: a real Blue Morpho by the entrance
	# blossom and a real Monarch in the garden corner, each flying
	# its own Fly clip. They join the same flock (same circle + bob
	# motion) — only their wings come from the GLB, not the pivots.
	if room0 != null:
		_add_hero_butterfly(MORPHO_GLB, Vector3(-4.5, 2.0, 2.5), _largest_rect(room0), 1.0)
	if room2 != null:
		_add_hero_butterfly(MONARCH_GLB, Vector3(-20, 1.7, 40.5), _largest_rect(room2), 1.5)

func _room_by_id(plan: RefCounted, id: int) -> Dictionary:
	for room in plan.rooms:
		if int(room.id) == id:
			return room
	return {}

func _largest_rect(room: Dictionary) -> Rect2:
	var bounds := Rect2()
	for rect: Rect2 in room.rects:
		if rect.get_area() > bounds.get_area():
			bounds = rect
	return bounds

func _add_butterfly(center: Vector3, bounds: Rect2, y_min: float, y_max: float, room_id: int) -> void:
	var fly := Node3D.new()
	fly.name = "Butterfly"
	fly.add_to_group("butterfly")
	fly.set_meta("room_id", room_id)
	add_child(fly)
	var color: Color = COLORS[_colour_index % COLORS.size()]
	_colour_index += 1
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.05, 0.04, 0.16)
	body.mesh = body_mesh
	body.material_override = _mat(Color(0.12, 0.1, 0.1))
	fly.add_child(body)
	var wing_mat := _mat(color)
	var pivot_l := Node3D.new()
	pivot_l.name = "WingPivotL"
	pivot_l.position = Vector3(-0.02, 0.02, 0)
	fly.add_child(pivot_l)
	var wing_l := MeshInstance3D.new()
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(0.16, 0.005, 0.12)
	wing_l.mesh = wing_mesh
	wing_l.material_override = wing_mat
	wing_l.position = Vector3(-0.09, 0, 0)
	pivot_l.add_child(wing_l)
	var pivot_r := Node3D.new()
	pivot_r.name = "WingPivotR"
	pivot_r.position = Vector3(0.02, 0.02, 0)
	fly.add_child(pivot_r)
	var wing_r := MeshInstance3D.new()
	wing_r.mesh = wing_mesh
	wing_r.material_override = wing_mat
	wing_r.position = Vector3(0.09, 0, 0)
	pivot_r.add_child(wing_r)
	_flies.append({
		"node": fly,
		"pivot_l": pivot_l,
		"pivot_r": pivot_r,
		"center": center,
		"bounds": bounds,
		"y_min": y_min,
		"y_max": y_max,
		"radius": 1.2 + float(_flies.size() % 3) * 0.5,
		"speed": 0.25 + float(_flies.size() % 4) * 0.05,
		"flap": 22.0 + float(_flies.size() % 3) * 3.0,
		"bob_amp": 0.25,
		"seed": float(_flies.size()) * 1.7,
		"phase": float(_flies.size()) * 1.3,
	})

static func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	return mat

static func _load_model(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("Butterflies: model missing: %s" % path)
		return null
	var scene: PackedScene = load(path)
	if scene == null:
		push_warning("Butterflies: model did not load: %s" % path)
		return null
	return scene.instantiate() as Node3D

## A hero butterfly: the real GLB model with its Fly clip looped.
## It flies the same circle + bob as the swarm; the clip flaps the
## wings, so its pivots are null and _process skips the flap.
func _add_hero_butterfly(glb: String, center: Vector3, bounds: Rect2, scale_value: float) -> void:
	var fly := _load_model(glb)
	if fly == null:
		return
	fly.name = "Butterfly"
	fly.add_to_group("butterfly")
	fly.set_meta("hero", true)
	fly.scale = Vector3.ONE * scale_value
	add_child(fly)
	var players := fly.find_children("*", "AnimationPlayer", true, false)
	var clip := ""
	if not players.is_empty():
		var player: AnimationPlayer = players[0]
		for clip_name in player.get_animation_list():
			if "fly" in clip_name.to_lower():
				clip = clip_name
				break
		if clip.is_empty() and not player.get_animation_list().is_empty():
			clip = player.get_animation_list()[0]
		if not clip.is_empty():
			var anim := player.get_animation(clip)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			player.play(clip)
	fly.set_meta("clip", clip)
	_flies.append({
		"node": fly,
		"pivot_l": null,
		"pivot_r": null,
		"center": center,
		"bounds": bounds,
		"y_min": 1.0,
		"y_max": 3.0,
		"radius": 1.2 + float(_flies.size() % 3) * 0.5,
		"speed": 0.25 + float(_flies.size() % 4) * 0.05,
		"flap": 0.0,
		"bob_amp": 0.25,
		"seed": float(_flies.size()) * 1.7,
		"phase": float(_flies.size()) * 1.3,
	})

func _process(delta: float) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	for fly in _flies:
		fly.phase += fly.speed * delta
		var node: Node3D = fly.node
		var at := Vector3(
			fly.center.x + cos(fly.phase) * fly.radius,
			clampf(fly.center.y + sin(fly.phase * 0.7 + fly.seed) * fly.bob_amp, fly.y_min, fly.y_max),
			fly.center.z + sin(fly.phase) * fly.radius * 0.7
		)
		# Stay inside the room: clamp to its bounds with a margin.
		var bounds: Rect2 = fly.bounds
		at.x = clampf(at.x, bounds.position.x + 0.5, bounds.end.x - 0.5)
		at.z = clampf(at.z, bounds.position.y + 0.5, bounds.end.y - 0.5)
		node.position = at
		node.rotation.y = -fly.phase
		# Hero butterflies flap via their GLB Fly clip, not pivots.
		if fly.pivot_l != null and fly.pivot_r != null:
			var flap := sin(time * fly.flap + fly.seed) * 0.9
			fly.pivot_l.rotation.z = flap
			fly.pivot_r.rotation.z = -flap
