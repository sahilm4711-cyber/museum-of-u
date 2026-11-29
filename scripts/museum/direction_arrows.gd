extends Node3D
## Phase 6 — directional arrows (master-prompt §7.5).
##
## Small gold chevron arrows at decision points along the real
## walkable routes of a wing: Eternal Gate -> entrance door ->
## Arrival Gallery -> the five realms -> the south annex rooms.
## N cycles the navigation target through the same 13 teleport
## destinations as teleport_map.gd; every arrow re-points along
## the shortest walkable route (BFS over the waypoint graph below)
## from its own spot to that target. When the player arrives
## within ARRIVAL_DIST of the target the target clears and the
## arrows disappear. Arrows are small (~0.3 m), float at eye
## level with a gentle bob/pulse, carry no collision, and never
## block an exhibit or the view.
##
## Waypoints are wing-local (x, z) metres, the same frame the
## realms / special rooms build in, so the node works in any
## wing (odd wings are mirrored by the wing basis, arrows included).
## Every graph edge was checked against the real layout:
##   - gate -> door -> arrival is the entrance axis (doorfix slab);
##   - arrival -> portal_w -> sculpture -> portal_court -> heart
##     follows the plan portals (gallery_plan.gd, variant 0);
##   - heart -> garden goes WEST of the atrium pond
##     (pond_west, x -19.5 — the direct line crosses the pond);
##   - gate -> tunnel -> walkway -> rooms follows the Phase 5
##     annex walkway and door connectors;
##   - gate -> celestial crosses the outdoor ground by the temple.
## Single spawn hook: DirectionArrows.install(wing, plan), called
## by gallery_builder.build() after the special rooms. Single
## enable point: ENABLED below. No new models, no networking.

const ENABLED := true

## The 13 teleport destinations, same names / targets as
## teleport_map.gd (wing-local; y is the teleport height).
const DESTINATIONS := [
	{"name": "Eternal Gate", "at": Vector2(0, -8), "target": Vector3(0, 0.34, -8)},
	{"name": "Heart of Sakura", "at": Vector2(-13, 28.5), "target": Vector3(-13, 0.04, 28.5)},
	{"name": "Ancient Japan", "at": Vector2(2.5, 12), "target": Vector3(2.5, 0.04, 12)},
	{"name": "Living Art", "at": Vector2(-19, 6), "target": Vector3(-19, 0.04, 6)},
	{"name": "Traditions", "at": Vector2(5, 33), "target": Vector3(5, 0.04, 33)},
	{"name": "Enchanted Garden", "at": Vector2(-20, 36), "target": Vector3(-20, 0.04, 36)},
	{"name": "Celestial Realm", "at": Vector2(8, -10), "target": Vector3(8, 0.04, -10)},
	{"name": "Sakura Tunnel", "at": Vector2(0, -22), "target": Vector3(0, 0.04, -22)},
	{"name": "Mirror Room", "at": Vector2(-13, -38), "target": Vector3(-13, 0.04, -38)},
	{"name": "Underwater", "at": Vector2(-13, -52), "target": Vector3(-13, 0.04, -52)},
	{"name": "Secret Library", "at": Vector2(13, -38), "target": Vector3(13, 0.04, -38)},
	{"name": "Festival Realm", "at": Vector2(13, -52), "target": Vector3(13, 0.04, -52)},
	{"name": "Mountain View", "at": Vector2(0, -64), "target": Vector3(0, 0.04, -64)},
]

## Waypoint graph (wing-local x, z). Nodes that are also
## destinations carry their destination index; the rest are
## junctions / decision points. Edges are walkable in both
## directions (all corridors / floors are two-way).
const NODES := [
	{"name": "gate", "at": Vector2(0, -8), "dest": 0},
	{"name": "door", "at": Vector2(0, 0), "dest": -1},
	{"name": "arrival", "at": Vector2(0, 6), "dest": -1},
	{"name": "ancient_japan", "at": Vector2(2.5, 12), "dest": 2},
	{"name": "portal_w", "at": Vector2(-6, 10.5), "dest": -1},
	{"name": "living_art", "at": Vector2(-19, 6), "dest": 3},
	{"name": "sculpture", "at": Vector2(-15, 12), "dest": -1},
	{"name": "portal_court", "at": Vector2(-16.5, 18), "dest": -1},
	{"name": "heart", "at": Vector2(-13, 28.5), "dest": 1},
	{"name": "pond_west", "at": Vector2(-19.5, 29), "dest": -1},
	{"name": "garden", "at": Vector2(-20, 36), "dest": 5},
	{"name": "portal_east", "at": Vector2(-6, 31.5), "dest": -1},
	{"name": "traditions", "at": Vector2(5, 33), "dest": 4},
	{"name": "celestial", "at": Vector2(8, -10), "dest": 6},
	{"name": "tunnel", "at": Vector2(0, -22), "dest": 7},
	{"name": "walkway", "at": Vector2(0, -38), "dest": -1},
	{"name": "mirror", "at": Vector2(-13, -38), "dest": 8},
	{"name": "library", "at": Vector2(13, -38), "dest": 10},
	{"name": "walkway_south", "at": Vector2(0, -52), "dest": -1},
	{"name": "underwater", "at": Vector2(-13, -52), "dest": 9},
	{"name": "festival", "at": Vector2(13, -52), "dest": 11},
	{"name": "mountain", "at": Vector2(0, -64), "dest": 12},
]
const EDGES := [
	[0, 1], [0, 13], [0, 14],
	[1, 2],
	[2, 3], [2, 4],
	[4, 5], [4, 6],
	[6, 7],
	[7, 8],
	[8, 9], [8, 11],
	[9, 10],
	[11, 12],
	[14, 15],
	[15, 16], [15, 17], [15, 18],
	[18, 19], [18, 20], [18, 21],
]

## Arrow spots: one chevron at each decision point (node index
## into NODES). The chevron sits at eye level, y 1.9.
const ARROW_NODES := [0, 1, 2, 4, 6, 7, 8, 11, 13, 14, 15, 18]
const ARROW_Y := 1.9
const ARRIVAL_DIST := 2.0

var _target := -1
var _arrows: Array = []
var _arrow_mats: Array = []
var _player: Node3D = null
var _t := 0.0

static func install(wing: Node3D, _plan: RefCounted) -> void:
	if not ENABLED:
		return
	var arrows := new()
	arrows.name = "DirectionArrows"
	arrows.add_to_group("direction_arrows")
	wing.add_child(arrows)
	arrows._build()

static func _gold_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("d4af37")
	m.roughness = 0.35
	m.metallic = 0.3
	m.emission_enabled = true
	m.emission = Color("ffdf80")
	m.emission_energy_multiplier = 0.6
	return m

## A small chevron: two thin arms meeting at a tip that points
## along the node's local -Z, so rotation.y = atan2(-dx, -dz)
## aims it at a direction (same convention as the player facing).
func _chevron(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	var mat := _gold_mat()
	_arrow_mats.append(mat)
	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.05, 0.02, 0.2)
		arm.mesh = box
		arm.material_override = mat
		# Tip at local z -0.12, arms splay back/out to z +0.02.
		arm.position = Vector3(side * 0.075, 0, -0.02)
		arm.rotation.y = side * deg_to_rad(38.0)
		node.add_child(arm)
	return node

func _build() -> void:
	for node_idx in ARROW_NODES:
		var at: Vector2 = NODES[node_idx]["at"]
		var chevron := _chevron(self, Vector3(at.x, ARROW_Y, at.y))
		chevron.visible = false
		_arrows.append({"node": chevron, "home": node_idx})

## BFS shortest path (node indices) from `from` to `to`.
func _path(from: int, to: int) -> Array:
	if from == to:
		return [from]
	var prev := {}
	var queue: Array = [from]
	prev[from] = -1
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		for e in EDGES:
			var nxt := -1
			if e[0] == cur:
				nxt = e[1]
			elif e[1] == cur:
				nxt = e[0]
			if nxt >= 0 and not prev.has(nxt):
				prev[nxt] = cur
				if nxt == to:
					var path: Array = [to]
					var step: int = to
					while prev[step] != -1:
						step = prev[step]
						path.push_front(step)
					return path
				queue.append(nxt)
	return []

func _node_for_destination(dest_idx: int) -> int:
	for i in NODES.size():
		if int(NODES[i]["dest"]) == dest_idx:
			return i
	return -1

## Direction (wing-local, y 0) an arrow at `home` node should
## point to walk toward destination `dest_idx`: the first step
## of the BFS route. Zero when already there / no route.
func direction_to(home: int, dest_idx: int) -> Vector3:
	var target_node := _node_for_destination(dest_idx)
	if target_node < 0 or home == target_node:
		return Vector3.ZERO
	var path := _path(home, target_node)
	if path.size() < 2:
		return Vector3.ZERO
	var a: Vector2 = NODES[int(path[0])]["at"]
	var b: Vector2 = NODES[int(path[1])]["at"]
	var d := (b - a)
	if d.length() < 0.01:
		return Vector3.ZERO
	return Vector3(d.x, 0, d.y).normalized()

## Cycle to the next destination (N key). Returns its name.
func cycle_target() -> String:
	_target = (_target + 1) % DESTINATIONS.size()
	_update_visibility()
	return str(DESTINATIONS[_target]["name"])

## Jump straight to a destination by name (render harness / tests).
func set_target_by_name(dest_name: String) -> String:
	for i in DESTINATIONS.size():
		if str(DESTINATIONS[i]["name"]) == dest_name:
			_target = i
			_update_visibility()
			return dest_name
	return ""

func clear_target() -> void:
	_target = -1
	_update_visibility()

func target_index() -> int:
	return _target

func target_name() -> String:
	if _target < 0:
		return ""
	return str(DESTINATIONS[_target]["name"])

func arrow_count() -> int:
	return _arrows.size()

func arrow_visible(i: int) -> bool:
	if i < 0 or i >= _arrows.size():
		return false
	return bool(_arrows[i]["node"].visible)

func arrow_home_node(i: int) -> int:
	if i < 0 or i >= _arrows.size():
		return -1
	return int(_arrows[i]["home"])

func arrow_yaw(i: int) -> float:
	if i < 0 or i >= _arrows.size():
		return 0.0
	return float(_arrows[i]["node"].rotation.y)

func _update_visibility() -> void:
	var show := _target >= 0
	for a in _arrows:
		(a["node"] as Node3D).visible = show

func _process(delta: float) -> void:
	_t += delta
	if _target < 0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	# Arrival: within ~2 m (horizontal) of the target -> clear.
	var dest: Dictionary = DESTINATIONS[_target]
	var target_global := to_global(dest["target"])
	var to: Vector3 = _player.global_position - target_global
	to.y = 0.0
	if to.length() <= ARRIVAL_DIST:
		var arrived := str(dest["name"])
		clear_target()
		var hud: Node = _player.get("hud_buttons")
		if hud != null and hud.has_method("show_toast"):
			hud.show_toast("Arrived at %s" % arrived)
		return
	# Re-point every arrow along the route to the target + bob.
	for i in _arrows.size():
		var a: Dictionary = _arrows[i]
		var node: Node3D = a["node"]
		var dir := direction_to(int(a["home"]), _target)
		if dir != Vector3.ZERO:
			node.rotation.y = atan2(-dir.x, -dir.z)
		node.position.y = ARROW_Y + sin(_t * 2.0 + float(i) * 1.1) * 0.05
	for m in _arrow_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 0.6 + 0.25 * sin(_t * 2.0)
