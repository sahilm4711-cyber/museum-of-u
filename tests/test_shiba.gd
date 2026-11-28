extends SceneTree
## Momo the Shiba — Phase 4 behaviour tests (2026-11-28).
##
## Drives the live dog (force_state() / state_name() test hooks) in a
## small empty arena: a flat museum floor, no walls unless a test adds
## one. The exported wander / garden rects are shrunk into the arena
## so every destination the dog picks is reachable here.
##
## Checks:
##  (a) all states exist and force_state() reaches them (idle, wander,
##      sit, sleep, petted, follow, sniff, bark, play);
##  (b) timer expiry moves sit / sleep / sniff / bark back to idle,
##      and play back to follow when the player is near (idle when not);
##  (c) PETTED ends in FOLLOW or PLAY, and PLAY ends in FOLLOW;
##  (d) FOLLOW expiry sets a return-home target (WANDER toward the
##      rest spot) and the dog actually walks home and sleeps;
##  (e) at a run (FOLLOW, 1.7 m/s) the leg swing opens up (> 0.6 rad
##      vs the 0.5 walk swing) and the body leans forward;
##  (f) _blocked_ahead() is true face-to-face with a wall and the dog
##      does not move into it;
##  (g) 30 wander picks all land inside a known zone (entrance rect,
##      garden rect, gate waypoint, or the Sculpture Hall staging rect);
##  (h) a garden trip builds a validated waypoint chain ending inside
##      the garden rect, and a dog already in the garden picks
##      straight inside it;
##  (i) the way home from the garden uses the gate + staging chain
##      when a wall blocks the straight line home;
##  (j) blink flattens the eyes, and the eye / ear nodes exist;
##  (k) shift_origin() rebases the wander rects, the garden rects,
##      the gate waypoint, the rest spot, the target and the queued
##      waypoints.
## Run: godot --headless --path . -s res://tests/test_shiba.gd

const ShibaInu = preload("res://scripts/animals/shiba_inu.gd")

var failures: Array[String] = []
var passes := 0
var dog: Node
var player: Node3D
var floor_body: StaticBody3D

func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("PASS " + label)
	else:
		print("FAIL " + label)
		failures.append(label)

func _step(n: int) -> void:
	for i in n:
		await physics_frame

func _in_known_zone(p: Vector3) -> bool:
	var v := Vector2(p.x, p.z)
	if Rect2(dog.wander_min, dog.wander_max - dog.wander_min).has_point(v):
		return true
	if Rect2(dog.garden_min, dog.garden_max - dog.garden_min).has_point(v):
		return true
	if v.distance_to(Vector2(dog.garden_gate_point.x, dog.garden_gate_point.z)) < 0.6:
		return true
	# Sculpture Hall staging rect used by garden trips / the way home.
	if v.x >= -20.0 and v.x <= -8.0 and v.y >= 4.0 and v.y <= 16.0:
		return true
	return false

func _in_rect(p: Vector3, rect_min: Vector2, rect_max: Vector2) -> bool:
	var v := Vector2(p.x, p.z)
	return Rect2(rect_min, rect_max - rect_min).has_point(v)

func _initialize() -> void:
	seed(12345)
	# Flat floor on layer 1, in the museum_floor group.
	floor_body = StaticBody3D.new()
	floor_body.name = "TestFloor"
	floor_body.add_to_group("museum_floor")
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(40, 1, 40)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	# Mock player (kept far away unless a test needs it near).
	player = CharacterBody3D.new()
	player.name = "TestPlayer"
	player.add_to_group("player")
	player.position = Vector3(30, 0.04, 30)
	root.add_child(player)
	# The dog, with both wander zones shrunk into the arena.
	dog = ShibaInu.new()
	dog.name = "Momo"
	dog.position = Vector3(0, 0.04, 5)
	dog.rest_spot = Vector3(1.0, 0.04, 6.0)
	dog.wander_min = Vector2(-2, 3)
	dog.wander_max = Vector2(2, 8)
	dog.garden_min = Vector2(3, 3)
	dog.garden_max = Vector2(5, 6)
	dog.garden_gate_point = Vector3(2.5, 0.04, 4.5)
	root.add_child(dog)
	await _step(5)

	# (a) every state is reachable through the test hook.
	for s in ["sit", "sleep", "sniff", "bark", "play", "idle"]:
		dog.force_state(s)
		await _step(2)
		check(dog.state_name() == s, "force_state %s -> state_name %s" % [s, dog.state_name()])
	dog.force_state("wander")
	await _step(2)
	check(dog.state_name() == "wander", "force_state wander -> wander (got %s)" % dog.state_name())

	# (b) timer expiry transitions.
	dog.force_state("sit")
	dog._state_timer = 0.05
	await _step(5)
	check(dog.state_name() == "idle", "sit expiry -> idle (got %s)" % dog.state_name())
	dog.force_state("sleep")
	dog._state_timer = 0.05
	await _step(5)
	check(dog.state_name() == "idle", "sleep expiry -> idle (got %s)" % dog.state_name())
	dog.force_state("sniff")
	dog._state_timer = 0.05
	await _step(5)
	check(dog.state_name() == "idle", "sniff expiry (no waypoints) -> idle (got %s)" % dog.state_name())
	dog.force_state("bark")
	dog._state_timer = 0.05
	await _step(5)
	check(dog.state_name() == "idle", "bark expiry -> idle (got %s)" % dog.state_name())
	dog.force_state("play")
	dog._state_timer = 0.05
	await _step(5)
	check(dog.state_name() == "idle", "play expiry (no player near) -> idle (got %s)" % dog.state_name())

	# (c) PETTED ends in FOLLOW or PLAY, and PLAY ends in FOLLOW.
	player.position = Vector3(0.5, 0.04, 5.5)
	dog.force_state("idle")
	dog.pet()
	await _step(2)
	check(dog.state_name() == "petted", "pet() -> petted (got %s)" % dog.state_name())
	dog._state_timer = 0.05
	await _step(5)
	check(dog.state_name() == "follow" or dog.state_name() == "play",
		"petted expiry -> follow or play (got %s)" % dog.state_name())
	if dog.state_name() == "play":
		dog._state_timer = 0.05
		await _step(5)
	check(dog.state_name() == "follow", "play expiry (player near) -> follow (got %s)" % dog.state_name())

	# (d) FOLLOW expiry sets a return-home target and the dog walks
	# home to the mat and sleeps there.
	dog.position = Vector3(0, 0.04, 5)
	dog.velocity = Vector3.ZERO
	player.position = Vector3(0.5, 0.04, 5.5)
	dog.force_state("follow")
	dog.follow_time_left = 0.05
	await _step(5)
	check(dog.state_name() == "wander", "follow expiry -> wander (got %s)" % dog.state_name())
	check(dog._has_target, "follow expiry -> has a target")
	check(dog._target.distance_to(dog.rest_spot) < 0.5,
		"follow expiry -> target is the rest spot (%.2f m away)" % dog._target.distance_to(dog.rest_spot))
	var slept := false
	for i in 300:
		await physics_frame
		if dog.state_name() == "sleep":
			slept = true
			break
	check(slept, "dog walks home and sleeps at the rest spot")

	# (e) run gait: at FOLLOW speed the leg swing opens up and the
	# body leans forward.
	dog.position = Vector3(0, 0.04, 5)
	dog.rotation.y = 0.0
	dog.velocity = Vector3.ZERO
	player.position = Vector3(3, 0.04, 5)
	dog.force_state("follow")
	var max_swing := 0.0
	var ran := false
	for i in 30:
		await physics_frame
		var planar := Vector2(dog.velocity.x, dog.velocity.z).length()
		if planar > 1.2:
			ran = true
		var leg := dog._legs.get("LegFLPivot") as Node3D
		if leg != null:
			max_swing = maxf(max_swing, absf(leg.rotation.x))
	check(ran, "follow moves at run speed (> 1.2 m/s)")
	check(max_swing > 0.6, "run leg swing opens up (max %.2f rad > 0.6)" % max_swing)
	check(dog._model.rotation.x < -0.05, "run leans the body forward (pitch %.2f)" % dog._model.rotation.x)

	# (f) _blocked_ahead() stops the dog at a wall.
	player.position = Vector3(30, 0.04, 30)
	dog.position = Vector3(0, 0.04, 5)
	dog.rotation.y = 0.0
	dog.velocity = Vector3.ZERO
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(0.6, 1.0, 0.2)
	wall_shape.shape = wall_box
	wall_shape.position = Vector3(0, 0.5, 0)
	wall.add_child(wall_shape)
	wall.position = Vector3(0, 0, 4.4)
	root.add_child(wall)
	await _step(2)
	check(dog._blocked_ahead(), "_blocked_ahead() true face-to-face with a wall")
	dog.force_state("wander")
	dog._target = Vector3(0, 0.04, 2)
	dog._has_target = true
	dog._waypoints.clear()
	dog.velocity = Vector3.ZERO
	var before: Vector3 = dog.global_position
	await _step(1)
	check(Vector2(dog.velocity.x, dog.velocity.z).length() < 0.05,
		"blocked dog does not move (speed %.3f)" % Vector2(dog.velocity.x, dog.velocity.z).length())
	check(dog.global_position.distance_to(before) < 0.05, "blocked dog stays put")
	wall.queue_free()
	await _step(2)

	# (g) wander picks stay inside known zones.
	var bad := 0
	var picked := 0
	for i in 30:
		dog._pick_destination()
		if dog._has_target:
			picked += 1
			if not _in_known_zone(dog._target):
				bad += 1
			for wp in dog._waypoints:
				if not _in_known_zone(wp):
					bad += 1
	check(picked > 0, "wander picks produced targets (%d)" % picked)
	check(bad == 0, "all wander targets/waypoints inside known zones (%d outside)" % bad)

	# (h) garden trip: a validated chain ending inside the garden.
	dog.position = Vector3(0, 0.04, 5)
	dog.velocity = Vector3.ZERO
	dog._waypoints.clear()
	var ok: bool = dog._try_garden_trip()
	check(ok, "garden trip chain builds in the open arena")
	if ok:
		check(not dog._waypoints.is_empty(), "garden trip has queued waypoints")
		var last: Vector3 = dog._waypoints[dog._waypoints.size() - 1]
		check(_in_rect(last, dog.garden_min, dog.garden_max),
			"garden trip ends inside the garden rect (%.1f, %.1f)" % [last.x, last.z])
		check(_in_known_zone(dog._target), "garden trip first hop is a known zone")
		await _step(5)
		check(Vector2(dog.velocity.x, dog.velocity.z).length() > 0.5,
			"dog walks toward the first garden waypoint")
	# Already in the garden: pick straight inside it.
	dog.position = Vector3(4, 0.04, 4.5)
	dog.velocity = Vector3.ZERO
	dog._waypoints.clear()
	var ok2: bool = dog._try_garden_trip()
	check(ok2, "in-garden trip picks a garden point")
	if ok2:
		check(_in_rect(dog._target, dog.garden_min, dog.garden_max),
			"in-garden target inside the garden rect (%.1f, %.1f)" % [dog._target.x, dog._target.z])
		check(dog._waypoints.is_empty(), "in-garden trip needs no waypoints")

	# (i) the way home uses the gate + staging chain when a wall
	# blocks the straight line home.
	dog.position = Vector3(4, 0.04, 4.5)
	dog.velocity = Vector3.ZERO
	var home_wall := StaticBody3D.new()
	var home_shape := CollisionShape3D.new()
	var home_box := BoxShape3D.new()
	home_box.size = Vector3(4, 2, 0.2)
	home_shape.shape = home_box
	home_shape.position = Vector3(0, 1.0, 0)
	home_wall.add_child(home_shape)
	home_wall.position = Vector3(4, 0, 5.0)
	root.add_child(home_wall)
	await _step(2)
	check(not dog._path_is_clear(dog.rest_spot), "test wall blocks the straight line home")
	dog._go_home()
	check(dog.state_name() == "wander", "chained go-home -> wander (got %s)" % dog.state_name())
	check(dog._target.distance_to(dog.garden_gate_point) < 0.1,
		"chained go-home first hop is the gate waypoint")
	check(dog._waypoints.size() == 2, "chained go-home queues staging + rest (%d)" % dog._waypoints.size())
	if dog._waypoints.size() == 2:
		check(dog._waypoints[1].distance_to(dog.rest_spot) < 0.1,
			"chained go-home ends at the rest spot")
	home_wall.queue_free()
	await _step(2)

	# (j) blink flattens the eyes; eye / ear nodes exist.
	check(dog._eye_l != null and dog._eye_r != null, "eye nodes exist")
	check(dog._ear_l != null and dog._ear_r != null, "ear nodes exist")
	dog._blink_timer = 10.0
	dog._blink_time = 0.1
	await _step(2)
	check(dog._eye_l.scale.y < 0.5 and dog._eye_r.scale.y < 0.5,
		"blink flattens the eyes (scale.y %.2f)" % dog._eye_l.scale.y)
	dog._blink_time = 0.0
	await _step(2)
	check(is_equal_approx(dog._eye_l.scale.y, 1.0), "eyes open again after a blink")

	# (k) shift_origin() rebases both zones, the gate, the rest spot,
	# the target and the queued waypoints.
	var old_wmin: Vector2 = dog.wander_min
	var old_wmax: Vector2 = dog.wander_max
	var old_gmin: Vector2 = dog.garden_min
	var old_gmax: Vector2 = dog.garden_max
	var old_gate: Vector3 = dog.garden_gate_point
	var old_rest: Vector3 = dog.rest_spot
	dog._target = Vector3(1, 0.04, 5)
	dog._has_target = true
	dog._waypoints.clear()
	dog._waypoints.append(Vector3(2, 0.04, 6))
	dog.shift_origin(Vector3(2, 0, 3))
	check(dog.wander_min == old_wmin - Vector2(2, 3), "shift_origin rebases wander_min")
	check(dog.wander_max == old_wmax - Vector2(2, 3), "shift_origin rebases wander_max")
	check(dog.garden_min == old_gmin - Vector2(2, 3), "shift_origin rebases garden_min")
	check(dog.garden_max == old_gmax - Vector2(2, 3), "shift_origin rebases garden_max")
	check(dog.garden_gate_point == old_gate - Vector3(2, 0, 3), "shift_origin rebases the gate waypoint")
	check(dog.rest_spot == old_rest - Vector3(2, 0, 3), "shift_origin rebases the rest spot")
	check(dog._target == Vector3(-1, 0.04, 2), "shift_origin rebases the target")
	check(dog._waypoints.size() == 1 and dog._waypoints[0] == Vector3(0, 0.04, 3),
		"shift_origin rebases queued waypoints")

	if failures.is_empty():
		print("TEST_SHIBA_RESULT: ALL PASS (%d checks)" % passes)
	else:
		print("TEST_SHIBA_RESULT: %d FAILURES (%d passed): %s" % [failures.size(), passes, ", ".join(failures)])
		quit(1)
		return
	print("TEST_SHIBA_DONE")
	quit(0)
