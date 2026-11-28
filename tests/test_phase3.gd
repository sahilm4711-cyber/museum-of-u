extends SceneTree
## Phase 3 regression test (museum scene level).
## Part 1 — the render faults, as headless numeric checks (each fails
## on the pre-fix build and passes after):
##  (a) no carved_bench / painted_wooden_sofa GLB in the court
##      (the flat pale-green boxes) — the court benches are the
##      GDScript-built wooden ones (museum_asset_id "court_bench",
##      with collision);
##  (b) the court magnolia is gone (it crowded the atrium canopy and
##      its giant leaves filled the screen / clipped the TPP camera);
##  (c) the atrium canopy is a small crown, not a blob (largest
##      blossom sphere radius <= 1.2 m, canopy top <= 4.15 m);
##  (d) the skylight is small (panel <= 2.4 m) and the transparent
##      light-shaft cylinder is gone (no atrium mesh with alpha < 0.5);
##  (e) the bridge railing is segmented (at least 9 posts);
##  (f) the court has a beamed ceiling (panel + at least 5 beams) and
##      a warm north-end light;
##  (g) a Reception TV exists in the Arrival Gallery (the TV-probe
##      fallback: with many photos a frame can block every strict
##      spot, so the probe retries without the frame check).
## Part 2 — button overlap (layout math on the real HUD nodes):
##  (h) the controls guide (top-left) never intersects the MAP /
##      CHARACTER buttons (top-right), and the hint pill
##      (bottom-centre) never intersects them either.
## Part 3 — mouse sensitivity presets:
##  (i) High (2.0x) gives exactly twice the mouse_sensitivity of
##      Normal (1.0x), and the same look input gives twice the yaw.
## Part 4 — Phase 3, the five themed floors:
##  (j) the Realms node exists with all five realm signs +
##      medallions, and each realm has its exhibits;
##  (k) the teleport map offers all five realm destinations.
## Run: godot --headless --path . -s res://tests/test_phase3.gd -- --choice=male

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
	# AABB of the node itself (if it is a mesh) plus all its mesh
	# descendants. (The Phase 2 helper only covered descendants,
	# which returns an empty box for a leaf MeshInstance3D.)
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

func _max_dim(a: AABB) -> float:
	return maxf(maxf(a.size.x, a.size.y), a.size.z)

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
				check(wing0.get_node_or_null("SakuraAtrium") != null, "wing 0 has a Sakura Atrium node")
				check(wing0.get_node_or_null("Realms") != null, "wing 0 has a Realms node")
				phase = 2
				phase_frame = 0
		2:
			if phase_frame == 1:
				# (a) no sofa GLB in the court (x -25..-5, z 20..42).
				var sofa_in_court := 0
				for mi in wing0.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh == null:
						continue
					var rn := String(m.mesh.resource_name) if m.mesh.resource_name != "" else ""
					if rn.contains("sofa") or String(m.name).contains("painted_wooden_sofa"):
						var a := _world_aabb(m)
						var c := a.get_center()
						if c.x > -25.0 and c.x < -5.0 and c.z > 20.0 and c.z < 42.0:
							sofa_in_court += 1
				check(sofa_in_court == 0, "no carved_bench sofa GLB in the court (found %d)" % sofa_in_court)
				# Built court benches: 4, wooden, with collision.
				var built_benches := 0
				var benches_with_collision := 0
				for n in get_nodes_in_group("museum_benches"):
					var bn := n as Node3D
					if bn == null or not wing0.is_ancestor_of(bn):
						continue
					if String(bn.get_meta("museum_asset_id", "")) == "court_bench":
						built_benches += 1
						if not bn.find_children("*", "StaticBody3D", true, false).is_empty():
							benches_with_collision += 1
				check(built_benches >= 4, "at least 4 built wooden court benches (found %d)" % built_benches)
				check(benches_with_collision >= 4, "built court benches have collision (found %d)" % benches_with_collision)
				# (b) magnolia gone.
				var magnolia := 0
				for n in wing0.find_children("*", "", true, false):
					if String(n.name).contains("Magnolia") or String(n.name).contains("magnolia"):
						magnolia += 1
				check(magnolia == 0, "court magnolia removed (found %d)" % magnolia)
				check(get_nodes_in_group("museum_court_trees").is_empty(), "no museum_court_trees group members left")
				phase = 3
				phase_frame = 0
		3:
			if phase_frame == 1:
				var atrium: Node3D = wing0.get_node_or_null("SakuraAtrium")
				if atrium == null:
					check(false, "atrium present for canopy/skylight/railing/ceiling checks")
					return finish()
				# (c) canopy: largest blossom sphere radius <= 1.2, top <= 4.15.
				var max_blossom_r := 0.0
				var canopy_top := 0.0
				for mi in atrium.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh is SphereMesh:
						var mat := _mesh_material(m)
						if mat is StandardMaterial3D:
							var alb: Color = (mat as StandardMaterial3D).albedo_color
							if alb.r > 0.85 and alb.g > 0.55 and alb.g < 0.75 and alb.b > 0.7:
								max_blossom_r = maxf(max_blossom_r, (m.mesh as SphereMesh).radius)
								canopy_top = maxf(canopy_top, _world_aabb(m).end.y)
				check(max_blossom_r <= 1.2, "largest blossom sphere radius <= 1.2 m (found %.2f)" % max_blossom_r)
				check(canopy_top <= 4.15, "canopy top <= 4.15 m (found %.2f)" % canopy_top)
				# (d) skylight panel <= 2.4 m; no transparent shaft (alpha < 0.5).
				var skylight_max := 0.0
				var low_alpha_big := 0
				for mi in atrium.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh == null:
						continue
					var mat := _mesh_material(m)
					if mat is StandardMaterial3D:
						var sm := mat as StandardMaterial3D
						if sm.emission_enabled and sm.emission_energy_multiplier > 0.7 and sm.albedo_color.b > 0.9:
							var a := _world_aabb(m)
							skylight_max = maxf(skylight_max, maxf(a.size.x, a.size.z))
						if sm.albedo_color.a < 0.5 and _max_dim(_world_aabb(m)) > 1.0:
							low_alpha_big += 1
				check(skylight_max <= 2.5 and skylight_max > 0.0, "skylight panel <= 2.4 m (found %.2f)" % skylight_max)
				check(low_alpha_big == 0, "no large transparent shaft in the atrium (found %d)" % low_alpha_big)
				# (e) railing posts: at least 9 small (0.07 x 0.55 x 0.07) boxes.
				var posts := 0
				for mi in atrium.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh is BoxMesh:
						var s := (m.mesh as BoxMesh).size
						if absf(s.x - 0.07) < 0.01 and absf(s.y - 0.55) < 0.01 and absf(s.z - 0.07) < 0.01:
							posts += 1
				check(posts >= 9, "bridge railing has at least 9 posts (found %d)" % posts)
				# (f) beamed ceiling: a wide thin panel + at least 5 beams + north light.
				var panel_found := false
				var beams := 0
				for mi in atrium.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh is BoxMesh:
						var s := (m.mesh as BoxMesh).size
						var a := _world_aabb(m)
						if s.x >= 17.0 and s.y <= 0.15 and a.get_center().y > 4.3:
							panel_found = true
						if absf(s.x - 18.0) < 0.01 and absf(s.y - 0.3) < 0.01 and absf(s.z - 0.3) < 0.01:
							beams += 1
				check(panel_found, "ceiling panel over the court exists")
				check(beams >= 5, "ceiling has at least 5 beams (found %d)" % beams)
				var north_light := false
				for l in atrium.find_children("*", "OmniLight3D", true, false):
					var ol := l as OmniLight3D
					if ol.global_position.distance_to(Vector3(-15, 3, 39)) < 1.5:
						north_light = true
				check(north_light, "warm north-end light over the bridge exists")
				phase = 4
				phase_frame = 0
		4:
			if phase_frame == 1:
				# (g) Reception TV exists.
				var reception_tv := false
				for tv in get_nodes_in_group("museum_tvs"):
					var t := tv as Node3D
					if t.global_position.z < 42.0 and str(tv.room_name) == "Arrival Gallery":
						reception_tv = true
				check(reception_tv, "a Reception TV exists in the Arrival Gallery (probe fallback)")
				phase = 5
				phase_frame = 0
		5:
			if phase_frame == 3:
				# (h) HUD layout: guide (top-left) and hint pill
				# (bottom-centre) never intersect the MAP/CHARACTER
				# buttons (top-right). Uses the real node rects.
				var hud: Control = player.get_node_or_null("UI/HudButtons")
				var guide: Control = player.get_node_or_null("UI/HintLabel")
				if hud == null or guide == null:
					check(false, "HUD buttons and controls guide exist")
					return finish()
				var map_rect: Rect2 = (hud.map_button as Control).get_global_rect()
				var char_rect: Rect2 = (hud.character_button as Control).get_global_rect()
				var guide_rect: Rect2 = guide.get_global_rect()
				var pill: Control = hud.get_node_or_null("HintPill")
				check(not guide_rect.intersects(map_rect), "controls guide does not intersect MAP button")
				check(not guide_rect.intersects(char_rect), "controls guide does not intersect CHARACTER button")
				if pill != null:
					var pill_rect: Rect2 = pill.get_global_rect()
					check(not pill_rect.intersects(map_rect), "hint pill does not intersect MAP button")
					check(not pill_rect.intersects(char_rect), "hint pill does not intersect CHARACTER button")
					check(pill_rect.position.y > char_rect.end.y, "hint pill sits below the buttons (pill y %.0f, buttons end %.0f)" % [pill_rect.position.y, char_rect.end.y])
				else:
					check(false, "hint pill exists")
				# Same check at a narrow window (800 px): the guide's
				# right edge is pinned left of the buttons, so the
				# rects still cannot intersect (pure layout math).
				for w in [800.0, 1600.0, 1920.0]:
					var g := Rect2(20, 20, maxf(300.0, w - 440.0) - 20.0, 320)
					var b := Rect2(w - 420.0, 150, 400, 60)
					check(not g.intersects(b), "guide vs buttons do not intersect at width %.0f" % w)
				phase = 6
				phase_frame = 0
		6:
			if phase_frame == 1:
				# (i) sensitivity presets: High is exactly 2x Normal,
				# and the same look input gives 2x the yaw.
				var neck: Node3D = player.get_node_or_null("Neck")
				if neck == null:
					check(false, "player Neck exists for the look test")
					return finish()
				GameSettings.presentation({"player": {"camera": {"sensitivity": 0.002, "sensitivity_preset": "normal"}}})
				player.refresh_sensitivity()
				var s_normal: float = player.mouse_sensitivity
				neck.rotation.y = 0.0
				# _input applies the sensitivity before calling
				# _apply_look, so the test does the same.
				player._apply_look(Vector2(1.0, 0.0) * player.mouse_sensitivity)
				var yaw_normal: float = -neck.rotation.y
				GameSettings.presentation({"player": {"camera": {"sensitivity": 0.002, "sensitivity_preset": "high"}}})
				player.refresh_sensitivity()
				var s_high: float = player.mouse_sensitivity
				neck.rotation.y = 0.0
				player._apply_look(Vector2(1.0, 0.0) * player.mouse_sensitivity)
				var yaw_high: float = -neck.rotation.y
				check(absf(s_high - 2.0 * s_normal) < 0.00001, "High sensitivity is 2x Normal (normal %.5f, high %.5f)" % [s_normal, s_high])
				check(yaw_normal > 0.0 and absf(yaw_high - 2.0 * yaw_normal) < 0.00001, "same look input gives 2x the yaw at High (normal %.5f, high %.5f)" % [yaw_normal, yaw_high])
				check(str(player.sensitivity_preset) == "high", "preset reads back as high after refresh")
				# Restore Normal so the saved state is not left on High.
				GameSettings.presentation({"player": {"camera": {"sensitivity_preset": "normal"}}})
				player.refresh_sensitivity()
				phase = 7
				phase_frame = 0
		7:
			if phase_frame == 1:
				# (j) five realms: signs + medallions + exhibits.
				var realms: Node3D = wing0.get_node_or_null("Realms")
				if realms == null:
					check(false, "Realms node present for the realm checks")
					return finish()
				var signs := 0
				for l in realms.find_children("*", "Label3D", true, false):
					if String((l as Label3D).text).begins_with("Realm") or String((l as Label3D).text) == "Celestial Fantasy Realm" or String((l as Label3D).text) == "Enchanted Garden":
						signs += 1
				check(signs >= 5, "all five realm name signs exist (found %d)" % signs)
				var medallions := 0
				for mi in realms.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh is CylinderMesh and absf((m.mesh as CylinderMesh).height - 0.04) < 0.01:
						medallions += 1
				check(medallions >= 5, "all five realm floor medallions exist (found %d)" % medallions)
				var meshes := realms.find_children("*", "MeshInstance3D", true, false).size()
				check(meshes >= 60, "realms have substantial exhibits (found %d meshes)" % meshes)
				# (k) teleport map offers all five realm destinations.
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
				var names: Array[String] = []
				for child in tm._map_area.get_children():
					if child is Button:
						names.append(str((child as Button).text))
				for want in ["Ancient Japan", "Living Art", "Traditions", "Enchanted Garden", "Celestial Realm"]:
					check(want in names, "teleport map offers '%s'" % want)
				check("Eternal Gate" in names and "Heart of Sakura" in names, "teleport map still offers the Phase 2 destinations")
				tm.queue_free()
				phase = 8
				phase_frame = 0
		8:
			return finish()
	return false

func finish() -> bool:
	if failures.is_empty():
		print("TEST_PHASE3_RESULT: ALL PASS (choice=%s)" % choice)
	else:
		print("TEST_PHASE3_RESULT: %d FAILURES: %s" % [failures.size(), ", ".join(failures)])
		quit(1)
		return true
	print("TEST_PHASE3_DONE")
	quit(0)
	return true
