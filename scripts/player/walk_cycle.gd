extends RefCounted
## Procedural walk cycle for the stylized visitor avatars (male/female).
##
## Legs swing alternately from hip pivots, arms swing opposite to the
## legs, the body bobs twice per stride and leans slightly forward while
## moving — a real step-by-step walk instead of gliding with stiff legs.
## The phase advances with the distance actually travelled (one step
## covers one stride of ground), so the feet plant and step instead of
## sliding. When the character stops, the phase settles to the nearest
## neutral pose and the swing fades out cleanly.
## Avatars built from imported .glb models have no pivots and are left
## alone (they keep their old behaviour).

## One step covers one stride of ground. STRIDE_LENGTH is matched to
## the v6 leg lengths (hip to foot: male 0.89 m, female 0.84 m) — a step
## is 2 * leg * sin(LEG_SWING), about 0.85 / 0.80 m, so 0.82 keeps the
## feet planted instead of sliding.
const STRIDE_LENGTH := 0.82
const LEG_SWING := 0.5
const ARM_SWING := 0.35
const BOB_HEIGHT := 0.035
const LEAN := 0.07
const FOOT_LIFT := 0.06

var _phase := 0.0
var _amount := 0.0
var _idle_time := 0.0

## Current walk phase (radians). Tests read this to prove the legs step.
func phase() -> float:
	return _phase

## Current swing blend (0 = standing still, 1 = full walk).
func amount() -> float:
	return _amount

## Advance the walk. Call every physics frame with the character's real
## horizontal speed; `moving` is true while it is actually travelling.
func step(avatar: Node3D, delta: float, planar_speed: float, moving: bool, crouching: bool) -> void:
	if avatar == null or not is_instance_valid(avatar):
		return
	if avatar.get_node_or_null("LegLeftPivot") == null:
		return
	var target := 1.0 if moving else 0.0
	_amount = move_toward(_amount, target, delta * 6.0)
	if moving:
		_phase += delta * (planar_speed / STRIDE_LENGTH) * PI
	else:
		var nearest: float = round(_phase / PI) * PI
		_phase = move_toward(_phase, nearest, delta * 8.0)
	var swing_scale := _amount * (0.6 if crouching else 1.0)
	var s := sin(_phase)
	_apply_leg(avatar, "LegLeftPivot", s * LEG_SWING * swing_scale, s)
	_apply_leg(avatar, "LegRightPivot", -s * LEG_SWING * swing_scale, -s)
	_apply_arm(avatar, "ArmLeftPivot", -s * ARM_SWING * swing_scale)
	_apply_arm(avatar, "ArmRightPivot", s * ARM_SWING * swing_scale)
	# Highest mid-stride (legs passing), lowest at foot strike.
	avatar.position.y = absf(cos(_phase)) * BOB_HEIGHT * _amount
	# Negative X rotation leans the top of the body forward (-Z).
	avatar.rotation.x = -LEAN * _amount

func _apply_leg(avatar: Node3D, pivot_name: String, swing: float, swing_sign: float) -> void:
	var pivot := avatar.get_node_or_null(pivot_name) as Node3D
	if pivot == null:
		return
	pivot.rotation.x = swing
	# The swinging leg lifts a little so the foot clears the floor.
	var base_y: float = pivot.get_meta("base_y", pivot.position.y)
	pivot.position.y = base_y + maxf(0.0, swing_sign) * FOOT_LIFT * _amount

func _apply_arm(avatar: Node3D, pivot_name: String, swing: float) -> void:
	var pivot := avatar.get_node_or_null(pivot_name) as Node3D
	if pivot == null:
		return
	pivot.rotation.x = swing

## Subtle idle breathing for a standing character (the entrance
## companion): slow bob and a tiny arm sway. No leg movement.
func idle(avatar: Node3D, delta: float) -> void:
	if avatar == null or not is_instance_valid(avatar):
		return
	_idle_time += delta
	var breathe := sin(_idle_time * 1.1)
	var base_y: float = avatar.get_meta("idle_base_y", avatar.position.y)
	avatar.position.y = base_y + breathe * 0.008
	for pivot_name in ["ArmLeftPivot", "ArmRightPivot"]:
		var pivot := avatar.get_node_or_null(pivot_name) as Node3D
		if pivot != null:
			pivot.rotation.x = breathe * 0.03
