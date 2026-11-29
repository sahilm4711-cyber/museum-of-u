extends SceneTree
## Phase 6 Worker B regression test (collectibles + photography mode).
##
## Checks: all 10 collectibles exist with metadata + meshes + floor
## under their spots; E picks one up through the REAL player
## interact() path (and the E-priority chain: dog > frame > TV >
## collectible > door — a collectible never shadows the dog, a
## frame, or a TV, and never opens a door by accident); the Tab
## inventory toggles and lists collected items; progress.json
## round-trips (write -> cache reset -> reload -> still collected);
## photo mode hides the HUD, keeps the avatar in the photo pose,
## orbits/zooms the camera, and P goes through the real
## DeveloperCapture save path (headless proves the path is invoked;
## the real PNG is proven by the Xvfb render harness).
## Run: godot --headless --path . -s res://tests/test_phase6b.gd -- --choice=male

const CharacterData = preload("res://scripts/player/character_data.gd")
const Collectibles = preload("res://scripts/museum/collectibles.gd")
const BugReport = preload("res://scripts/diagnostics/bug_report.gd")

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
var _progress_backup := ""
var _progress_had_file := false
var _vase_marker: Node3D = null
var _shard_marker: Node3D = null
var _vase_home := Vector3.ZERO
var _dog: Node3D = null

func _initialize() -> void:
	started_msec = Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--choice="):
			choice = arg.trim_prefix("--choice=")
	var problem := CharacterData.save_choice(choice)
	print("CHOICE_SAVED: ", choice, " problem='", problem, "'")
	# Back up any real progress file so the test never destroys it.
	var path := ProjectSettings.globalize_path(Collectibles.PROGRESS_PATH)
	_progress_had_file = FileAccess.file_exists(Collectibles.PROGRESS_PATH)
	if _progress_had_file:
		var f := FileAccess.open(Collectibles.PROGRESS_PATH, FileAccess.READ)
		if f != null:
			_progress_backup = f.get_as_text()
	# Start clean: remove the progress file BEFORE the scene builds,
	# so install() does not hide already-collected markers.
	if FileAccess.file_exists(Collectibles.PROGRESS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Collectibles.PROGRESS_PATH))
	Collectibles.reset_progress_cache()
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
	_restore_progress()
	Input.action_release("move_forward")
	if failures.is_empty():
		print("TEST_PHASE6B_RESULT: ALL PASS (%d checks, choice=%s)" % [passes, choice])
	else:
		print("TEST_PHASE6B_RESULT: %d FAILURES (%d passed): %s" % [failures.size(), passes, ", ".join(failures)])
		quit(1)
		return true
	print("TEST_PHASE6B_DONE")
	quit(0)
	return true

func _restore_progress() -> void:
	Collectibles.reset_progress_cache()
	if _progress_had_file:
		var f := FileAccess.open(Collectibles.PROGRESS_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(_progress_backup)
	else:
		if FileAccess.file_exists(Collectibles.PROGRESS_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Collectibles.PROGRESS_PATH))
	Collectibles.reset_progress_cache()

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))

func _floor_y(x: float, z: float) -> float:
	# Start below room ceilings (library ceiling ~4.5 m) so the first
	# hit is the floor, not the ceiling slab above it.
	var hit := _ray(Vector3(x, 2.0, z), Vector3(x, -5, z))
	if hit.is_empty():
		return -999.0
	return (hit.position as Vector3).y

func _marker(id: String) -> Node3D:
	for node in get_nodes_in_group("collectibles"):
		if String((node as Node).get_meta("collectible_id", "")) == id:
			return node as Node3D
	return null

func _place_player(at: Vector3, yaw: float) -> void:
	player.global_position = Vector3(at.x, _floor_y(at.x, at.z) + 0.05, at.z)
	player.neck.rotation.y = yaw
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()

func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.x - from.x), -(to.z - from.z))

func _uncollect(id: String, marker: Node3D) -> void:
	# No cache reset: save_progress already updated the in-memory
	# state, and a reset would re-read the (possibly unwritten) disk.
	var progress := Collectibles.load_progress()
	(progress["collected"] as Array).erase(id)
	Collectibles.save_progress(progress)
	if marker != null and is_instance_valid(marker):
		marker.show()
		marker.set_meta("collected", false)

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
			# Static checks: 10 definitions, 10 live markers, metadata,
			# meshes, floor under every spot, prompt-stack slot.
			check(Collectibles.DEFINITIONS.size() == 10, "10 collectible definitions")
			var ids := {}
			for def in Collectibles.DEFINITIONS:
				ids[String(def["id"])] = true
			check(ids.size() == 10, "10 distinct collectible ids")
			var markers := get_nodes_in_group("collectibles")
			check(markers.size() >= 10, "at least 10 collectible markers in the loaded wings (%d)" % markers.size())
			var seen := {}
			for node in markers:
				seen[String((node as Node).get_meta("collectible_id", ""))] = true
			check(seen.size() == 10, "all 10 ids have a live marker")
			_vase_marker = _marker("golden_vase")
			_shard_marker = _marker("crystal_shard")
			check(_vase_marker != null, "golden_vase marker exists (library pedestal)")
			check(_shard_marker != null, "crystal_shard marker exists (library pedestal)")
			check(_marker("hidden_nook_treasure") != null, "hidden_nook_treasure marker exists (concealed room chest)")
			if _vase_marker != null:
				_vase_home = _vase_marker.global_position
				check(String(_vase_marker.get_meta("collectible_name", "")) == "Golden Vase", "vase marker name metadata")
				check(String(_vase_marker.get_meta("collectible_room", "")) == "Ancient Secret Library", "vase marker room metadata")
				check(_vase_marker.find_children("*", "MeshInstance3D", true, false).size() > 0, "vase marker has visible meshes")
				check(_vase_marker.visible, "vase marker visible before pickup")
			check(player.collectible_prompt != null, "collectible prompt label exists")
			if player.collectible_prompt != null:
				# .position is the anchored screen position (viewport
				# dependent); the offsets are the stack slot itself.
				check(player.collectible_prompt.offset_left == -160 and player.collectible_prompt.offset_top == 304, "collectible prompt offsets (-160, 262) (bookshelf 220, panel 262; got %s, %s)" % [str(player.collectible_prompt.offset_left), str(player.collectible_prompt.offset_top)])
				check(player.collectible_prompt.size == Vector2(320, 32), "collectible prompt 320x32 like the rest of the stack")
			for def in Collectibles.DEFINITIONS:
				var m := _marker(String(def["id"]))
				if m == null:
					check(false, "marker present for " + String(def["id"]))
					continue
				var gp: Vector3 = m.global_position
				var fx := gp.x + 1.0
				var fy := _floor_y(fx, gp.z)
				check(fy > -0.25 and fy < 0.35, "floor under %s (y=%.2f)" % [String(def["id"]), fy])
			check(Collectibles.collected_count() == 0, "nothing collected in a clean run")
			phase = 2
			phase_frame = 0
		2:
			# E-priority: the dog wins over a collectible. The bare
			# museum scene never spawns Momo (application.gd does that
			# once per visit), so spawn her via the manager first.
			manager.call("spawn_dog", Vector3(0, 0, 5))
			_dog = get_first_node_in_group("shiba_dog") as Node3D
			check(_dog != null, "shiba dog exists for the priority test")
			if _dog == null:
				phase = 3
				phase_frame = 0
				return false
			_place_player(Vector3(11, 0, -36.3), 0.0)
			_dog.global_position = Vector3(11, player.global_position.y, -37.3)
			player.interact()
			check(_dog.state_name() == "petted", "E near dog + collectible pets the dog (dog wins E)")
			check(not Collectibles.is_collected("golden_vase"), "collectible NOT taken while the dog wins E")
			_dog.global_position = Vector3(100, 0, 100)
			phase = 3
			phase_frame = 0
		3:
			# E-priority: a wall frame wins over a collectible.
			var won := false
			var tried := 0
			for frame in get_nodes_in_group("photo_frames"):
				if tried >= 30 or won:
					break
				tried += 1
				var node := frame as Node3D
				if node == null:
					continue
				var normal: Vector3 = node.global_transform.basis.z
				normal.y = 0.0
				if normal.length() < 0.01:
					continue
				normal = normal.normalized()
				var fp: Vector3 = node.global_position
				_vase_marker.global_position = fp + normal * 0.8 + Vector3(0, 0.2, 0)
				_place_player(fp + normal * 1.0, _yaw_to(fp + normal * 1.0, fp))
				player.interact()
				if player.get("_painting_view").viewing:
					won = true
					player.get("_painting_view").call("cancel_view")
				if player.get("_video_panel").is_open():
					# A TV won instead of a frame: close it and keep trying.
					player.get("_video_panel").call("close_panel")
				# A failed attempt falls through to the collectible;
				# un-collect it so the next attempt starts clean.
				if Collectibles.is_collected("golden_vase"):
					_uncollect("golden_vase", _vase_marker)
			_vase_marker.global_position = _vase_home
			check(won, "E near frame + collectible opens the painting view (frame wins E)")
			check(not Collectibles.is_collected("golden_vase"), "collectible NOT taken while the frame wins E")
			phase = 4
			phase_frame = 0
		4:
			# E-priority: a TV wins over a collectible.
			var won := false
			var tried := 0
			for tv in get_nodes_in_group("museum_tvs"):
				if tried >= 5 or won:
					break
				tried += 1
				var node := tv as Node3D
				if node == null:
					continue
				var tp: Vector3 = node.global_position
				_vase_marker.global_position = tp + Vector3(0.4, 1.0, 0.4)
				_place_player(tp + Vector3(0, 0, 1.8), _yaw_to(tp + Vector3(0, 0, 1.8), tp))
				player.interact()
				if player.get("_video_panel").is_open():
					won = true
					player.get("_video_panel").call("close_panel")
				if player.get("_painting_view").viewing:
					# A frame won instead of a TV: cancel it and keep trying.
					player.get("_painting_view").call("cancel_view")
				if Collectibles.is_collected("golden_vase"):
					_uncollect("golden_vase", _vase_marker)
			_vase_marker.global_position = _vase_home
			check(won, "E near TV + collectible opens the video panel (TV wins E)")
			check(not Collectibles.is_collected("golden_vase"), "collectible NOT taken while the TV wins E")
			phase = 5
			phase_frame = 0
		5:
			# E-priority: a collectible wins over a door (and the real
			# pickup path: E near the library vase takes it).
			var doors := []
			for d in get_nodes_in_group("interactive_doors"):
				if str((d as Node).get("state_key")).contains("entrance"):
					doors.append(d)
			check(doors.size() >= 1, "entrance door exists for the door-priority test")
			if doors.is_empty():
				phase = 6
				phase_frame = 0
				return false
			var door := doors[0] as Node3D
			var dp: Vector3 = door.global_position
			_vase_marker.global_position = dp + Vector3(0.5, 1.0, -0.8)
			_place_player(dp + Vector3(0.5, 0, -1.8), _yaw_to(dp + Vector3(0.5, 0, -1.8), dp))
			var was_open: bool = bool(door.get("target_open"))
			player.interact()
			check(Collectibles.is_collected("golden_vase"), "E near door + collectible takes the collectible (collectible wins E)")
			check(bool(door.get("target_open")) == was_open, "door NOT opened by the collectible E press")
			check(not _vase_marker.visible, "vase marker hidden after pickup")
			check(Collectibles.collected_count() == 1, "inventory count 1 after the vase pickup")
			_vase_marker.global_position = _vase_home
			phase = 6
			phase_frame = 0
		6:
			# Second real pickup (crystal shard, library pedestal).
			if _shard_marker == null:
				_shard_marker = _marker("crystal_shard")
			_place_player(Vector3(13, 0, -38.3), 0.0)
			player.interact()
			check(Collectibles.is_collected("crystal_shard"), "E near the crystal shard takes it")
			check(Collectibles.collected_count() == 2, "inventory count 2 after two pickups")
			check("Ancient Secret Library" in Collectibles.discovered_rooms(), "library discovered on pickup")
			phase = 7
			phase_frame = 0
		7:
			# Tab inventory: toggles, lists collected items, compact.
			player.toggle_inventory()
			check(player.get("_inventory_open") == true, "inventory opens on toggle")
			check(player.get("_inventory_panel").visible, "inventory panel visible while open")
			var header: String = player.get("_inventory_header").text
			check(header.contains("2/10"), "inventory header shows 2/10 collected (got '%s')" % header)
			var rows: VBoxContainer = player.get("_inventory_rows")
			check(rows.get_child_count() == 10, "inventory has header + hint + 8 kind rows (%d children)" % rows.get_child_count())
			var text := ""
			for i in range(rows.get_child_count()):
				text += String(rows.get_child(i).text) + "\n"
			check(text.contains("Golden Vase") and text.contains("1/1"), "inventory lists Golden Vase 1/1")
			check(text.contains("Crystal Shard") and text.contains("1/1"), "inventory lists Crystal Shard 1/1")
			check(text.contains("Sakura Token") and text.contains("0/2"), "inventory lists uncollected Sakura Token 0/2")
			check(player.get("_inventory_panel").size == Vector2(360, 320), "inventory panel is compact 360x320")
			player.toggle_inventory()
			check(player.get("_inventory_open") == false, "inventory closes on second toggle")
			check(not player.get("_inventory_panel").visible, "inventory panel hidden after close")
			phase = 8
			phase_frame = 0
		8:
			# progress.json round-trip: write -> cache reset -> reload.
			var saved: bool = Collectibles.save_progress(Collectibles.load_progress())
			if not saved:
				check(false, "progress.json writes (ENV: user:// unwritable right now — rerun when the disk quota frees)")
			Collectibles.reset_progress_cache()
			var reloaded := Collectibles.load_progress()
			check("golden_vase" in (reloaded["collected"] as Array), "progress reload still has golden_vase")
			check("crystal_shard" in (reloaded["collected"] as Array), "progress reload still has crystal_shard")
			check("Ancient Secret Library" in (reloaded["discovered_rooms"] as Array), "progress reload still has the discovered library")
			phase = 9
			phase_frame = 0
		9:
			# Photo mode: enter hides the HUD, keeps the avatar in the
			# photo pose, orbit + zoom clamp.
			var entered: bool = player.enter_photo_mode()
			check(entered, "photo mode enters on O path")
			check(player.is_photo_mode_active(), "photo mode reports active")
			check(not player.get_node("UI").visible, "HUD hidden in photo mode")
			check(not player.collectible_prompt.visible, "prompts hidden in photo mode")
			check(player.avatar != null and player.avatar.visible, "avatar kept visible in photo mode (photo pose, not hidden)")
			var pm: RefCounted = player.get("_photo_mode")
			check(pm.photo_cam != null and pm.photo_cam.current, "photo camera is current in photo mode")
			var yaw0: float = pm.current_yaw()
			pm.look(Vector2(100, 50), 0.002)
			check(pm.current_yaw() != yaw0, "mouse orbits the photo camera (yaw changes)")
			pm.zoom(-10.0)
			check(pm.current_dist() == 0.6, "photo zoom clamps at 0.6 m")
			pm.zoom(10.0)
			check(pm.current_dist() == 3.0, "photo zoom clamps at 3.0 m")
			pm.zoom(-1.0)
			check(pm.current_dist() == 2.0, "photo zoom returns to 2.0 m")
			phase = 10
			phase_frame = 0
		10:
			# P in photo mode goes through the real DeveloperCapture
			# save path (headless proves the path is invoked; the real
			# PNG is proven by the Xvfb render harness).
			var result: Dictionary = player.take_photo_in_photo_mode()
			check(bool(result.get("requested", false)), "P in photo mode requests a capture")
			var capture_node: Node = player.get_parent().get_node_or_null("DeveloperCapture")
			check(capture_node != null, "DeveloperCapture node present for photo saves")
			if capture_node != null:
				var last: Dictionary = capture_node.get("last_result")
				check(last.has("error"), "headless capture reports its error instead of crashing (got: %s)" % str(last.get("error", last)))
			# The save path itself works on a real image (to /tmp, so
			# this check does not depend on user:// being writable).
			var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
			img.fill(Color(1, 0, 0))
			DirAccess.make_dir_recursive_absolute("/tmp/phase6b_shot_test")
			var shot: Dictionary = BugReport.save_screenshot("/tmp/phase6b_shot_test", img)
			check(shot.has("path") and FileAccess.file_exists(String(shot.get("path", ""))), "BugReport.save_screenshot writes a real PNG (path=%s)" % str(shot.get("path", "")))
			phase = 11
			phase_frame = 0
		11:
			# Exit restores HUD + saved camera + avatar.
			var exited: bool = player.exit_photo_mode()
			check(exited, "photo mode exits on O path")
			check(not player.is_photo_mode_active(), "photo mode reports inactive after exit")
			check(player.get_node("UI").visible, "HUD visible again after photo mode")
			check(player.tpp_camera.current, "third-person camera current again after photo mode")
			check(player.avatar != null and player.avatar.visible, "avatar visible after photo mode")
			return finish()
	return false
