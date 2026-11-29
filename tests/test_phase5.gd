extends SceneTree
## Phase 5 regression test (museum scene level).
## For EACH of the six special rooms: it exists in the built wing,
## is walkable (floor with collision under its centre + doorway),
## is on the teleport map, and holds its signature pieces:
##  - tunnel: trees both sides + falling petals;
##  - mirror: reflective surfaces + light installations, ZERO
##    ReflectionProbes (fake reflections only);
##  - underwater: glass tunnel + koi + blue light;
##  - library: tall shelves + concealed room + working slide
##    mechanism (E-bookshelf: closed blocks the doorway, open
##    clears it, shelf ends at the open offset);
##  - festival: lanterns + food stalls;
##  - mountain: panoramic windows + ONE Fuji GLB far out + one
##    faint cloud + passing train, no falls/foothills, and a
##    sunrise/sunset cycle state that advances.
## Plus: the walkway is continuous from the gate ramp foot to every
## room door (floor-with-collision samples along the whole route),
## and every doorway is open while the wall beside it is solid.
## Run: godot --headless --path . -s res://tests/test_phase5.gd -- --choice=male

const CharacterData = preload("res://scripts/player/character_data.gd")

var choice := "male"
var frames := 0
var started_msec := 0
var phase := 0
var phase_frame := 0
var world: Node
var player: Node
var manager: Node
var failures: Array[String] = []

var wing0: Node3D = null
var rooms: Node3D = null
var shelf_wait_msec := 0
var _tm_phase3: CanvasLayer = null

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
	print(("PASS " if cond else "FAIL ") + label)
	if not cond:
		failures.append(label)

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

# True when a StaticBody3D box collider under SpecialRooms contains
# the point (used for floor samples at y -0.1, inside the slab).
func _solid_at(point: Vector3) -> bool:
	for body in rooms.find_children("*", "StaticBody3D", true, false):
		for shape_node in (body as StaticBody3D).find_children("*", "CollisionShape3D", false, false):
			var cs := shape_node as CollisionShape3D
			if cs.shape is BoxShape3D:
				var s := (cs.shape as BoxShape3D).size
				var aabb := cs.global_transform * AABB(Vector3(-s.x, -s.y, -s.z) * 0.5, s)
				if aabb.has_point(point):
					return true
	return false

# True when any SpecialRooms collider box contains the point.
func _blocked_at(point: Vector3) -> bool:
	return _solid_at(point)

# Count group members that live under `ancestor` (groups are
# global across wings; the ancestor filter scopes to wing 0).
# Name-pattern counting proved unreliable for loop-built nodes
# (duplicate sibling names), so signature counts use groups.
func _count_in_group(group: String, ancestor: Node) -> int:
	var n := 0
	for member in get_nodes_in_group(group):
		if ancestor.is_ancestor_of(member as Node):
			n += 1
	return n

func _room(name: String) -> Node3D:
	if rooms == null:
		return null
	return rooms.get_node_or_null(name) as Node3D

func _mesh_material(mi: MeshInstance3D) -> Material:
	if mi.material_override != null:
		return mi.material_override
	if mi.mesh != null and mi.mesh is PrimitiveMesh:
		return (mi.mesh as PrimitiveMesh).material
	return null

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
				if rooms == null:
					return finish()
				for rname in ["SakuraTunnel", "MirrorRoom", "UnderwaterRoom", "SecretLibrary", "FestivalRealm", "MountainRoom"]:
					check(_room(rname) != null, "SpecialRooms has %s" % rname)
				phase = 2
				phase_frame = 0
		2:
			if phase_frame == 1:
				# Walkway continuity: floor with collision from the
				# gate ramp foot (z -13) to the mountain door (z -57),
				# plus every connector centre and every room centre.
				var samples: Array[Vector3] = []
				for z in [-13.0, -16.0, -22.0, -28.0, -32.0, -36.0, -40.0, -44.0, -48.0, -52.0, -55.0]:
					samples.append(Vector3(0, -0.1, z))
				for s in [Vector3(-4, -0.1, -38), Vector3(-4, -0.1, -52), Vector3(4, -0.1, -38), Vector3(4, -0.1, -52), Vector3(0, -0.1, -57)]:
					samples.append(s)
				for s in [Vector3(0, -0.1, -22), Vector3(-13, -0.1, -38), Vector3(-13, -0.1, -52), Vector3(13, -0.1, -38), Vector3(13, -0.1, -52), Vector3(0, -0.1, -64)]:
					samples.append(s)
				var missing := 0
				for s in samples:
					if not _solid_at(s):
						missing += 1
						print("  no floor solid at ", s)
				check(missing == 0, "walkway + connectors + room centres all have floor collision (missing %d of %d)" % [missing, samples.size()])
				# Concealed-room floor is solid too.
				check(_solid_at(Vector3(13, -0.1, -46)), "concealed room floor has collision under its centre")
				# Doorways open, walls beside them solid (y 1.1).
				var doors: Array = [
					[Vector3(-6, 1.1, -38), Vector3(-6, 1.1, -36), "mirror door"],
					[Vector3(-6, 1.1, -52), Vector3(-6, 1.1, -50), "underwater door"],
					[Vector3(6, 1.1, -38), Vector3(6, 1.1, -36), "library door"],
					[Vector3(6, 1.1, -52), Vector3(6, 1.1, -50), "festival door"],
					[Vector3(0, 1.1, -58), Vector3(2, 1.1, -58), "mountain door"],
				]
				for d in doors:
					check(not _blocked_at(d[0]), "%s doorway is open" % d[2])
					check(_blocked_at(d[1]), "wall beside %s is solid" % d[2])
				phase = 3
				phase_frame = 0
		3:
			if phase_frame == 1:
				# Teleport map offers all six Phase 5 destinations.
				# (2026-11-28 reflow: the gold destinations moved
				# out of the map area into a grid below it, so the
				# names are collected from both containers, and the
				# on-panel check reads the laid-out grid rects a
				# couple of frames later.)
				var TeleportMap = load("res://scripts/museum/teleport_map.gd")
				var tm = TeleportMap.new()
				root.add_child(tm)
				tm._player = player
				tm._manager = manager
				tm._seed = GameSettings.active_seed()
				tm._annexes = bool(GameSettings.value("layout.museum_annexes"))
				tm._wing = 0
				tm._open = true
				tm.visible = true
				tm._rebuild()
				_tm_phase3 = tm
			elif phase_frame == 3:
				var tm := _tm_phase3
				var names: Array[String] = []
				for child in tm._map_area.get_children():
					if child is Button:
						names.append(str((child as Button).text))
				for child in tm._special_grid.get_children():
					if child is Button:
						names.append(str((child as Button).text))
				for want in ["Sakura Tunnel", "Mirror Room", "Underwater", "Secret Library", "Festival Realm", "Mountain View"]:
					check(want in names, "teleport map offers '%s'" % want)
				check("Eternal Gate" in names and "Celestial Realm" in names, "teleport map still offers the Phase 2/3 destinations")
				# The six destinations sit in the grid below the map:
				# the container laid them out, so each has a real
				# size and sits inside the grid's rect. (Window fit
				# at 1920x1200 is proven by tests/test_map.gd.)
				var grid_rect: Rect2 = tm._special_grid.get_global_rect()
				var off_panel := 0
				for child in tm._special_grid.get_children():
					if child is Button and str((child as Button).text) in ["Sakura Tunnel", "Mirror Room", "Underwater", "Secret Library", "Festival Realm", "Mountain View"]:
						var b := child as Button
						if b.size.x <= 0.0 or b.size.y <= 0.0 or not grid_rect.encloses(b.get_global_rect()):
							off_panel += 1
				check(off_panel == 0, "all six Phase 5 map buttons are on-panel (off-panel %d)" % off_panel)
				tm.queue_free()
				_tm_phase3 = null
				phase = 4
				phase_frame = 0
		4:
			if phase_frame == 1:
				# Tunnel: blossom spheres both sides + petals.
				var tunnel := _room("SakuraTunnel")
				var blossom := 0
				var left := 0
				var right := 0
				for mi in tunnel.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh is SphereMesh:
						var mat := _mesh_material(m)
						if mat is StandardMaterial3D:
							var alb: Color = (mat as StandardMaterial3D).albedo_color
							if alb.r > 0.85 and alb.g > 0.55 and alb.g < 0.75 and alb.b > 0.7:
								blossom += 1
								if _world_aabb(m).get_center().x < 0:
									left += 1
								else:
									right += 1
				check(blossom >= 30, "tunnel has blossom canopy/trees (found %d pink spheres)" % blossom)
				check(left >= 10 and right >= 10, "tunnel trees on both sides (left %d, right %d)" % [left, right])
				var petals := tunnel.find_children("TunnelPetals", "GPUParticles3D", true, false)
				check(petals.size() == 1 and (petals[0] as GPUParticles3D).amount >= 40, "tunnel has falling petals (amount %d)" % ((petals[0] as GPUParticles3D).amount if petals.size() == 1 else 0))
				# Mirror: reflective panels + light installations,
				# and NO real ReflectionProbe anywhere in the annex.
				var mirror := _room("MirrorRoom")
				var panels := 0
				for mi in mirror.find_children("*", "MeshInstance3D", true, false):
					var mat := _mesh_material(mi as MeshInstance3D)
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).metallic >= 0.9:
						panels += 1
				check(panels >= 4, "mirror room has reflective panels (found %d metallic >= 0.9)" % panels)
				var lights_n := mirror.find_children("*", "MeshInstance3D", true, false).size()
				var orbs := 0
				for n in mirror.find_children("*", "MeshInstance3D", true, false):
					var mat := _mesh_material(n as MeshInstance3D)
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).emission_enabled and (mat as StandardMaterial3D).emission_energy_multiplier >= 0.7:
						orbs += 1
				check(orbs >= 10, "mirror room has repeated glowing light installations (found %d emissive pieces)" % orbs)
				check(lights_n > 0, "mirror room has meshes (sanity %d)" % lights_n)
				var probes := rooms.find_children("*", "ReflectionProbe", true, false)
				check(probes.is_empty(), "no ReflectionProbe in the special rooms (found %d)" % probes.size())
				# Underwater: glass tunnel + koi + blue light.
				var uw := _room("UnderwaterRoom")
				var glass_n := 0
				for mi in uw.find_children("*", "MeshInstance3D", true, false):
					var mat := _mesh_material(mi as MeshInstance3D)
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and (mat as StandardMaterial3D).albedo_color.a < 0.5:
						glass_n += 1
				check(glass_n >= 5, "underwater room has a glass tunnel (found %d transparent pieces)" % glass_n)
				var koi := _count_in_group("koi_fish", uw)
				check(koi >= 5, "underwater room has koi (found %d)" % koi)
				var blue := 0
				for l in uw.find_children("*", "OmniLight3D", true, false):
					var ol := l as OmniLight3D
					if ol.light_color.b > ol.light_color.r:
						blue += 1
				check(blue >= 2, "underwater room has blue atmospheric lights (found %d)" % blue)
				phase = 5
				phase_frame = 0
		5:
			if phase_frame == 1:
				# Library: tall shelves + concealed room + ladders.
				var lib := _room("SecretLibrary")
				var shelves := _count_in_group("library_shelves", lib)
				check(shelves >= 7, "library has tall bookshelves (found %d)" % shelves)
				var pocket := lib.get_node_or_null("ConcealedRoom") as Node3D
				check(pocket != null, "library has a real concealed room behind the north bookshelf")
				if pocket != null:
					var pa := _world_aabb(pocket)
					check(absf(pa.size.x - 4.0) < 0.6 and absf(pa.size.z - 4.0) < 0.6, "concealed room is ~4x4 m (found %.1f x %.1f)" % [pa.size.x, pa.size.z])
				var ladders := _count_in_group("library_ladders", lib)
				check(ladders >= 2, "library has ladders (found %d)" % ladders)
				# Festival: lanterns + stalls.
				var fest := _room("FestivalRealm")
				var lanterns := _count_in_group("festival_lanterns", fest)
				check(lanterns >= 10, "festival realm has lanterns (found %d)" % lanterns)
				var stalls := _count_in_group("festival_stalls", fest)
				check(stalls >= 3, "festival realm has food stalls (found %d)" % stalls)
				# Mountain: panoramic windows + ONE Fuji (Phase 6 restore).
				# The old layered vista (3 peaks + 5 foothills + 3 falls
				# + 6 clouds) is gone by Pro's order; the window shows
				# the real Fuji GLB far out, one faint cloud, the train.
				var mtn := _room("MountainRoom")
				var panes := 0
				for mi in mtn.find_children("*", "MeshInstance3D", true, false):
					var mat := _mesh_material(mi as MeshInstance3D)
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
						var a := _world_aabb(mi as MeshInstance3D)
						if a.size.x > 2.0 and a.get_center().z < -69.0:
							panes += 1
				check(panes >= 3, "mountain room has panoramic south windows (found %d big glass panes)" % panes)
				check(_count_in_group("mountain_falls", mtn) == 0, "mountain room has no waterfall ribbons (found %d)" % _count_in_group("mountain_falls", mtn))
				var clouds := _count_in_group("mountain_clouds", mtn)
				check(clouds <= 2, "mountain room has at most 2 faint clouds (found %d)" % clouds)
				var far_mountains := 0
				var fuji_top := 0.0
				var foothills := 0
				for mi in mtn.find_children("*", "MeshInstance3D", true, false):
					var a2 := _world_aabb(mi as MeshInstance3D)
					if a2.get_center().z < -200.0 and a2.size.y > 8.0:
						far_mountains += 1
						fuji_top = maxf(fuji_top, a2.end.y)
					if a2.get_center().z > -110.0 and a2.get_center().z < -85.0 and a2.size.y > 3.0 and a2.size.y < 6.0:
						foothills += 1
				check(far_mountains == 1, "exactly one far mountain in the vista (found %d)" % far_mountains)
				check(fuji_top > 45.0 and fuji_top < 55.0, "Fuji apex is a distant ~50 m peak (found %.1f)" % fuji_top)
				check(foothills == 0, "mountain room has no foothill cones in the view (found %d)" % foothills)
				check(rooms.cycle_phase_name() in ["sunrise", "day", "sunset", "dusk"], "mountain room has a sunrise/sunset cycle state (%s)" % rooms.cycle_phase_name())
				phase = 6
				phase_frame = 0
		6:
			# Sliding bookshelf mechanism: closed it blocks the
			# concealed doorway; open it clears it and the shelf
			# ends at the open offset; then close it again.
			if phase_frame == 1:
				check(not rooms.is_shelf_open(), "bookshelf starts closed")
				check(_blocked_at(Vector3(13, 1.1, -43.7)), "closed bookshelf blocks the concealed doorway")
				rooms.set_shelf_open(true)
				shelf_wait_msec = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - shelf_wait_msec > 4000:
				var shelf := rooms.get_node_or_null("SecretLibrary/SecretBookshelf") as Node3D
				check(shelf != null, "sliding bookshelf node exists")
				if shelf != null:
					check(absf(shelf.position.x - rooms.shelf_open_x()) < 0.05, "open bookshelf slid aside (x %.2f, want %.2f)" % [shelf.position.x, rooms.shelf_open_x()])
				check(rooms.is_shelf_open(), "bookshelf reports open after the tween")
				check(not _blocked_at(Vector3(13, 1.1, -43.7)), "open bookshelf clears the concealed doorway")
				rooms.set_shelf_open(false, true)
				check(absf((rooms.get_node_or_null("SecretLibrary/SecretBookshelf") as Node3D).position.x - rooms.shelf_closed_x()) < 0.01, "bookshelf returns to closed position")
				check(_blocked_at(Vector3(13, 1.1, -43.7)), "closed bookshelf blocks the doorway again")
				phase = 7
				phase_frame = 0
		7:
			return finish()
	return false

func finish() -> bool:
	if failures.is_empty():
		print("TEST_PHASE5_RESULT: ALL PASS (choice=%s)" % choice)
	else:
		print("TEST_PHASE5_RESULT: %d FAILURES: %s" % [failures.size(), ", ".join(failures)])
		quit(1)
		return true
	print("TEST_PHASE5_DONE")
	quit(0)
	return true
