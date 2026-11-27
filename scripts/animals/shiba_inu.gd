extends CharacterBody3D
## Momo, the museum's Shiba Inu (v4.3).
##
## A fully GDScript-built 3D dog — no binary assets, the same approach as
## the stylized visitor avatars. Recognizable Shiba proportions: orange
## back with cream chest / muzzle, pointed ears, curled tail, four legs
## with paws, black nose and eyes. The dog lives in the entrance area
## (the arrival gallery, wing 0) and never leaves it.
##
## Behaviour — a simple, robust state machine:
##   IDLE: stand, breathe, look around, tail wags slowly.
##   WANDER: walk to a random destination on the open floor, trot legs,
##     then idle. Destinations are validated (museum floor underneath,
##     no wall between here and there) and the dog stops and picks a new
##     one if anything blocks it or it stops making progress — it never
##     walks through walls, furniture or paintings, and never gets stuck.
##   SIT: sit down for a while (rear down, front up, tail wagging).
##   SLEEP: lie down at the resting mat, slow breathing, head down.
##   PETTED: the player pressed E nearby — the dog sits, wags fast and
##     tilts its head happily for a few seconds.
##   FOLLOW: after being petted, the dog follows the player for
##     FOLLOW_SECONDS, keeping about 1.2 m away, then goes back to
##     wandering. It stops following if the player gets too far away.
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

enum State { IDLE, WANDER, SIT, SLEEP, PETTED, FOLLOW }

var rest_spot := Vector3(4.5, 0.04, 6.5)
var state: int = State.IDLE
var follow_time_left := 0.0
var destinations_reached := 0

var _target := Vector3.ZERO
var _has_target := false
var _state_timer := 0.0
var _trot_phase := 0.0
var _wag_phase := 0.0
var _breathe_time := 0.0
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
	return "idle"

## The player petted the dog (E nearby). Happy reaction first, then the
## dog follows the player for a while. Petting again refreshes the follow.
func pet() -> void:
	if state == State.PETTED:
		return
	_enter_state(State.PETTED, PETTED_SECONDS)

## Rebase helper (museum_manager.gd): the entrance area shifts with the
## wings, so the dog and its resting spot move with it, like the
## entrance companion does.
func shift_origin(offset: Vector3) -> void:
	position -= offset
	rest_spot -= offset
	if _has_target:
		_target -= offset

## Test hook: force a state immediately (sit / sleep / idle / wander).
func force_state(state_name_value: String) -> void:
	match state_name_value:
		"sit": _enter_state(State.SIT, 5.0)
		"sleep": _enter_state(State.SLEEP, 12.0)
		"idle": _enter_state(State.IDLE, 5.0)
		"wander": _pick_destination()

func _enter_state(new_state: int, duration: float) -> void:
	state = new_state
	_state_timer = duration
	_stuck_timer = 0.0
	_last_pos = global_position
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
				_enter_state(State.FOLLOW, FOLLOW_SECONDS)
		State.FOLLOW:
			follow_time_left -= delta
			_follow_player(delta)
			if follow_time_left <= 0.0:
				_enter_state(State.IDLE, randf_range(2.0, 4.0))
	_apply_pose(delta)
	_animate_legs(delta)
	_animate_tail()
	move_and_slide()

## Pick what to do after idling: mostly wander, sometimes sit, and
## sometimes walk home to the mat and sleep there.
func _decide_next() -> void:
	var roll := randf()
	if roll < 0.62:
		_pick_destination()
	elif roll < 0.82:
		_enter_state(State.SIT, randf_range(4.0, 8.0))
	else:
		_target = rest_spot
		_has_target = true
		_enter_state(State.WANDER, 20.0)

func _pick_destination() -> void:
	# A few tries to find a reachable open spot; otherwise stay put.
	for _try in range(8):
		var point := Vector3(
			randf_range(wander_min.x, wander_max.x),
			0.04,
			randf_range(wander_min.y, wander_max.y))
		if _spot_is_open(point) and _path_is_clear(point):
			_target = point
			_has_target = true
			_enter_state(State.WANDER, 25.0)
			return
	_enter_state(State.IDLE, randf_range(2.0, 4.0))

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
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.3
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

## Tail wag rate (radians / second): slow when calm, fast when happy.
func _wag_rate() -> float:
	if state == State.PETTED or state == State.FOLLOW:
		return 14.0
	if state == State.SLEEP:
		return 0.0
	return 4.0

## Body pose per state, blended toward the target pose.
func _apply_pose(delta: float) -> void:
	if _model == null:
		return
	var target_y := 0.0
	var target_pitch := 0.0
	var target_head_pitch := 0.0
	var target_head_roll := 0.0
	match state:
		State.SIT, State.PETTED:
			target_y = -0.08
			target_pitch = 0.35
			if state == State.PETTED:
				target_head_roll = 0.25
		State.SLEEP:
			target_y = -0.15
			target_head_pitch = -0.5
	var blend := 1.0 if delta == 0.0 else minf(1.0, delta * 5.0)
	_model.position.y = lerpf(_model.position.y, target_y, blend)
	_model.rotation.x = lerpf(_model.rotation.x, target_pitch, blend)
	if _head_pivot != null:
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, target_head_pitch, blend)
		_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, target_head_roll, blend)
	# Breathing: a slow rise and fall of the body, slower while asleep.
	var breathe_rate := 1.2 if state != State.SLEEP else 0.6
	var breathe := sin(_breathe_time * breathe_rate) * 0.015
	_body.scale.y = 1.0 + breathe

## Diagonal trot while moving: front-left with back-right, and the
## opposite pair — the way a real dog walks.
func _animate_legs(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var moving := planar_speed > 0.1
	var target := 1.0 if moving else 0.0
	if moving:
		_trot_phase += delta * (planar_speed / 0.45) * PI
	var s := sin(_trot_phase)
	var swing := 0.5 * target
	_set_leg("LegFLPivot", s * swing)
	_set_leg("LegBRPivot", s * swing)
	_set_leg("LegFRPivot", -s * swing)
	_set_leg("LegBLPivot", -s * swing)

func _set_leg(pivot_name: String, swing: float) -> void:
	var pivot := _legs.get(pivot_name) as Node3D
	if pivot != null:
		pivot.rotation.x = swing

func _animate_tail() -> void:
	if _tail_pivot != null:
		_tail_pivot.rotation.y = sin(_wag_phase) * 0.5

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
	# Head on a pivot (look-around, happy tilt, sleep).
	var head := _pivot(body, "HeadPivot", Vector3(0, 0.42, -0.36))
	_box(head, "Head", Vector3(0.22, 0.20, 0.20), Vector3(0, 0, 0), orange)
	_box(head, "Muzzle", Vector3(0.13, 0.09, 0.12), Vector3(0, -0.05, -0.14), cream)
	_sphere(head, "Nose", 0.028, Vector3(0, -0.03, -0.205), dark)
	_sphere(head, "EyeLeft", 0.022, Vector3(-0.06, 0.03, -0.10), dark)
	_sphere(head, "EyeRight", 0.022, Vector3(0.06, 0.03, -0.10), dark)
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
