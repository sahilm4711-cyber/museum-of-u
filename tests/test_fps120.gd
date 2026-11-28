extends SceneTree
## 120 FPS regression test.
## Part 1 — settings only (no world):
##  (a) default FPS limit is 60;
##  (b) 30 / 60 / 120 / Unlimited(0) all validate and round-trip;
##  (c) an invalid limit (90) falls back to 60;
##  (d) old saves migrate: fps_cap_enabled=true -> 60, false -> 0,
##      and the old key is gone; an explicit fps_limit wins;
##  (e) the engine cap follows the setting (120 -> max_fps 120,
##      Unlimited -> 0, 60 -> 60);
##  (f) the 120 mode is a derived preset: effective render scale 0.85
##      and MSAA 2 while the stored values stay 1.0 / 4, and picking
##      60 again restores the stored values exactly.
## Part 2 — FPS counter (no world): visible automatically at 120,
##  hidden at 60 unless the setting is on, F9 latches it either way,
##  and the text shows a measured "N FPS" value.
## Part 3 — scene level: a wing built at 120 has no shadow-casting
##  spot lights and halved petals (Gate 45, Atrium 35); the same wing
##  built at 60 has 6 shadow spots (5 per-room + the atrium oculus)
##  and full petals (90 / 70).
## Run: godot --headless --path . -s res://tests/test_fps120.gd

const CharacterData = preload("res://scripts/player/character_data.gd")
const FpsCounter = preload("res://scripts/player/fps_counter.gd")

var failures: Array[String] = []
var passes := 0
var frames := 0
var started_msec := 0
var phase := 0
var phase_frame := 0
var world: Node = null
var manager: Node = null

func check(cond: bool, label: String) -> void:
	print(("PASS " if cond else "FAIL ") + label)
	if cond:
		passes += 1
	else:
		failures.append(label)

func _full_settings(fps_limit: int, show_counter := false) -> Dictionary:
	var s: Dictionary = SettingsSchema.defaults()
	s.display.fps_limit = fps_limit
	s.display.show_fps_counter = show_counter
	return s

func _settings_checks() -> void:
	check(int(SettingsSchema.defaults().display.fps_limit) == 60, "default FPS limit is 60")
	var loader := SettingsLoader.new()
	check(int(loader.validate({}).display.fps_limit) == 60, "empty save validates to 60")
	for limit in [30, 60, 120, 0]:
		var raw := {"display": {"fps_limit": limit}}
		check(int(loader.validate(raw).display.fps_limit) == limit, "fps_limit %d validates" % limit)
	check(int(loader.validate({"display": {"fps_limit": 90}}).display.fps_limit) == 60, "invalid fps_limit 90 falls back to 60")
	var migrated_true: Dictionary = loader.validate({"schema_version": 2, "display": {"fps_cap_enabled": true}})
	check(int(migrated_true.display.fps_limit) == 60, "old save fps_cap_enabled=true migrates to 60")
	check(not migrated_true.display.has("fps_cap_enabled"), "old fps_cap_enabled key is dropped (true case)")
	var migrated_false: Dictionary = loader.validate({"schema_version": 2, "display": {"fps_cap_enabled": false}})
	check(int(migrated_false.display.fps_limit) == 0, "old save fps_cap_enabled=false migrates to Unlimited (0)")
	check(not migrated_false.display.has("fps_cap_enabled"), "old fps_cap_enabled key is dropped (false case)")
	var both: Dictionary = loader.validate({"display": {"fps_limit": 120, "fps_cap_enabled": true}})
	check(int(both.display.fps_limit) == 120, "explicit fps_limit wins over old fps_cap_enabled")
	check(not both.display.has("fps_cap_enabled"), "old fps_cap_enabled key is dropped (both present)")

func _engine_cap_checks() -> void:
	var err := GameSettings.begin_run(_full_settings(120))
	check(err.is_empty(), "begin_run accepts 120 settings (err='%s')" % err)
	GameSettings.apply_frame_pacing(false)
	check(Engine.max_fps == 120, "Engine.max_fps is 120 at the 120 limit")
	check(GameSettings.fps_120_active(), "fps_120_active() is true at 120")
	check(is_equal_approx(GameSettings.effective_render_scale(), 0.85), "120 mode effective render scale is 0.85 (stored 1.0)")
	check(GameSettings.effective_msaa() == 2, "120 mode effective MSAA is 2 (stored 4)")
	var stored: Dictionary = GameSettings.snapshot()
	check(is_equal_approx(float(stored.render.scale), 1.0) and int(stored.render.msaa) == 4, "120 mode leaves stored render.scale/msaa untouched")
	GameSettings.end_run()
	err = GameSettings.begin_run(_full_settings(60))
	check(err.is_empty(), "begin_run accepts 60 settings")
	GameSettings.apply_frame_pacing(false)
	check(Engine.max_fps == 60, "Engine.max_fps is 60 at the 60 limit")
	check(not GameSettings.fps_120_active(), "fps_120_active() is false at 60")
	check(is_equal_approx(GameSettings.effective_render_scale(), 1.0), "60 restores effective render scale 1.0")
	check(GameSettings.effective_msaa() == 4, "60 restores effective MSAA 4")
	GameSettings.end_run()
	err = GameSettings.begin_run(_full_settings(0))
	check(err.is_empty(), "begin_run accepts Unlimited settings")
	GameSettings.apply_frame_pacing(false)
	check(Engine.max_fps == 0, "Engine.max_fps is 0 (no cap) at Unlimited")
	GameSettings.end_run()

func _counter_checks() -> void:
	var counter: Label = FpsCounter.new()
	root.add_child(counter)
	var err := GameSettings.begin_run(_full_settings(120))
	check(err.is_empty(), "begin_run accepts 120 settings for counter")
	counter._process(0.016)
	check(counter.visible, "FPS counter is visible automatically at 120")
	counter._process(0.3)
	# Two driven frames over 0.316 s -> a measured ~6 FPS, not the cap.
	check(counter.text.ends_with(" FPS") and int(counter.text.get_slice(" ", 0)) >= 1,
		"FPS counter shows a measured value (got '%s')" % counter.text)
	counter.toggle_via_key()
	counter._process(0.016)
	check(not counter.visible, "F9 hides the counter at 120")
	counter.toggle_via_key()
	counter._process(0.016)
	check(counter.visible, "F9 shows the counter again at 120")
	# The F9 latch is a session override: it stays latched on even
	# after the limit leaves 120 (the user asked for it explicitly).
	GameSettings.end_run()
	err = GameSettings.begin_run(_full_settings(60))
	check(err.is_empty(), "begin_run accepts 60 settings for counter")
	counter._process(0.016)
	check(counter.visible, "F9 latch keeps the counter on at 60")
	GameSettings.end_run()
	counter.queue_free()
	# A fresh counter (no F9 latch) follows the automatic rule only.
	var fresh: Label = FpsCounter.new()
	root.add_child(fresh)
	err = GameSettings.begin_run(_full_settings(60))
	check(err.is_empty(), "begin_run accepts 60 settings for fresh counter")
	fresh._process(0.016)
	check(not fresh.visible, "FPS counter is hidden at 60 with the setting off")
	GameSettings.end_run()
	err = GameSettings.begin_run(_full_settings(60, true))
	check(err.is_empty(), "begin_run accepts 60 + counter-on settings")
	fresh._process(0.016)
	check(fresh.visible, "FPS counter is visible at 60 when the setting is on")
	GameSettings.end_run()
	fresh.queue_free()

func _count_wing(wing: Node) -> Dictionary:
	var stats := {"spot_shadow": 0, "gate_petals": -1, "atrium_petals": -1}
	for spot in wing.find_children("*", "SpotLight3D", true, false):
		if (spot as SpotLight3D).shadow_enabled:
			stats.spot_shadow += 1
	for p in wing.find_children("*", "GPUParticles3D", true, false):
		if p.name == "GatePetals":
			stats.gate_petals = (p as GPUParticles3D).amount
		elif p.name == "AtriumPetals":
			stats.atrium_petals = (p as GPUParticles3D).amount
	return stats

func _load_world(fps_limit: int) -> void:
	var err := GameSettings.begin_run(_full_settings(fps_limit))
	if not err.is_empty():
		check(false, "begin_run accepts %d settings for world load" % fps_limit)
	var problem := CharacterData.save_choice("male")
	print("CHOICE_SAVED: male problem='", problem, "'")
	world = load("res://scenes/museum/museum.tscn").instantiate()
	root.add_child(world)
	manager = world.get_node("ChunkManager")

func _initialize() -> void:
	started_msec = Time.get_ticks_msec()
	_settings_checks()
	_engine_cap_checks()
	_counter_checks()
	_load_world(120)
	phase = 1
	phase_frame = 0

func finish() -> bool:
	GameSettings.end_run()
	print("FPS120: %d passed, %d failed" % [passes, failures.size()])
	if not failures.is_empty():
		print("FPS120 FAILURES: ", failures)
		quit(1)
		return true
	quit(0)
	return true

func _process(_delta: float) -> bool:
	frames += 1
	phase_frame += 1
	match phase:
		1:
			if manager != null and manager.initialized:
				var wing0: Node = manager.active_chunks_snapshot().get(Vector2i(0, 0))
				check(wing0 != null, "120 build: entrance wing (0,0) is loaded")
				if wing0 != null:
					var stats := _count_wing(wing0)
					print("FPS120 wing@120: ", stats)
					# 1 shadow spot stays at 120: the atrium oculus
					# (SakuraAtrium, the central Pantheon light). The
					# 120 preset drops the 5 per-room spot shadow maps
					# only — the sun shadow and the oculus shadow stay,
					# so the tree still throws its shadow in the
					# light pool. (Was 0 before the oculus existed.)
					check(int(stats.spot_shadow) == 1, "120 build: only the oculus spot casts shadows (got %d)" % int(stats.spot_shadow))
					check(int(stats.gate_petals) == 45, "120 build: gate petals halved to 45 (got %d)" % int(stats.gate_petals))
					check(int(stats.atrium_petals) == 35, "120 build: atrium petals halved to 35 (got %d)" % int(stats.atrium_petals))
				world.queue_free()
				world = null
				manager = null
				GameSettings.end_run()
				_load_world(60)
				phase = 2
				phase_frame = 0
			elif Time.get_ticks_msec() - started_msec > 120000:
				check(false, "120 build: manager initialized within 120s")
				return finish()
		2:
			if manager != null and manager.initialized:
				var wing0: Node = manager.active_chunks_snapshot().get(Vector2i(0, 0))
				check(wing0 != null, "60 build: entrance wing (0,0) is loaded")
				if wing0 != null:
					var stats := _count_wing(wing0)
					print("FPS120 wing@60: ", stats)
					# 6 = 5 per-room spots + the atrium oculus (which
					# keeps its shadow at every limit).
					check(int(stats.spot_shadow) == 6, "60 build: 6 shadow-casting spot lights restored (got %d)" % int(stats.spot_shadow))
					check(int(stats.gate_petals) == 90, "60 build: gate petals restored to 90 (got %d)" % int(stats.gate_petals))
					check(int(stats.atrium_petals) == 70, "60 build: atrium petals restored to 70 (got %d)" % int(stats.atrium_petals))
				return finish()
			elif Time.get_ticks_msec() - started_msec > 240000:
				check(false, "60 build: manager initialized within 240s")
				return finish()
	return false
