extends CharacterBody3D
## Momo, the museum's Shiba Inu (v4.4).
##
## A fully GDScript-built 3D dog — no binary assets, the same approach as
## the stylized visitor avatars. Recognizable Shiba proportions: orange
## back with cream chest / muzzle, pointed ears, curled tail, four legs
## with paws, black nose and eyes. The dog lives in the entrance area
## (the arrival gallery, wing 0) and never leaves it — except for
## occasional wander trips into the Garden Lounge court, always by
## validated waypoints (see _try_garden_trip).
##
## Behaviour — a simple, robust state machine:
##   IDLE: stand, breathe, look around, tail wags slowly.
##   WANDER: walk to a random destination on the open floor, trot legs,
##     then idle. Destinations are validated (museum floor underneath,
##     no wall between here and there) and the dog stops and picks a new
##     one if anything blocks it or it stops making progress — it never
##     walks through walls, furniture or paintings, and never gets stuck.
##     Every third wander tries the Garden Lounge court instead, hopping
##     via the Sculpture Hall and the garden gate, one validated leg
##     at a time.
##   SIT: sit down for a while (rear down, front up, tail wagging).
##   SLEEP: lie down at the resting mat, slow breathing, head down.
##     The dog always comes home to the entrance rest spot to sleep.
##   PETTED: the player pressed E nearby — the dog sits, wags fast and
##     tilts its head happily for a few seconds.
##   FOLLOW: after being petted, the dog follows the player for
##     FOLLOW_SECONDS, keeping about 1.2 m away, at a run (faster leg
##     swing, forward lean, stronger bob). When follow time runs out
##     the dog walks home to its rest spot instead of just idling.
##     It stops following if the player gets too far away.
##   SNIFF: stand still, head down, sniffing the floor for 2-4 s —
##     sometimes after idling, sometimes pausing at a waypoint.
##   BARK: VISUAL ONLY — head up, two quick head bobs, a small
##     front-paw hop, tail held stiff and up, ~1.5 s. There is no bark
##     sound file anywhere in the project, so this state is silent by
##     design. Triggered rarely from idle, or when the player rushes
##     at the dog.
##   PLAY: a play bow (front down, rear up — the inverse of SIT),
##     fast wag, and either quick short hops or a tight excited circle.
##     Entered after being petted about half the time, or when the
##     player stands still nearby.
##
## Face / life: the dog blinks every few seconds and twitches an ear
## now and then (pure GDScript transforms on the existing eye / ear
## nodes). Its torso is softened with cheek, haunch and chest-ruff
## spheres — still primitives, same orange / cream palette.
##
## The dog has real collision (a body box): the player can walk around
## it but never through it, and the dog's own obstacle checks keep it out
## of the player too. It never blocks the entrance spawn — its resting
## spot is off to the side of the arrival gallery.
##
## There is no NavigationRegion3D / navmesh in this project, so wandering
## uses validated waypoints on the open floor plane plus a short forward
## raycast and a stuck-recovery timer instead of NavigationAgent3D.

const DOG_NAME := "Momo"
const WANDER_SPEED := 0.9
const FOLLOW_SPEED := 1.7
const FOLLOW_SECONDS := 30.0
const FOLLOW_RANGE := 1.2
const FOLLOW_LOSE_RANGE := 20.0
const PETTED_SECONDS := 3.0
const GRAVITY := 14.0

## The arrival gallery floor (wing 0), in world x / z. The dog never
## wanders outside this rectangle. Exposed so tests can shrink it.
@export var wander_min := Vector2(-4.5, 1.5)
@export var wander_max := Vector2(7.5, 16.5)

## The Garden Lounge court (wing 0), in the same wing-local frame:
## the open-sky patch over the court (gallery_plan.gd:64,
## Rect2(-19.5, 25.5, 9, 9)), inset 1 m so the dog stays off the walls.
## Exposed so tests can shrink it.
@export var garden_min := Vector2(-18.5, 26.5)
@export var garden_max := Vector2(-11.5, 33.5)

## Waypoint just inside the court by the west-wall garden gate
## (gallery_plan.gd:170-172: the gate sits at z = 38.4 on the court's
## west wall, x = -21 or -24 by wing variant). (-19.5, 38.4) is open
## court floor in every variant, so it works as the hop point for
## garden trips and the way home. Exposed so tests can move it.
@export var garden_gate_point := Vector3(-19.5, 0.04, 38.4)

enum State { IDLE, WANDER, SIT, SLEEP, PETTED, FOLLOW, SNIFF, BARK, PLAY }

var rest_spot := Vector3(4.5, 0.04, 6.5)
var state: int = State.IDLE
var follow_time_left := 0.0
var destinations_reached := 0

var _target := Vector3.ZERO
var _has_target := false
## Waypoint queue for multi-leg trips (garden visits, the way home):
## destinations AFTER the current _target, in order.
var _waypoints: Array[Vector3] = []
var _pick_count := 0
var _state_timer := 0.0
var _trot_phase := 0.0
var _wag_phase := 0.0
var _breathe_time := 0.0
var _bark_phase := 0.0
var _play_phase := 0.0
var _play_circle := false
var _blink_timer := 3.0
var _blink_time := 0.0
var _ear_timer := 5.0
var _ear_twitch_time := 0.0
var _near_still_time := 0.0
var _stuck_timer := 0.0
var _last_pos := Vector3.ZERO
var _wander_cycles := 0
var _look_timer := 0.0
var _head_yaw_target := 0.0
var _player: Node3D = null

var _model: Node3D = null
var _body: Node3D = null
var _head_pivot: Node3D = null
var _tail_pivot: Node3D = null
var _eye_l: Node3D = null
var _eye_r: Node3D = null
var _ear_l: Node3D = null
var _ear_r: Node3D = null
var _legs := {}

func _ready() -> void:
	add_to_group("shiba_dog")
	_model = build_model()
	add_child(_model)
	# The pivots live under BodyPivot (see build_model), not directly
	# under the model root — looking them up on the root returns null
	# and the trot / wag / head-look would silently never run.
	_body = _model.get_node("BodyPivot")
	_head_pivot = _body.get_node("HeadPivot")
	_tail_pivot = _body.get_node("TailPivot")
	_eye_l = _head_pivot.get_node("EyeLeft")
	_eye_r = _head_pivot.get_node("EyeRight")
	_ear_l = _head_pivot.get_node("EarLeft")
	_ear_r = _head_pivot.get_node("EarRight")
	for leg_name in ["LegFLPivot", "LegFRPivot", "LegBLPivot", "LegBRPivot"]:
		_legs[leg_name] = _body.get_node(leg_name)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.32, 0.42, 0.68)
	shape.shape = box
	shape.position = Vector3(0, 0.25, 0)
	add_child(shape)
	# The name label floats above the dog.
	var label := Label3D.new()
	label.name = "NameLabel"
	label.text = DOG_NAME
	label.position = Vector3(0, 0.82, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.004
	label.font_size = 32
	label.modulate = Color(0.98, 0.82, 0.45)
	label.outline_size = 8
	label.outline_modulate = Color(0.08, 0.06, 0.04)
	add_child(label)
	floor_snap_length = 0.1
	_last_pos = global_position
	_enter_state(State.IDLE, randf_range(2.0, 5.0))

## Current state name, for prompts and tests.
func state_name() -> String:
	match state:
		State.IDLE: return "idle"
		State.WANDER: return "wander"
		State.SIT: return "sit"
		State.SLEEP: return "sleep"
		State.PETTED: return "petted"
		State.FOLLOW: return "follow"
		State.SNIFF: return "sniff"
		State.BARK: return "bark"
		State.PLAY: return "play"
	return "idle"

## The player petted the dog (E nearby). Happy reaction first, then the
## dog follows the player for a while. Petting again refreshes the follow.
func pet() -> void:
	if state == State.PETTED:
		return
	_enter_state(State.PETTED, PETTED_SECONDS)

## Rebase helper (museum_manager.gd): the entrance area shifts with the
## wings, so the dog and its resting spot move with it, like the
## entrance companion does. Both wander zones and the gate waypoint
## shift too — otherwise the dog would wander the old wing's floor
## after a rebase (the pre-v4.4 bug: only the rest spot moved).
func shift_origin(offset: Vector3) -> void:
	position -= offset
	rest_spot -= offset
	garden_gate_point -= offset
	var flat := Vector2(offset.x, offset.z)
	wander_min -= flat
	wander_max -= flat
	garden_min -= flat
	garden_max -= flat
	if _has_target:
		_target -= offset
	for i in _waypoints.size():
		_waypoints[i] -= offset

## Test hook: force a state immediately (sit / sleep / idle / wander /
## sniff / bark / play / petted / follow).
func force_state(state_name_value: String) -> void:
	match state_name_value:
		"sit": _enter_state(State.SIT, 5.0)
		"sleep": _enter_state(State.SLEEP, 12.0)
		"idle": _enter_state(State.IDLE, 5.0)
		"wander": _pick_destination()
		"sniff": _enter_state(State.SNIFF, 3.0)
		"bark": _enter_state(State.BARK, 1.5)
		"play": _enter_state(State.PLAY, 3.0)
		"petted": _enter_state(State.PETTED, PETTED_SECONDS)
		"follow": _enter_state(State.FOLLOW, FOLLOW_SECONDS)

func _enter_state(new_state: int, duration: float) -> void:
	state = new_state
	_state_timer = duration
	_stuck_timer = 0.0
	_last_pos = global_position
	if new_state == State.BARK:
		_bark_phase = 0.0
	if new_state == State.PLAY:
		_play_phase = 0.0
		_play_circle = randf() < 0.5
	if new_state != State.WANDER:
		_has_target = false
	if new_state == State.FOLLOW:
		follow_time_left = FOLLOW_SECONDS
	_apply_pose(0.0)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	_state_timer -= delta
	_breathe_time += delta
	_wag_phase += delta * _wag_rate()
	match state:
		State.IDLE:
			velocity.x = 0.0
			velocity.z = 0.0
			_idle_look(delta)
			_check_player_approach(delta)
			if _state_timer <= 0.0:
				_decide_next()
		State.WANDER:
			_walk_to_target(delta)
			if _state_timer <= 0.0:
				# Took too long to get there — give up and try elsewhere.
				_enter_state(State.IDLE, randf_range(2.0, 4.0))
		State.SIT:
			velocity.x = 0.0
			velocity.z = 0.0
			if _state_timer <= 0.0:
				_enter_state(State.IDLE, randf_range(2.0, 5.0))
		State.SLEEP:
			velocity.x = 0.0
			velocity.z = 0.0
			if _state_timer <= 0.0:
				_enter_state(State.IDLE, randf_range(2.0, 4.0))
		State.PETTED:
			velocity.x = 0.0
			velocity.z = 0.0
			if _state_timer <= 0.0:
				# About half the time the dog bursts into play first.
				if randf() < 0.5:
					_enter_state(State.PLAY, randf_range(2.5, 3.5))
				else:
					_enter_state(State.FOLLOW, FOLLOW_SECONDS)
		State.FOLLOW:
			follow_time_left -= delta
			_follow_player(delta)
			# _follow_player may itself have left FOLLOW (player gone
			# or teleported away) — only go home on a real expiry.
			if follow_time_left <= 0.0 and state == State.FOLLOW:
				# Follow time is up: walk home to the rest spot
				# instead of just idling wherever the player left it.
				_go_home()
		State.SNIFF:
			velocity.x = 0.0
			velocity.z = 0.0
			if _state_timer <= 0.0:
				if _waypoints.is_empty():
					_enter_state(State.IDLE, randf_range(2.0, 5.0))
				else:
					_advance_waypoint()
		State.BARK:
			# Visual only — there is no bark sound file in the
			# project, so this state is silent by design.
			velocity.x = 0.0
			velocity.z = 0.0
			_bark_phase += delta
			if _state_timer <= 0.0:
				_enter_state(State.IDLE, randf_range(2.0, 4.0))
		State.PLAY:
			_play_phase += delta
			if _play_circle:
				# A tight excited circle around the current spot.
				var fwd := -global_transform.basis.z
				velocity.x = fwd.x * 0.9
				velocity.z = fwd.z * 0.9
				rotation.y += delta * 2.2
			else:
				# Quick short hops in place (the bounce is in the pose).
				velocity.x = 0.0
				velocity.z = 0.0
			if _state_timer <= 0.0:
				if _find_player() != null:
					_enter_state(State.FOLLOW, FOLLOW_SECONDS)
				else:
					_enter_state(State.IDLE, randf_range(2.0, 4.0))
	_apply_pose(delta)
	_animate_legs(delta)
	_animate_tail()
	_animate_face(delta)
	move_and_slide()

## Pick what to do after idling: mostly wander, sometimes sniff or
## sit, sometimes bark, and sometimes walk home to the mat and sleep.
func _decide_next() -> void:
	var roll := randf()
	if roll < 0.03:
		_enter_state(State.BARK, 1.5)
	elif roll < 0.55:
		_pick_destination()
	elif roll < 0.65:
		_enter_state(State.SNIFF, randf_range(2.0, 4.0))
	elif roll < 0.82:
		_enter_state(State.SIT, randf_range(4.0, 8.0))
	else:
		_go_home()

## Walk home to the entrance rest spot to sleep. Straight there when
## the way is clear; otherwise hop via the garden gate and a staging
## point in the Sculpture Hall, one validated leg at a time, so a dog
## that followed the player into the court still finds its way back
## instead of walking through walls.
func _go_home() -> void:
	_waypoints.clear()
	if _path_is_clear(rest_spot):
		_target = rest_spot
		_has_target = true
		_enter_state(State.WANDER, 20.0)
		return
	var gate := garden_gate_point
	if _spot_is_open(gate) and _path_is_clear(gate):
		for _try in range(6):
			var staging := Vector3(randf_range(-20.0, -8.0), 0.04, randf_range(4.0, 16.0))
			if _spot_is_open(staging) and _path_is_clear_from(gate, staging) and _path_is_clear_from(staging, rest_spot):
				_waypoints = [staging, rest_spot]
				_target = gate
				_has_target = true
				_enter_state(State.WANDER, 90.0)
				return
	# Best effort: aim straight home; stuck recovery will re-pick.
	_target = rest_spot
	_has_target = true
	_enter_state(State.WANDER, 20.0)

## Move on to the next queued waypoint (garden trips, the way home).
func _advance_waypoint() -> void:
	if _waypoints.is_empty():
		_enter_state(State.IDLE, 2.0)
		return
	_target = _waypoints.pop_front()
	_has_target = true
	_enter_state(State.WANDER, 90.0)

func _pick_destination() -> void:
	_waypoints.clear()
	_pick_count += 1
	# Every third wander, try the Garden Lounge court instead of the
	# entrance floor. If the hop cannot be built (a doorway does not
	# line up), fall back to the entrance.
	if _pick_count % 3 == 0 and _try_garden_trip():
		return
	if _pick_in_rect(wander_min, wander_max, 25.0):
		return
	_enter_state(State.IDLE, randf_range(2.0, 4.0))

## Pick a validated destination inside one rectangle (a few tries,
## otherwise report failure so the caller can fall back).
func _pick_in_rect(rect_min: Vector2, rect_max: Vector2, duration: float) -> bool:
	for _try in range(8):
		var point := Vector3(
			randf_range(rect_min.x, rect_max.x),
			0.04,
			randf_range(rect_min.y, rect_max.y))
		if _spot_is_open(point) and _path_is_clear(point):
			_target = point
			_has_target = true
			_enter_state(State.WANDER, duration)
			return true
	return false

## A trip into the Garden Lounge court: staging point in the Sculpture
## Hall, then the garden gate waypoint, then a point inside the garden
## zone — each leg validated with _path_is_clear before it is queued.
## Returns false when no chain can be built (the caller falls back to
## the entrance floor); the dog never walks through a wall.
func _try_garden_trip() -> bool:
	# Already in the garden: just pick another garden point.
	var here := Vector2(global_position.x, global_position.z)
	if Rect2(garden_min, garden_max - garden_min).has_point(here):
		return _pick_in_rect(garden_min, garden_max, 25.0)
	for _try in range(6):
		var staging := Vector3(randf_range(-20.0, -8.0), 0.04, randf_range(4.0, 16.0))
		if not (_spot_is_open(staging) and _path_is_clear(staging)):
			continue
		var gate := garden_gate_point
		if not (_spot_is_open(gate) and _path_is_clear_from(staging, gate)):
			continue
		for _try2 in range(8):
			var point := Vector3(
				randf_range(garden_min.x, garden_max.x),
				0.04,
				randf_range(garden_min.y, garden_max.y))
			if _spot_is_open(point) and _path_is_clear_from(gate, point):
				_waypoints = [gate, point]
				_target = staging
				_has_target = true
				_enter_state(State.WANDER, 90.0)
				return true
	# Fallback: one straight hop to the gate, then into the garden.
	if _spot_is_open(garden_gate_point) and _path_is_clear(garden_gate_point):
		for _try in range(8):
			var point := Vector3(
				randf_range(garden_min.x, garden_max.x),
				0.04,
				randf_range(garden_min.y, garden_max.y))
			if _spot_is_open(point) and _path_is_clear_from(garden_gate_point, point):
				_waypoints = [point]
				_target = garden_gate_point
				_has_target = true
				_enter_state(State.WANDER, 90.0)
				return true
	return false

## True when the point has museum floor under it.
func _spot_is_open(point: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 2.0, point - Vector3.UP * 3.0, 1, [get_rid()]))
	if hit.is_empty():
		return false
	return (hit.collider as Node).is_in_group("museum_floor")

## True when nothing blocks a straight walk from here to the point
## (checked at dog chest height, so walls and furniture count).
func _path_is_clear(point: Vector3) -> bool:
	return _path_is_clear_from(global_position, point)

## Same check, but from an arbitrary start point — used to validate
## each leg of a multi-leg trip (garden visits, the way home) before
## the dog commits to it.
func _path_is_clear_from(from_pos: Vector3, point: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := from_pos + Vector3.UP * 0.3
	var to := point + Vector3.UP * 0.3
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()]))
	return hit.is_empty()

func _walk_to_target(delta: float) -> void:
	if not _has_target:
		_enter_state(State.IDLE, 2.0)
		return
	var to: Vector3 = _target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.25:
		destinations_reached += 1
		if not _waypoints.is_empty():
			# Intermediate waypoint on a multi-leg trip — sometimes
			# pause here to sniff before moving on.
			if randf() < 0.25:
				_enter_state(State.SNIFF, randf_range(2.0, 4.0))
			else:
				_advance_waypoint()
			return
		# Arrived home at the mat: a good moment for a nap.
		if _target.distance_to(rest_spot) < 0.5:
			_enter_state(State.SLEEP, randf_range(10.0, 18.0))
		else:
			_wander_cycles += 1
			_enter_state(State.IDLE, randf_range(3.0, 7.0))
		return
	# Something walked in front of the dog — stop and pick a new route.
	if _blocked_ahead():
		_pick_destination()
		return
	# No progress for a while means stuck against something the raycast
	# missed — recover by picking a new destination.
	_stuck_timer += delta
	if _stuck_timer > 2.5:
		if global_position.distance_to(_last_pos) < 0.05:
			_pick_destination()
			return
		_stuck_timer = 0.0
		_last_pos = global_position
	var dir := to.normalized()
	velocity.x = dir.x * WANDER_SPEED
	velocity.z = dir.z * WANDER_SPEED
	_face_direction(dir, delta)

func _follow_player(delta: float) -> void:
	var player := _find_player()
	if player == null:
		_enter_state(State.IDLE, 2.0)
		return
	var to: Vector3 = player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if dist > FOLLOW_LOSE_RANGE:
		# The player went far away (e.g. teleported to another wing).
		# The dog stays here and goes back to wandering — it never
		# teleports after the player.
		_enter_state(State.IDLE, 2.0)
		return
	if dist < FOLLOW_RANGE:
		velocity.x = 0.0
		velocity.z = 0.0
		_face_direction(to.normalized(), delta)
		return
	if _blocked_ahead():
		# Wait a beat instead of pushing through the player or a wall.
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var dir := to.normalized()
	velocity.x = dir.x * FOLLOW_SPEED
	velocity.z = dir.z * FOLLOW_SPEED
	_face_direction(dir, delta)

## Short forward raycast at chest height: walls, furniture, paintings
## and the player all count as obstacles.
func _blocked_ahead() -> bool:
	var space := get_world_3d().direct_space_state
	var forward := -global_transform.basis.z
	var from := global_position + Vector3.UP * 0.3
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
		from, from + forward * 0.9, 1, [get_rid()]))
	return not hit.is_empty()

func _find_player() -> Node3D:
	if _player != null and is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player

func _face_direction(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 6.0))

## Idle head look-around: glance left and right every few seconds.
func _idle_look(delta: float) -> void:
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(2.5, 5.0)
		_head_yaw_target = randf_range(-0.6, 0.6)
	if _head_pivot != null:
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, _head_yaw_target, minf(1.0, delta * 3.0))

## While idling, react to the player: a fast approach sometimes earns
## a (silent) bark, and a player who stands still nearby for a while
## earns a play bow.
func _check_player_approach(delta: float) -> void:
	var player := _find_player()
	if player == null:
		_near_still_time = 0.0
		return
	var to: Vector3 = global_position - player.global_position
	to.y = 0.0
	var dist := to.length()
	var pvel := Vector3.ZERO
	if player is CharacterBody3D:
		pvel = (player as CharacterBody3D).velocity
	var pspeed := Vector2(pvel.x, pvel.z).length()
	if dist < 5.0 and pspeed > 3.0 and dist > 0.01:
		var approaching := Vector2(pvel.x, pvel.z).dot(Vector2(to.x, to.z).normalized()) > 0.7
		if approaching and randf() < delta * 0.5:
			_enter_state(State.BARK, 1.5)
			_near_still_time = 0.0
			return
	if dist < 3.0 and pspeed < 0.5:
		_near_still_time += delta
		if _near_still_time > 4.0:
			_near_still_time = 0.0
			_enter_state(State.PLAY, randf_range(2.5, 3.5))
	else:
		_near_still_time = 0.0

## Tail wag rate (radians / second): slow when calm, fast when happy,
## still when asleep or barking (the bark holds the tail stiff).
func _wag_rate() -> float:
	if state == State.PETTED or state == State.FOLLOW or state == State.PLAY:
		return 14.0
	if state == State.SLEEP or state == State.BARK:
		return 0.0
	if state == State.SNIFF:
		return 2.0
	return 4.0

## Body pose per state, blended toward the target pose.
func _apply_pose(delta: float) -> void:
	if _model == null:
		return
	var target_y := 0.0
	var target_pitch := 0.0
	var target_head_pitch := 0.0
	var target_head_roll := 0.0
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	match state:
		State.SIT, State.PETTED:
			target_y = -0.08
			target_pitch = 0.35
			if state == State.PETTED:
				target_head_roll = 0.25
		State.SLEEP:
			target_y = -0.15
			target_head_pitch = -0.5
		State.SNIFF:
			# Head down to the floor. (Sign check: SLEEP uses -0.5
			# for head-down, and positive rotation.x lifts the nose;
			# -0.5 is the down direction, confirmed by renders.)
			target_y = -0.02
			target_head_pitch = -0.5
		State.BARK:
			# Head up, two quick bobs + a small front-paw hop over
			# ~1.5 s (8 rad/s is about two bobs in the bark).
			target_y = 0.02 + maxf(0.0, sin(_bark_phase * 8.0)) * 0.03
			target_head_pitch = 0.35 + sin(_bark_phase * 8.0) * 0.15
		State.PLAY:
			# Play bow: front down, rear up — the inverse of SIT —
			# with the head lowered. Hops bounce the body.
			target_pitch = -0.30
			target_head_pitch = -0.35
			if _play_circle:
				target_y = -0.04
			else:
				target_y = -0.04 + absf(sin(_play_phase * 6.0)) * 0.05
		State.FOLLOW:
			# A run leans forward; the bob is added below.
			if planar_speed > 1.2:
				target_pitch = -0.12
	# Barks move fast, so blend them faster than the slow poses.
	var blend := 1.0 if delta == 0.0 else minf(1.0, delta * (12.0 if state == State.BARK else 5.0))
	_model.position.y = lerpf(_model.position.y, target_y, blend)
	_model.rotation.x = lerpf(_model.rotation.x, target_pitch, blend)
	if _head_pivot != null:
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, target_head_pitch, blend)
		_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, target_head_roll, blend)
	# Run bob: a stronger vertical bounce while following at speed,
	# on top of the pose above.
	if state == State.FOLLOW and planar_speed > 1.2:
		_model.position.y += sin(_trot_phase) * 0.02
	# Breathing: a slow rise and fall of the body, slower while asleep.
	var breathe_rate := 1.2 if state != State.SLEEP else 0.6
	var breathe := sin(_breathe_time * breathe_rate) * 0.015
	_body.scale.y = 1.0 + breathe

## Diagonal trot while moving: front-left with back-right, and the
## opposite pair — the way a real dog walks. At a run (planar speed
## above ~1.2, i.e. FOLLOW) the swing opens up from 0.5 to 0.8 rad.
func _animate_legs(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var moving := planar_speed > 0.1
	var target := 1.0 if moving else 0.0
	if moving:
		_trot_phase += delta * (planar_speed / 0.45) * PI
	var s := sin(_trot_phase)
	var swing := (0.8 if planar_speed > 1.2 else 0.5) * target
	_set_leg("LegFLPivot", s * swing)
	_set_leg("LegBRPivot", s * swing)
	_set_leg("LegFRPivot", -s * swing)
	_set_leg("LegBLPivot", -s * swing)

func _set_leg(pivot_name: String, swing: float) -> void:
	var pivot := _legs.get(pivot_name) as Node3D
	if pivot != null:
		pivot.rotation.x = swing

func _animate_tail() -> void:
	if _tail_pivot == null:
		return
	if state == State.BARK:
		# Bark: tail held stiff and up, no wag.
		_tail_pivot.rotation.y = 0.1
		_tail_pivot.rotation.x = 0.25
		return
	_tail_pivot.rotation.x = 0.0
	_tail_pivot.rotation.y = sin(_wag_phase) * 0.5

## Face life: blink (flatten the eyes briefly every 3-6 s) and an
## occasional ear twitch — pure transforms on the existing nodes.
func _animate_face(delta: float) -> void:
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(3.0, 6.0)
		_blink_time = 0.12
	if _blink_time > 0.0:
		_blink_time -= delta
	var eye_y := 0.1 if _blink_time > 0.0 else 1.0
	if _eye_l != null:
		_eye_l.scale.y = eye_y
	if _eye_r != null:
		_eye_r.scale.y = eye_y
	_ear_timer -= delta
	if _ear_timer <= 0.0:
		_ear_timer = randf_range(4.0, 8.0)
		_ear_twitch_time = 0.25
	if _ear_twitch_time > 0.0:
		_ear_twitch_time -= delta
		var jitter := sin(_breathe_time * 40.0) * 0.15
		if _ear_l != null:
			_ear_l.rotation.z = 0.18 + jitter
		if _ear_r != null:
			_ear_r.rotation.z = -0.18 - jitter
	else:
		if _ear_l != null:
			_ear_l.rotation.z = 0.18
		if _ear_r != null:
			_ear_r.rotation.z = -0.18

# ------------------------------------------------------------------- model

static func _mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

static func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	parent.add_child(part)
	return part

static func _sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	parent.add_child(part)
	return part

static func _cylinder(parent: Node3D, node_name: String, top_radius: float, bottom_radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	parent.add_child(part)
	return part

static func _pivot(parent: Node3D, node_name: String, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)
	return pivot

## Build the Shiba model: orange back, cream chest / muzzle / paws,
## pointed ears, curled tail, four legs on pivots so they can trot.
## The dog faces -Z, the same direction the visitor avatars face.
static func build_model() -> Node3D:
	var orange := _mat(Color(0.78, 0.48, 0.20))
	var cream := _mat(Color(0.93, 0.86, 0.72))
	var dark := _mat(Color(0.09, 0.07, 0.06), 0.4)
	var model := Node3D.new()
	model.name = "DogModel"
	# BodyPivot carries the body so sit / sleep can pitch and lower it
	# without moving the physics body.
	var body := Node3D.new()
	body.name = "BodyPivot"
	model.add_child(body)
	# Torso: a long body, slightly rounded by the chest sphere.
	_box(body, "Torso", Vector3(0.26, 0.26, 0.62), Vector3(0, 0.30, 0), orange)
	_sphere(body, "Chest", 0.13, Vector3(0, 0.30, -0.26), orange)
	_box(body, "Belly", Vector3(0.20, 0.07, 0.48), Vector3(0, 0.185, 0.02), cream)
	_box(body, "ChestPatch", Vector3(0.18, 0.16, 0.06), Vector3(0, 0.27, -0.30), cream)
	# Softening shapes (still primitives, same palette): a haunch
	# round over each rear hip and a fluffy cream chest ruff, so the
	# torso reads less like a box.
	_sphere(body, "HaunchLeft", 0.11, Vector3(-0.11, 0.27, 0.22), orange)
	_sphere(body, "HaunchRight", 0.11, Vector3(0.11, 0.27, 0.22), orange)
	_sphere(body, "ChestRuff", 0.10, Vector3(0, 0.20, -0.30), cream)
	# Head on a pivot (look-around, happy tilt, sleep).
	var head := _pivot(body, "HeadPivot", Vector3(0, 0.42, -0.36))
	_box(head, "Head", Vector3(0.22, 0.20, 0.20), Vector3(0, 0, 0), orange)
	_box(head, "Muzzle", Vector3(0.13, 0.09, 0.12), Vector3(0, -0.05, -0.14), cream)
	_sphere(head, "Nose", 0.028, Vector3(0, -0.03, -0.205), dark)
	_sphere(head, "EyeLeft", 0.022, Vector3(-0.06, 0.03, -0.10), dark)
	_sphere(head, "EyeRight", 0.022, Vector3(0.06, 0.03, -0.10), dark)
	# Cream cheek puffs on either side of the muzzle.
	_sphere(head, "CheekLeft", 0.045, Vector3(-0.085, -0.05, -0.08), cream)
	_sphere(head, "CheekRight", 0.045, Vector3(0.085, -0.05, -0.08), cream)
	# Pointed ears, tilted slightly outward (triangular prisms).
	var ear_l := MeshInstance3D.new()
	ear_l.name = "EarLeft"
	var prism_l := PrismMesh.new()
	prism_l.size = Vector3(0.07, 0.10, 0.05)
	ear_l.mesh = prism_l
	ear_l.material_override = orange
	ear_l.position = Vector3(-0.07, 0.13, 0.01)
	ear_l.rotation.z = 0.18
	head.add_child(ear_l)
	var ear_r := MeshInstance3D.new()
	ear_r.name = "EarRight"
	var prism_r := PrismMesh.new()
	prism_r.size = Vector3(0.07, 0.10, 0.05)
	ear_r.mesh = prism_r
	ear_r.material_override = orange
	ear_r.position = Vector3(0.07, 0.13, 0.01)
	ear_r.rotation.z = -0.18
	head.add_child(ear_r)
	# Curled tail: three short segments rising from the rear and curling
	# forward over the back, cream tip. The pivot wags it.
	var tail := _pivot(body, "TailPivot", Vector3(0, 0.40, 0.30))
	var seg1 := _cylinder(tail, "TailBase", 0.03, 0.035, 0.14, Vector3(0, 0.06, 0.03), orange)
	seg1.rotation.x = 0.5
	var seg2 := _cylinder(tail, "TailMid", 0.025, 0.03, 0.12, Vector3(0, 0.15, 0.10), orange)
	seg2.rotation.x = 1.0
	var seg3 := _cylinder(tail, "TailTip", 0.02, 0.025, 0.10, Vector3(0, 0.20, 0.16), cream)
	seg3.rotation.x = 1.5
	# Four legs on hip / shoulder pivots so they can trot. Front legs
	# under the chest, back legs under the hips; cream paws.
	for leg in [
		["LegFLPivot", Vector3(-0.09, 0.24, -0.22)],
		["LegFRPivot", Vector3(0.09, 0.24, -0.22)],
		["LegBLPivot", Vector3(-0.09, 0.24, 0.22)],
		["LegBRPivot", Vector3(0.09, 0.24, 0.22)],
	]:
		var pivot := _pivot(body, leg[0], leg[1])
		_cylinder(pivot, "Leg", 0.035, 0.032, 0.20, Vector3(0, -0.10, 0), orange)
		_box(pivot, "Paw", Vector3(0.07, 0.05, 0.10), Vector3(0, -0.21, -0.01), cream)
	return model

## The dog's resting mat: a woven tatami-style mat with a darker border,
## placed at the rest spot by the museum manager.
static func build_rest_mat() -> Node3D:
	var mat := Node3D.new()
	mat.name = "DogRestMat"
	var straw := _mat(Color(0.72, 0.60, 0.35))
	var border := _mat(Color(0.45, 0.30, 0.18))
	_box(mat, "MatBorder", Vector3(0.98, 0.02, 0.78), Vector3(0, 0.015, 0), border)
	_box(mat, "MatTop", Vector3(0.90, 0.02, 0.70), Vector3(0, 0.03, 0), straw)
	return mat
