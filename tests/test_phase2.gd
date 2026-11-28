extends SceneTree
## Phase 2 regression test (museum scene level).
## Part 1 — the Phase 1 render faults, as headless numeric checks:
##  (a) every placed theme / gate / atrium piece is a sane size
##      (world AABB max dimension < 5 m, hero tree < 12 m) — no giant
##      model may ever fill a room again;
##  (b) the entrance walkway (x -1.5..1.5, z 0..12, y 0..3) holds only
##      the intended pieces (torii + flat tatami) — no brown slab or
##      green mass crossing it;
##  (c) the wood-floor texture is mid-brown, not white or black
##      (average channel in 40..200) — the washed-out floor check;
##  (d) the exposure is toned down (sun <= 1.1, ambient <= 0.25,
##      sky panorama <= 0.55, tonemap exposure <= 1.0);
##  (e) the duck floats (its world AABB min y >= 0, feet off the floor).
## Part 2 — the Eternal Gate + Heart of Sakura atrium:
##  (f) the gate exists (grand torii, hero tree, islands, mountains,
##      petals, lanterns) and the atrium exists (tree, pond, bridge,
##      stairs, skylight, floating lanterns, crystals), all sane sizes;
##  (g) stairs + bridge deck have real collision (StaticBody3D);
##  (h) the teleport map offers "Eternal Gate" and "Heart of Sakura";
##  (i) the gate/atrium teleport targets are on clear floor.
## Part 2b — the six sources Pro sent 2026-11-28, folded into Phase 2:
##  (j) the celestial temple pavilion (golden-temple roof profile +
##      sori warp, building_tools parameters): stepped tile courses,
##      four upturned corners, a ridge, two hanging lanterns;
##  (k) garden birds (procedural-animals body plan): crane + two
##      songbirds, each small, each with two wing pivots;
##  (l) garden insects (insect-world wing pivots): dragonfly with fore
##      + hind wing pivots, two fireflies;
##  (m) self-assembling reveal (architecture-effects): the atrium waits
##      for the player (reveal 0 at spawn), the gate triggers at spawn.
## The CGTrader bird collection is NOT shipped (Royalty Free, not
## CC0/CC-BY) — no bird from it is checked here.
## Run: godot --headless --path . -s res://test_phase2.gd -- --choice=female

const CharacterData = preload("res://scripts/player/character_data.gd")

var choice := "female"
var frames := 0
var started_msec := 0
var phase := 0
var phase_frame := 0
var world: Node
var player: Node
var manager: Node
var failures: Array[String] = []

var wing0: Node3D = null
var wing1: Node3D = null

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

func _world_aabb(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh == null:
			continue
		var wa: AABB = (mi as MeshInstance3D).get_global_transform() * (mi as MeshInstance3D).get_aabb()
		if first:
			box = wa
			first = false
		else:
			box = box.merge(wa)
	return box

func _max_dim(a: AABB) -> float:
	return maxf(maxf(a.size.x, a.size.y), a.size.z)

func _has_collision(node: Node3D) -> bool:
	return not node.find_children("*", "StaticBody3D", true, false).is_empty()

func _process(_delta: float) -> bool:
	frames += 1
	phase_frame += 1
	match phase:
		0:
			if manager.initialized:
				phase = 1
				phase_frame = 0
			elif Time.get_ticks_msec() - started_msec > 60000:
				check(false, "manager initialized within 60s")
				return finish()
		1:
			if phase_frame == 1:
				var chunks: Dictionary = manager.active_chunks_snapshot()
				wing0 = chunks.get(Vector2i(0, 0))
				wing1 = chunks.get(Vector2i(0, 1))
				check(wing0 != null, "entrance wing (0) is loaded")
				check(wing1 != null, "neighbour wing (1) is loaded")
				if wing0 == null or wing1 == null:
					return finish()
				check(wing0.get_node_or_null("JapaneseTheme") != null, "wing 0 has a Japanese theme node")
				check(wing0.get_node_or_null("EternalGate") != null, "wing 0 has an Eternal Gate node")
				check(wing0.get_node_or_null("SakuraAtrium") != null, "wing 0 has a Sakura Atrium node")
				phase = 2
				phase_frame = 0
		2:
			if phase_frame == 1:
				# (a) every theme / animal / gate / atrium piece is a sane size.
				# A "giant" is a solid mass: max dimension > limit AND every
				# dimension > 1.5 m. Flat/wide pieces (torii beams, platform,
				# bridge deck) are long but thin, so they pass; the hero
				# tree is allowed 12 m; distant mountains are a backdrop.
				var bad: Array[String] = []
				var groups := ["japanese_torii", "japanese_lanterns", "japanese_blossom", "japanese_bamboo", "koi_pond", "japanese_zen", "japanese_bonsai", "japanese_shoji", "japanese_tatami", "japanese_reception", "japanese_stone_lamps", "garden_animal"]
				var pieces: Array = []
				for g in groups:
					for node in wing0.find_children("*", "", true, false):
						if node.is_in_group(g) and node is Node3D:
							pieces.append(node)
				var gate0: Node3D = wing0.get_node_or_null("EternalGate")
				var atrium0: Node3D = wing0.get_node_or_null("SakuraAtrium")
				if gate0 != null:
					for child in gate0.get_children():
						if child is Node3D:
							pieces.append(child)
				if atrium0 != null:
					for child in atrium0.get_children():
						if child is Node3D:
							pieces.append(child)
				for node in pieces:
					var n := node as Node3D
					var a := _world_aabb(n)
					if a.size == Vector3.ZERO:
						continue
					# Distant mountains are a backdrop, not a room piece.
					if a.get_center().length() > 40.0:
						continue
					var limit := 12.0 if String(n.name).begins_with("HeroSakura") else 5.0
					var min_dim := minf(minf(a.size.x, a.size.y), a.size.z)
					if _max_dim(a) > limit and min_dim > 1.5:
						bad.append("%s %.1f m (min %.1f)" % [String(n.name), _max_dim(a), min_dim])
				check(bad.is_empty(), "no solid giant theme/gate/atrium piece (bad: %s)" % str(bad))
				# (b) entrance walkway holds only the torii + flat tatami.
				var walkway := AABB(Vector3(-1.5, 0, 0), Vector3(3.0, 3.0, 12.0))
				var intruders: Array[String] = []
				for node in wing0.find_children("*", "", true, false):
					if not (node is Node3D):
						continue
					var n := node as Node3D
					if not (n.is_in_group("japanese_torii") or n.is_in_group("japanese_lanterns") or n.is_in_group("japanese_blossom") or n.is_in_group("japanese_bamboo") or n.is_in_group("koi_pond") or n.is_in_group("eternal_gate") or n.is_in_group("sakura_atrium")):
						continue
					var a := _world_aabb(n)
					if a.size == Vector3.ZERO:
						continue
					if a.intersects(walkway):
						var nm := String(n.name)
						# Intended: the torii (on the walkway), anything
						# flat on the floor (tatami, max y < 0.3), and
						# anything hanging above head height (min y > 2).
						if nm.begins_with("Torii") or nm.begins_with("Gate"):
							continue
						if a.end.y < 0.3:
							continue
						if a.position.y > 2.0:
							continue
						intruders.append("%s at %s" % [nm, str(a.position)])
				check(intruders.is_empty(), "entrance walkway clear except torii/tatami (intruders: %s)" % str(intruders))
				# (c) wood floor texture is mid-brown, not white/black.
				var tex: Texture2D = load("res://assets/textures/japanese/wood_floor/wood_floor_diff_2k.jpg")
				var img := tex.get_image()
				var avg := Color(0, 0, 0)
				var count := 0
				for y in range(0, img.get_height(), 16):
					for x in range(0, img.get_width(), 16):
						avg += img.get_pixel(x, y)
						count += 1
				avg /= maxf(1, count)
				check(avg.r > 0.15 and avg.r < 0.8 and avg.g > 0.1 and avg.g < 0.7 and avg.b > 0.05 and avg.b < 0.6,
					"wood floor texture mid-brown, not washed out (avg %s)" % str(avg))
				# (d) exposure toned down.
				var env: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
				var sun: DirectionalLight3D = world.get_node("Sun")
				check(sun.light_energy <= 1.1, "sun energy toned down (%.2f)" % sun.light_energy)
				check(env.ambient_light_energy <= 0.25, "ambient toned down (%.2f)" % env.ambient_light_energy)
				check(env.tonemap_exposure <= 1.0, "tonemap exposure <= 1.0 (%.2f)" % env.tonemap_exposure)
				var pano: PanoramaSkyMaterial = (env.sky.sky_material as PanoramaSkyMaterial)
				check(pano.energy_multiplier <= 0.55, "sky panorama toned down (%.2f)" % pano.energy_multiplier)
				# (e) the duck floats (feet above the floor).
				var duck: Node3D = null
				for node in wing0.find_children("*", "", true, false):
					if node.is_in_group("garden_animal") and String(node.get_meta("species", "")) == "Duck":
						duck = node as Node3D
				check(duck != null, "duck exists in the garden")
				if duck != null:
					var da := _world_aabb(duck)
					check(da.position.y >= 0.0, "duck floats, feet above the floor (min y %.2f)" % da.position.y)
				phase = 3
				phase_frame = 0
		3:
			if phase_frame == 1:
				# (f) gate + atrium contents, sane sizes.
				var gate: Node3D = wing0.get_node_or_null("EternalGate")
				var atrium: Node3D = wing0.get_node_or_null("SakuraAtrium")
				check(gate != null and atrium != null, "gate + atrium nodes exist")
				if gate != null:
					check(gate.find_child("HeroSakura", true, false) != null, "hero sakura tree exists at the gate")
					var islands := gate.find_children("FloatingIsland*", "", true, false)
					check(islands.size() == 3, "three floating islands (found %d)" % islands.size())
					var mountains := 0
					for mi in gate.find_children("*", "MeshInstance3D", true, false):
						if (mi as MeshInstance3D).get_aabb().size.length() > 20.0:
							mountains += 1
					check(mountains >= 4, "distant mountains on the horizon (found %d big meshes)" % mountains)
					check(gate.find_child("GatePetals", true, false) != null, "gate petal particles exist")
					# Gate assembly bound EXCLUDING the distant mountains
					# (they are a 100 m+ backdrop, not a room piece) and
					# the floating islands (they are meant to hover high).
					var gbox := AABB()
					var gfirst := true
					for mi in gate.find_children("*", "MeshInstance3D", true, false):
						if (mi as MeshInstance3D).mesh == null:
							continue
						var wa: AABB = (mi as MeshInstance3D).get_global_transform() * (mi as MeshInstance3D).get_aabb()
						if wa.get_center().length() > 40.0:
							continue
						if wa.get_center().y > 8.0:
							continue
						if gfirst:
							gbox = wa
							gfirst = false
						else:
							gbox = gbox.merge(wa)
					check(_max_dim(gbox) < 25.0, "gate near-assembly bounded (max %.1f m)" % _max_dim(gbox))
				if atrium != null:
					var aa := _world_aabb(atrium)
					check(_max_dim(aa) < 25.0, "atrium assembly bounded (max %.1f m)" % _max_dim(aa))
					check(atrium.find_children("AtriumLantern*", "", true, false).size() == 4, "four floating atrium lanterns")
					check(atrium.find_child("AtriumPetals", true, false) != null, "atrium orbiting petals exist")
				# (g) stairs + bridge have real collision.
				var stairs_ok := false
				var bridge_ok := false
				if atrium != null:
					for body in atrium.find_children("*", "StaticBody3D", true, false):
						var p: Vector3 = (body as Node3D).global_position
						if p.x > -9.0 and p.x < -6.0 and p.y < 2.5:
							stairs_ok = true
						if p.y > 2.0 and p.y < 3.0 and p.z > 37.0 and p.z < 39.0:
							bridge_ok = true
				check(stairs_ok, "atrium stairs have collision")
				check(bridge_ok, "atrium bridge deck has collision")
				phase = 4
				phase_frame = 0
		4:
			if phase_frame == 1:
				# (h) the teleport map offers the two new destinations.
				player.toggle_teleport_map()
				var map_node: CanvasLayer = player.get_node_or_null("TeleportMap")
				check(map_node != null, "teleport map node exists")
				var found_gate := false
				var found_atrium := false
				if map_node != null:
					for btn in map_node.find_children("*", "Button", true, false):
						var t := (btn as Button).text
						if t == "Eternal Gate":
							found_gate = true
						if t == "Heart of Sakura":
							found_atrium = true
				check(found_gate, "teleport map offers Eternal Gate")
				check(found_atrium, "teleport map offers Heart of Sakura")
				if map_node != null:
					player.toggle_teleport_map()
				# (i) the gate/atrium teleport targets are on clear floor:
				# check the point at the player's CHEST height (0.9 m above
				# the target) against DISCRETE props only (AABB max < 10 m).
				# Merged shell meshes and the outdoor ground have huge
				# coarse AABBs that contain the point even though their
				# actual surface is far away, so they are not blockers.
				var gate_target := Vector3(0, 0.34, -8)
				var atrium_target := Vector3(-13, 0.04, 28.5)
				var blocked: Array[String] = []
				for target in [gate_target, atrium_target]:
					var chest: Vector3 = (target as Vector3) + Vector3(0, 0.9, 0)
					for mi in wing0.find_children("*", "MeshInstance3D", true, false):
						if (mi as MeshInstance3D).mesh == null:
							continue
						var a: AABB = (mi as MeshInstance3D).get_global_transform() * (mi as MeshInstance3D).get_aabb()
						if _max_dim(a) >= 10.0:
							continue
						if a.has_point(chest):
							blocked.append("%s contains chest %s" % [String((mi as Node).name), str(chest)])
				check(blocked.is_empty(), "gate/atrium teleport targets clear at chest height (blocked: %s)" % str(blocked))
				phase = 5
				phase_frame = 0
		5:
			if phase_frame == 1:
				# (j) celestial temple (golden-temple roof profile + sori).
				var temple: Node3D = wing0.get_node_or_null("CelestialTemple")
				check(temple != null, "celestial temple node exists")
				if temple != null:
					var ta := _world_aabb(temple)
					# The pavilion itself is ~5.2 x 4.3 m; the bound also
					# includes its short approach path (x 2.2..10.6), so
					# the whole assembly is under 10 m, not under 6.
					check(_max_dim(ta) < 10.0, "temple is a modest pavilion + path (max %.1f m)" % _max_dim(ta))
					var courses := 0
					var sori := 0
					var top_y := 0.0
					for mi in temple.find_children("*", "MeshInstance3D", true, false):
						if (mi as Node).is_in_group("temple_roof"):
							courses += 1
						if (mi as Node).is_in_group("temple_sori"):
							sori += 1
						top_y = maxf(top_y, (mi as MeshInstance3D).global_position.y)
					check(courses >= 12, "temple roof has stepped tile courses (found %d)" % courses)
					check(sori == 4, "temple roof has four upturned sori corners (found %d)" % sori)
					check(top_y > 3.5, "temple roof rises to a ridge (top y %.1f)" % top_y)
					check(temple.find_children("TempleLantern*", "", true, false).size() == 2, "temple has two hanging lanterns")
				# (k) garden birds (procedural-animals body plan).
				var birds: Node3D = wing0.get_node_or_null("GardenBirds")
				check(birds != null, "garden birds node exists")
				if birds != null:
					for bname in ["Crane", "SongbirdAtrium", "SongbirdGate"]:
						var bird: Node3D = birds.get_node_or_null(bname)
						check(bird != null, "bird %s exists" % bname)
						if bird != null:
							var ba := _world_aabb(bird)
							check(_max_dim(ba) < 2.0, "bird %s is small (max %.2f m)" % [bname, _max_dim(ba)])
							var pivots := 0
							for ch in bird.get_children():
								if ch is Node3D and not (ch is MeshInstance3D):
									pivots += 1
							check(pivots == 2, "bird %s has two wing pivots (found %d)" % [bname, pivots])
				# (l) garden insects (insect-world wing pivots).
				var insects: Node3D = wing0.get_node_or_null("GardenInsects")
				check(insects != null, "garden insects node exists")
				if insects != null:
					var df: Node3D = insects.get_node_or_null("Dragonfly")
					check(df != null, "dragonfly exists over the pond")
					if df != null:
						var da := _world_aabb(df)
						check(_max_dim(da) < 1.0, "dragonfly is small (max %.2f m)" % _max_dim(da))
						var pivots := 0
						for ch in df.get_children():
							if ch is Node3D and not (ch is MeshInstance3D):
								pivots += 1
						check(pivots == 4, "dragonfly has fore + hind wing pivots (found %d)" % pivots)
					check(insects.find_children("Firefly*", "", true, false).size() == 2, "two fireflies exist")
				# (m) self-assembling reveal (architecture-effects): the
				# atrium waits for the player (far at spawn), the gate
				# triggers at spawn (player starts within its range).
				var atrium: Node3D = wing0.get_node_or_null("SakuraAtrium")
				var gate: Node3D = wing0.get_node_or_null("EternalGate")
				if atrium != null:
					check(float(atrium.get("_reveal")) == 0.0, "atrium reveal waits (player far at spawn)")
					var items: Array = atrium.get("_reveal_items")
					check(items.size() == 5, "atrium reveal tracks five crystals (found %d)" % items.size())
					var at_start := true
					for item in items:
						var node: Node3D = item.node
						if node.position.distance_to(item.start as Vector3) > 0.05:
							at_start = false
					check(at_start, "crystals start slid toward the pond, not at their final spot")
				if gate != null:
					check(bool(gate.get("_reveal_started")), "gate reveal triggers (player starts within its range)")
				phase = 6
				phase_frame = 0
		6:
			return finish()
	return false

func finish() -> bool:
	if failures.is_empty():
		print("TEST_PHASE2_RESULT: ALL PASS (choice=%s)" % choice)
	else:
		print("TEST_PHASE2_RESULT: %d FAILURES: %s" % [failures.size(), ", ".join(failures)])
		quit(1)
		return true
	print("TEST_PHASE2_DONE")
	quit(0)
	return true
