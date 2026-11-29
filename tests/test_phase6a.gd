extends SceneTree
## Phase 6A test (Worker A: directional arrows + secret rooms,
## museum scene level).
##
## Arrows: 12 gold chevrons at decision points; N cycles the 13
## teleport destinations (same order as teleport_map.gd); each
## arrow points at the first BFS step toward the target; arrival
## within 2 m clears the target and hides the arrows; a scripted
## walk follows the arrows gate -> tunnel -> walkway -> Mirror
## Room (through the walkway's west rail gap, z -37.3..-38.7 —
## a straight steer at the room centre wedges the body against
## the rail face, so the walk routes through explicit waypoints
## on the -38 line with a tight radius).
##
## Secrets: the library bookshelf prompt shows "E Open bookshelf"
## / "E Close bookshelf" near the shelf and hides away from it;
## E (through the real special_rooms._input path) opens the shelf
## and the concealed room is enterable; the shoji alcove in the
## Sculpture Hall opens on E, registers on the map only after
## discovery, and the concealed room registers only after its
## shelf is first opened (both hidden from the map before that).
##
## Mountain vista: the Phase 6 restore (ONE Fuji GLB far out +
## passing train, no old layered vista) replaced the Phase 5
## layered vista (3 far peaks, 5 foothills, 3 waterfall ribbons,
## 6 clouds) by Pro's order 2026-11-29.
## Run: godot --headless --path . -s res://tests/test_phase6a.gd -- --choice=male --photos="/home/hatch/Museum of U"
## (the --photos arg is needed because the test run redirects HOME
## — see the photo-library note in the report; without it the
## catalog is empty and unrelated checks fail).

const CharacterData = preload("res://scripts/player/character_data.gd")
const TeleportMap = preload("res://scripts/museum/teleport_map.gd")

const DESTINATIONS: Array[String] = [
	"Eternal Gate", "Heart of Sakura", "Ancient Japan", "Living Art",
	"Traditions", "Enchanted Garden", "Celestial Realm", "Sakura Tunnel",
	"Mirror Room", "Underwater", "Secret Library", "Festival Realm",
	"Mountain View",
]

var choice := "male"
var frames := 0
var started_msec := 0
var phase := 0
var phase_frame := 0
var world: Node
var player: Node
var manager: Node
var failures: Array[String] = []
var passes := 0

var wing0: Node3D = null
var rooms: Node3D = null
var alcove: Node3D = null
var arrows: Node = null
var _tm: CanvasLayer = null
var _walk_target := Vector3.ZERO
var _walk_radius := 1.0
var _walk_deadline_msec := 0
var _walk_idx := 0
var _wait_msec := 0

func _initialize() -> void:
	started_msec = Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--choice="):
			choice = arg.trim_prefix("--choice=")
	var problem := CharacterData.save_choice(choice)
	print("CHOICE_SAVED: ", choice, " problem='", problem, "'")
	world = load("res://scenes/museum/museum.tscn").instantiate()
	root.add_child(world)
	player = world.get_node("Player")
	manager = world.get_node("ChunkManager")

func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("PASS " + label)
	else:
		print("FAIL " + label)
		failures.append(label)

func finish() -> bool:
	Input.action_release("move_forward")
	if failures.is_empty():
		print("TEST_PHASE6A_RESULT: ALL PASS (%d checks, choice=%s)" % [passes, choice])
	else:
		print("TEST_PHASE6A_RESULT: %d FAILURES (%d passed): %s" % [failures.size(), passes, ", ".join(failures)])
		quit(1)
		return true
	print("TEST_PHASE6A_DONE")
	quit(0)
	return true

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))

func _floor_y(x: float, z: float) -> float:
	var hit := _ray(Vector3(x, 5, z), Vector3(x, -5, z))
	if hit.is_empty():
		return -999.0
	return (hit.position as Vector3).y

## True when a StaticBody3D box collider under `ancestor`
## contains the point (floor samples use y -0.1, inside a slab).
func _solid_under(ancestor: Node, point: Vector3) -> bool:
	for body in ancestor.find_children("*", "StaticBody3D", true, false):
		for shape_node in (body as StaticBody3D).find_children("*", "CollisionShape3D", false, false):
			var cs := shape_node as CollisionShape3D
			if cs.shape is BoxShape3D:
				var s := (cs.shape as BoxShape3D).size
				var aabb := cs.global_transform * AABB(Vector3(-s.x, -s.y, -s.z) * 0.5, s)
				if aabb.has_point(point):
					return true
	return false

# World AABB of a mesh (self + descendants), test_phase3 pattern.
func _world_aabb(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var candidates: Array = [node]
	candidates.append_array(node.find_children("*", "MeshInstance3D", true, false))
	for mi in candidates:
		if not (mi is MeshInstance3D):
			continue
		if (mi as MeshInstance3D).mesh == null:
			continue
		var wa: AABB = (mi as MeshInstance3D).get_global_transform() * (mi as MeshInstance3D).get_aabb()
		if first:
			box = wa
			first = false
		else:
			box = box.merge(wa)
	return box

func _mesh_material(mi: MeshInstance3D) -> Material:
	if mi.material_override != null:
		return mi.material_override
	if mi.mesh != null and mi.mesh is PrimitiveMesh:
		return (mi.mesh as PrimitiveMesh).material
	return null

# Count group members that live under `ancestor` (groups are
# global across wings; the ancestor filter scopes to wing 0).
func _count_in_group(group: String, ancestor: Node) -> int:
	var n := 0
	for member in get_nodes_in_group(group):
		if ancestor.is_ancestor_of(member as Node):
			n += 1
	return n

func _set_player(pos: Vector3, yaw: float) -> void:
	player.global_position = pos
	player.neck.rotation.y = yaw

func _yaw_to(target: Vector3) -> void:
	var to: Vector3 = target - player.global_position
	player.neck.rotation.y = atan2(-to.x, -to.z)

func _near_target_2d(target: Vector3, radius: float) -> bool:
	var d: Vector2 = Vector2(player.global_position.x - target.x, player.global_position.z - target.z)
	return d.length() <= radius

# Steer toward the target and walk; returns true on arrival.
func _walk_toward(target: Vector3, radius: float) -> bool:
	if _near_target_2d(target, radius):
		Input.action_release("move_forward")
		return true
	_yaw_to(target)
	Input.action_press("move_forward")
	return false

func _key_event(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	return ev

# True when `node` (or any ancestor up to `top`) is in `group`.
func _in_group_tree(node: Node, group: String, top: Node) -> bool:
	var cur := node
	while cur != null:
		if cur.is_in_group(group):
			return true
		if cur == top:
			return false
		cur = cur.get_parent()
	return false

func _process(_delta: float) -> bool:
	frames += 1
	phase_frame += 1
	match phase:
		0:
			if manager.initialized:
				phase = 1
				phase_frame = 0
			elif Time.get_ticks_msec() - started_msec > 90000:
				check(false, "manager initialized within 90s")
				return finish()
		1:
			if phase_frame == 1:
				var chunks: Dictionary = manager.active_chunks_snapshot()
				wing0 = chunks.get(Vector2i(0, 0))
				check(wing0 != null, "entrance wing (0) is loaded")
				if wing0 == null:
					return finish()
				rooms = wing0.get_node_or_null("SpecialRooms") as Node3D
				check(rooms != null, "wing 0 has a SpecialRooms node")
				alcove = wing0.get_node_or_null("HiddenAlcove") as Node3D
				check(alcove != null, "wing 0 has a HiddenAlcove node")
				arrows = wing0.get_node_or_null("DirectionArrows")
				check(arrows != null, "wing 0 has a DirectionArrows node")
				if rooms == null or alcove == null or arrows == null:
					return finish()
				check(arrows.arrow_count() == 12, "12 direction arrows exist at decision points (found %d)" % arrows.arrow_count())
				check(arrows.target_index() == -1, "no navigation target at start (arrows hidden)")
				for i in arrows.arrow_count():
					check(not arrows.arrow_visible(i), "arrow %d hidden with no target" % i)
				check(not rooms.is_shelf_open(), "bookshelf starts closed")
				check(not alcove.is_panel_open(), "shoji panel starts closed")
				var gb := FileAccess.get_file_as_string("res://scripts/museum/gallery_builder.gd")
				check(gb.contains("res://videos/video_20260408_150359.ogv"), "TV video path intact in gallery_builder.gd")
				phase = 2
				phase_frame = 0
		2:
			# N cycles the 13 destinations in teleport-map order,
			# then wraps to the first. The first cycle goes through
			# the real player N handler; the rest call the same
			# cycle_target() the handler calls.
			if phase_frame == 1:
				player._input(_key_event(KEY_N))
			elif phase_frame == 2:
				check(arrows.target_name() == "Eternal Gate", "N sets the first target: Eternal Gate (got %s)" % arrows.target_name())
				check(arrows.arrow_visible(0), "arrows appear once a target is set")
			elif phase_frame >= 3 and phase_frame <= 14:
				var idx := phase_frame - 2
				var got: String = arrows.cycle_target()
				check(got == DESTINATIONS[idx], "N cycle %d -> %s (got %s)" % [idx, DESTINATIONS[idx], got])
			elif phase_frame == 15:
				var got2: String = arrows.cycle_target()
				check(got2 == "Eternal Gate", "N cycle wraps to Eternal Gate after Mountain View (got %s)" % got2)
				check(arrows.target_index() == 0, "target index wraps to 0")
				phase = 3
				phase_frame = 0
		3:
			# Each arrow points at the FIRST BFS step toward the
			# target, not straight at it (arrows through walls
			# would be a fail). Yaw 0 = south (-z), PI = north,
			# PI/2 = west, from yaw = atan2(-dx, -dz). The
			# rotation is applied in the arrows' _process, so
			# the target is set one frame and the yaws are read
			# a few frames later, after re-pointing; the compare
			# is wraparound-tolerant (-PI and PI are the same).
			if phase_frame == 1:
				arrows.set_target_by_name("Mountain View")
			elif phase_frame == 5:
				check(_angle_close(arrows.arrow_yaw(10), 0.0), "walkway arrow points south for Mountain View (yaw %.3f)" % arrows.arrow_yaw(10))
				check(_angle_close(arrows.arrow_yaw(0), 0.0), "gate arrow points south for Mountain View (yaw %.3f)" % arrows.arrow_yaw(0))
				arrows.set_target_by_name("Living Art")
			elif phase_frame == 9:
				check(_angle_close(arrows.arrow_yaw(6), atan2(3.5, 10.5)), "heart arrow points to portal_court for Living Art (yaw %.3f)" % arrows.arrow_yaw(6))
				check(_angle_close(arrows.arrow_yaw(4), atan2(-9.0, 1.5)), "sculpture arrow points to portal_w for Living Art (yaw %.3f)" % arrows.arrow_yaw(4))
				arrows.set_target_by_name("Mirror Room")
			elif phase_frame == 13:
				check(_angle_close(arrows.arrow_yaw(11), PI), "walkway-south arrow points north for Mirror Room (yaw %.3f)" % arrows.arrow_yaw(11))
				check(_angle_close(arrows.arrow_yaw(10), PI / 2.0), "walkway arrow points west for Mirror Room (yaw %.3f)" % arrows.arrow_yaw(10))
				arrows.clear_target()
				check(arrows.target_index() == -1, "clear_target clears the target")
				for i in arrows.arrow_count():
					check(not arrows.arrow_visible(i), "arrow %d hides after clear" % i)
				phase = 4
				phase_frame = 0
		4:
			# Scripted walk: gate -> tunnel -> walkway -> Mirror
			# Room, following the arrows to the Mirror Room. The
			# last stretch goes through the walkway's west rail
			# gap (z -37.3..-38.7, the Mirror connector) — a
			# straight steer at the room centre from 13 m away
			# pins the body against the rail face and wedges it
			# in the corner, so the walk routes through explicit
			# waypoints on the -38 line with a tight radius.
			if phase_frame == 1:
				arrows.set_target_by_name("Mirror Room")
				_set_player(Vector3(0, 0.34, -8), 0.0)
				_walk_idx = 0
				_walk_target = Vector3(0, 0.04, -22)
				_walk_radius = 1.0
				_walk_deadline_msec = Time.get_ticks_msec() + 60000
				print("WALK start: gate -> Mirror Room, target set")
			elif phase_frame > 5:
				if Time.get_ticks_msec() > _walk_deadline_msec:
					Input.action_release("move_forward")
					check(false, "arrow walk reached waypoint %d within 60s (at %s)" % [_walk_idx, str(player.global_position)])
					return finish()
				if _walk_toward(_walk_target, _walk_radius):
					if _walk_idx == 0:
						_walk_idx = 1
						_walk_target = Vector3(0, 0.04, -38)
						_walk_radius = 1.0
						_walk_deadline_msec = Time.get_ticks_msec() + 60000
					elif _walk_idx == 1:
						_walk_idx = 2
						_walk_target = Vector3(-2, 0.04, -38)
						_walk_radius = 0.4
						_walk_deadline_msec = Time.get_ticks_msec() + 60000
					elif _walk_idx == 2:
						_walk_idx = 3
						_walk_target = Vector3(-4, 0.04, -38)
						_walk_radius = 0.4
						_walk_deadline_msec = Time.get_ticks_msec() + 60000
					elif _walk_idx == 3:
						_walk_idx = 4
						_walk_target = Vector3(-13, 0.04, -38)
						_walk_radius = 1.0
						_walk_deadline_msec = Time.get_ticks_msec() + 60000
					elif _walk_idx == 4:
						check(player.global_position.y > -0.5, "arrow walk never fell (y %.2f)" % player.global_position.y)
						phase = 5
						phase_frame = 0
		5:
			# Arrival within 2 m of the Mirror Room target clears
			# the target and hides the arrows (checked a few
			# frames after the walk ends, so _process has run).
			if phase_frame > 10:
				check(arrows.target_index() == -1, "arrival at Mirror Room clears the target")
				for i in arrows.arrow_count():
					check(not arrows.arrow_visible(i), "arrow %d hides after arrival" % i)
				phase = 6
				phase_frame = 0
		6:
			# Bookshelf prompt: shows near the shelf, with the
			# right text; the scan finds the shelf.
			if phase_frame == 1:
				_set_player(Vector3(13, 0, -41.5), 0.0)
			elif phase_frame > 30:
				check(player.bookshelf_prompt.visible, "bookshelf prompt shows near the shelf")
				check(str(player.bookshelf_prompt.text) == "E Open bookshelf", "bookshelf prompt reads 'E Open bookshelf' (got '%s')" % str(player.bookshelf_prompt.text))
				check(player._near_bookshelf != null, "bookshelf scan finds the shelf")
				phase = 7
				phase_frame = 0
		7:
			# The prompt hides away from the shelf (13 m away).
			if phase_frame == 1:
				_set_player(Vector3(13, 0, -30), 0.0)
			elif phase_frame > 30:
				check(not player.bookshelf_prompt.visible, "bookshelf prompt hides away from the shelf")
				check(player._near_bookshelf == null, "bookshelf scan finds nothing away from the shelf")
				phase = 8
				phase_frame = 0
		8:
			# E on the player alone must NOT toggle the shelf
			# (prompt-only): interact() no-ops here, no painting
			# view opens, shelf stays closed. Then E through the
			# real special_rooms._input path opens it.
			if phase_frame == 1:
				_set_player(Vector3(13, 0, -41.5), 0.0)
			elif phase_frame == 30:
				player.interact()
			elif phase_frame == 35:
				check(not rooms.is_shelf_open(), "player interact() does not toggle the bookshelf")
				check(not player._painting_view.viewing, "player interact() opens no painting view at the shelf")
				rooms._input(_key_event(KEY_E))
				_wait_msec = Time.get_ticks_msec()
			elif phase_frame > 35 and Time.get_ticks_msec() - _wait_msec > 2000:
				var shelf := rooms.get_node_or_null("SecretLibrary/SecretBookshelf") as Node3D
				if shelf == null:
					shelf = get_first_node_in_group("secret_bookshelf") as Node3D
				check(shelf != null and absf(shelf.position.x - rooms.shelf_open_x()) < 0.05, "shelf slid open on E (x %.2f, want %.2f)" % [shelf.position.x if shelf != null else -999.0, rooms.shelf_open_x()])
				check(_ray(Vector3(13, 1.1, -41.5), Vector3(13, 1.1, -46)).is_empty(), "open shelf clears the concealed doorway")
				check("Hidden Nook" in TeleportMap.discovered_secret_names(), "opening the shelf registers 'Hidden Nook' for the map")
				check(str(player.bookshelf_prompt.text) == "E Close bookshelf", "bookshelf prompt reads 'E Close bookshelf' once open (got '%s')" % str(player.bookshelf_prompt.text))
				_walk_target = Vector3(13, 0.04, -46)
				_walk_deadline_msec = Time.get_ticks_msec() + 20000
				phase = 9
				phase_frame = 0
		9:
			# Walk into the concealed room: real body, real
			# floor, and the floor is solid under its centre.
			# (The room is enclosed, so the floor check uses
			# _solid_under, not _floor_y — a top-down ray hits
			# the ceiling at y 4.7 instead.)
			if phase_frame > 5:
				if Time.get_ticks_msec() > _walk_deadline_msec:
					Input.action_release("move_forward")
					check(false, "concealed-room walk reached (13,-46) within 20s (at %s)" % str(player.global_position))
					return finish()
				if _walk_toward(_walk_target, 1.0):
					check(player.global_position.y > -0.5, "concealed-room walk never fell (y %.2f)" % player.global_position.y)
					check(_solid_under(rooms, Vector3(13, -0.1, -46)), "concealed room has a floor under its centre")
					rooms.set_shelf_open(false, true)
					phase = 10
					phase_frame = 0
		10:
			# Alcove: E does NOT fire from 6 m away; the prompt
			# shows near the panel with the right text.
			if phase_frame == 1:
				_set_player(Vector3(-10, 0, 10.5), PI * 0.5)
			elif phase_frame == 10:
				alcove._input(_key_event(KEY_E))
			elif phase_frame == 15:
				check(not alcove.is_panel_open(), "alcove E does not fire from 6 m away")
				_set_player(Vector3(-13, 0, 10.5), PI * 0.5)
			elif phase_frame > 45:
				check(player.panel_prompt.visible, "alcove panel prompt shows near the panel")
				check(str(player.panel_prompt.text) == "E Slide panel", "panel prompt reads 'E Slide panel' (got '%s')" % str(player.panel_prompt.text))
				check(player._near_panel != null, "panel scan finds the sliding panel")
				phase = 11
				phase_frame = 0
		11:
			# E through the real alcove._input path slides the
			# panel south; the doorway clears; the alcove
			# registers for the map; its floor is solid.
			if phase_frame == 1:
				alcove._input(_key_event(KEY_E))
				_wait_msec = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - _wait_msec > 4000:
				var panel := alcove.get_node_or_null("SlidingShojiPanel") as Node3D
				check(panel != null and absf(panel.position.z - alcove.panel_open_z()) < 0.05, "open panel slid south (z %.2f, want %.2f)" % [panel.position.z if panel != null else -999.0, alcove.panel_open_z()])
				check(_ray(Vector3(-13, 1.1, 10.5), Vector3(-17, 1.1, 10.5)).is_empty(), "open panel clears the alcove doorway")
				check("Shoji Alcove" in TeleportMap.discovered_secret_names(), "opening the panel registers 'Shoji Alcove' for the map")
				# The pocket stands on the Sculpture Hall floor
				# (built by the wing, not by the alcove).
				check(_solid_under(wing0, Vector3(-16.2, -0.1, 10.5)), "alcove pocket has a floor under its centre")
				_walk_target = Vector3(-16.2, 0.04, 10.5)
				_walk_deadline_msec = Time.get_ticks_msec() + 20000
				phase = 12
				phase_frame = 0
		12:
			# Walk into the pocket: real body, west wall solid,
			# and the prompt now offers to close the panel.
			if phase_frame > 5:
				if Time.get_ticks_msec() > _walk_deadline_msec:
					Input.action_release("move_forward")
					check(false, "alcove walk reached (-16.2,10.5) within 20s (at %s)" % str(player.global_position))
					return finish()
				if _walk_toward(_walk_target, 1.0):
					check(player.global_position.y > -0.5, "alcove walk never fell (y %.2f)" % player.global_position.y)
					check(_solid_under(alcove, Vector3(-17.4, 1.2, 10.5)), "alcove west wall is solid")
					check(str(player.panel_prompt.text) == "E Close panel", "panel prompt reads 'E Close panel' once open (got '%s')" % str(player.panel_prompt.text))
					alcove.set_panel_open(false, true)
					phase = 13
					phase_frame = 0
		13:
			# Map: discovered secrets are HIDDEN until discovered.
			if phase_frame == 1:
				root.size = Vector2i(1920, 1200)
				TeleportMap.reset_discovered_secrets()
				_tm = TeleportMap.new()
				root.add_child(_tm)
				_tm._player = player
				_tm._manager = manager
				_tm._seed = GameSettings.active_seed()
				_tm._annexes = bool(GameSettings.value("layout.museum_annexes"))
				_tm._wing = 0
				_tm._open = true
				_tm.visible = true
				_tm._rebuild()
			elif phase_frame == 3:
				var names := _map_names()
				check(not ("Hidden Nook" in names), "map hides 'Hidden Nook' before its shelf is opened")
				check(not ("Shoji Alcove" in names), "map hides 'Shoji Alcove' before its panel is opened")
				check(names.size() == 13, "map offers exactly the 13 destinations before discovery (found %d)" % names.size())
				phase = 14
				phase_frame = 0
		14:
			# Map: after discovery both secrets appear exactly
			# once, 15 buttons total, zero overlaps, all 13
			# originals still present.
			if phase_frame == 1:
				TeleportMap.register_discovered_secret("Hidden Nook", Vector3(13, 0.04, -46))
				TeleportMap.register_discovered_secret("Shoji Alcove", Vector3(-16.2, 0.04, 10.5))
				# A duplicate registration must not duplicate.
				TeleportMap.register_discovered_secret("Hidden Nook", Vector3(13, 0.04, -46))
				_tm._rebuild()
			elif phase_frame == 3:
				var names2 := _map_names()
				check(names2.count("Hidden Nook") == 1, "map offers 'Hidden Nook' exactly once after discovery")
				check(names2.count("Shoji Alcove") == 1, "map offers 'Shoji Alcove' exactly once after discovery")
				check(names2.size() == 15, "map offers 13 + 2 discovered destinations (found %d)" % names2.size())
				for want in DESTINATIONS:
					check(want in names2, "map still offers '%s'" % want)
				_check_map_overlaps()
				phase = 15
				phase_frame = 0
		15:
			# Mountain vista (Phase 6 restore): ONE Fuji GLB far out
			# + passing train, no old layered vista. Pro 2026-11-29.
			if phase_frame == 1:
				var mtn := rooms.get_node_or_null("MountainRoom") as Node3D
				check(mtn != null, "MountainRoom exists")
				if mtn == null:
					return finish()
				check(_count_in_group("mountain_falls", mtn) == 0, "mountain room has no waterfall ribbons (found %d)" % _count_in_group("mountain_falls", mtn))
				check(_count_in_group("mountain_clouds", mtn) <= 2, "mountain room has at most 2 faint clouds (found %d)" % _count_in_group("mountain_clouds", mtn))
				var fuji := rooms.get_node_or_null("MountainRoom/Fuji") as Node3D
				check(fuji != null, "Fuji group exists in the mountain room")
				var peaks := 0
				var fuji_textured := false
				for mi in mtn.find_children("*", "MeshInstance3D", true, false):
					var a2 := _world_aabb(mi as MeshInstance3D)
					if a2.get_center().z < -200.0 and a2.size.y > 8.0:
						peaks += 1
				if fuji != null:
					for mi2 in fuji.find_children("*", "MeshInstance3D", true, false):
						# _mesh_material() returns null for imported
						# GLB meshes, so read the surface material.
						var mat2 := (mi2 as MeshInstance3D).get_active_material(0)
						if mat2 is StandardMaterial3D and (mat2 as StandardMaterial3D).albedo_texture != null:
							fuji_textured = true
				check(peaks == 1, "exactly one far mountain in the vista (found %d)" % peaks)
				check(fuji_textured, "Fuji mesh carries its photographic snow texture")
				var peak_y: float = rooms.fuji_peak_y()
				check(peak_y > 45.0 and peak_y < 55.0, "Fuji apex is a distant ~50 m peak (%.1f)" % peak_y)
				var snow_y: float = rooms.fuji_snow_line_y()
				check(snow_y > 20.0 and snow_y < 30.0, "Fuji snow line sits well above the train (%.1f)" % snow_y)
				# Train: exists, moves across the view, passes
				# periodically with a clear gap, then repeats.
				var train := rooms.get_node_or_null("MountainRoom/MountainTrain") as Node3D
				check(train != null, "mountain train exists")
				check(rooms.train_x_at(0.0) == -150.0, "train starts a pass at the west end (x %.1f)" % rooms.train_x_at(0.0))
				check(rooms.train_x_at(12.0) == 0.0, "train is centred mid-pass (x %.1f)" % rooms.train_x_at(12.0))
				check(rooms.train_x_at(12.0) != rooms.train_x_at(0.0), "train moves across the window view")
				check(rooms.train_visible_at(12.0), "train is visible mid-pass")
				check(not rooms.train_visible_at(40.0), "train is gone in the gap between passes")
				check(is_nan(rooms.train_x_at(40.0)), "train has no position in the gap")
				check(rooms.train_x_at(55.0 + 6.0) == rooms.train_x_at(6.0), "train pass repeats after one period")
				if train != null:
					rooms.set_train_time(12.0)
					check(train.visible, "train is visible at mid-pass (t=12)")
					var ta := _world_aabb(train)
					check(ta.end.y < snow_y, "train top (%.1f) stays below the Fuji snow line (%.1f)" % [ta.end.y, snow_y])
					rooms.set_train_time(40.0)
					check(not train.visible, "train is hidden in the gap (t=40)")
				return finish()
	return false

# True when two yaws are the same angle (wraparound-tolerant:
# -PI and PI are the same direction).
func _angle_close(a: float, b: float) -> bool:
	return absf(wrapf(a - b, -PI, PI)) < 0.05

func _map_names() -> Array[String]:
	# Destinations live ONLY in the special grid; the map area
	# holds room buttons, which are not destinations.
	var names: Array[String] = []
	for child in _tm._special_grid.get_children():
		if child is Button:
			names.append(str((child as Button).text))
	return names

func _check_map_overlaps() -> void:
	var special: Array = []
	var room: Array = []
	for child in _tm._map_area.get_children():
		if child is Button:
			room.append({"name": str((child as Button).text), "rect": (child as Button).get_global_rect()})
	for child in _tm._special_grid.get_children():
		if child is Button:
			special.append({"name": str((child as Button).text), "rect": (child as Button).get_global_rect()})
	for i in special.size():
		for j in range(i + 1, special.size()):
			var a: Rect2 = special[i].rect
			var b: Rect2 = special[j].rect
			check(not a.intersects(b), "map: '%s' does not overlap '%s'" % [special[i].name, special[j].name])
		for r in room:
			var a2: Rect2 = special[i].rect
			var b2: Rect2 = r.rect
			check(not a2.intersects(b2), "map: '%s' does not overlap room '%s'" % [special[i].name, r.name])
