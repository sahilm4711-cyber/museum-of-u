extends RefCounted
## Procedural character emotes (wave / sit / photo pose / inspect art).
##
## Poses are built from the same pivots the walk cycle uses (legs on hip
## pivots, arms on shoulder pivots), blended in and out over a few frames.
## The emote step runs AFTER the walk cycle each physics frame, so the
## walk cycle still owns the limbs while moving: any movement cancels an
## active emote and hands the limbs back to the walk cycle. Crouching
## cancels sitting. Nothing here touches the K take-frame flow, the
## camera, or the teleport map. No new binary assets.
##
## Keys (wired in player.gd, all previously free):
##   G — wave (right arm up, ~2 s, standing still)
##   X — sit / stand toggle (legs fold, body lowers, stays until X or move)
##   R — photo pose (both arms up like holding a camera, ~1.5 s)
##   I — inspect artwork (only near a wall frame: turn, lean in, ~3 s)
## Avatars built from imported .glb models have no pivots and are left
## alone (requests simply do nothing visible, as with the walk cycle).

const WAVE_DURATION := 2.0
const PHOTO_DURATION := 1.5
const INSPECT_DURATION := 3.0
const BLEND_IN := 0.25
const BLEND_OUT := 0.25
const SIT_BLEND := 0.4

# Pose targets (radians / metres).
const WAVE_ARM_X := 2.4
const WAVE_WAG := 0.4
const WAVE_WAG_SPEED := 9.0
const SIT_LEG_X := 1.35
const SIT_ARM_X := 0.35
const SIT_DROP := 0.42
const SIT_LEAN := 0.08
const PHOTO_ARM_X := 1.75
const PHOTO_LEAN := 0.05
## Garment fix (2026-11-28): NEGATIVE — the avatar faces -Z in
## world space, so a positive rotation.x pitched the chest BACKWARD
## (same sign bug as the GLB driver's INSPECT_LEAN, probe-verified
## there). -0.18 leans the whole avatar TOWARD the painting.
const INSPECT_LEAN := -0.18
const INSPECT_DROP := 0.05
const INSPECT_ARM_X := 0.1

enum Kind { NONE, WAVE, SIT, PHOTO, INSPECT }

var _kind: int = Kind.NONE
var _timer := 0.0
var _elapsed := 0.0
var _weight := 0.0
var _ending := false
var _face_yaw := 0.0
var _inspect_finished := false
var _arm_r_base_z := 0.0
var _arm_l_base_z := 0.0
var _bases_ready := false

## Current emote: "wave", "sit", "photo", "inspect", or "".
func current() -> String:
	match _kind:
		Kind.WAVE:
			return "wave"
		Kind.SIT:
			return "sit"
		Kind.PHOTO:
			return "photo"
		Kind.INSPECT:
			return "inspect"
	return ""

func is_active() -> bool:
	return _kind != Kind.NONE

func is_sitting() -> bool:
	return _kind == Kind.SIT

## True once after an inspect finishes (player syncs its facing yaw).
## Reading it clears it.
func inspect_finished() -> bool:
	var done := _inspect_finished
	_inspect_finished = false
	return done

## Wave the right arm for ~2 s. Only when nothing else is playing.
func request_wave() -> bool:
	if _kind != Kind.NONE:
		return false
	_kind = Kind.WAVE
	_timer = WAVE_DURATION
	_elapsed = 0.0
	_ending = false
	_bases_ready = false
	return true

## Sit down, or stand back up if already sitting. Returns true when the
## character is now sitting.
func toggle_sit() -> bool:
	if _kind == Kind.SIT:
		_ending = true
		return false
	if _kind != Kind.NONE:
		return false
	_kind = Kind.SIT
	_timer = -1.0
	_elapsed = 0.0
	_ending = false
	_bases_ready = false
	return true

## Raise both arms like holding a camera, ~1.5 s.
func request_photo() -> bool:
	if _kind != Kind.NONE:
		return false
	_kind = Kind.PHOTO
	_timer = PHOTO_DURATION
	_elapsed = 0.0
	_ending = false
	_bases_ready = false
	return true

## Turn to face a wall frame (yaw) and lean in, ~3 s.
func request_inspect(face_yaw: float) -> bool:
	if _kind != Kind.NONE:
		return false
	_kind = Kind.INSPECT
	_timer = INSPECT_DURATION
	_elapsed = 0.0
	_face_yaw = face_yaw
	_ending = false
	_bases_ready = false
	return true

## Blend the active emote out (movement, crouch-while-sitting, character
## switch). The pose is gone within a quarter of a second.
func cancel() -> void:
	if _kind != Kind.NONE:
		_ending = true

## Advance the emote and apply its pose. Call every physics frame AFTER
## the walk cycle, with the same `moving` the walk cycle uses.
func step(avatar: Node3D, delta: float, moving: bool, crouching: bool) -> void:
	if _kind == Kind.NONE:
		return
	if moving or (crouching and _kind == Kind.SIT):
		_ending = true
	if _kind != Kind.SIT:
		_timer -= delta
		if _timer <= 0.0:
			_ending = true
	_elapsed += delta
	var rate := 1.0 / (SIT_BLEND if _kind == Kind.SIT else BLEND_IN) if not _ending else 1.0 / BLEND_OUT
	var target := 0.0 if _ending else 1.0
	_weight = move_toward(_weight, target, delta * rate)
	if _weight <= 0.0 and _ending:
		if _kind == Kind.INSPECT:
			_inspect_finished = true
		_kind = Kind.NONE
		_ending = false
		_bases_ready = false
		return
	if avatar == null or not is_instance_valid(avatar):
		return
	if not _bases_ready:
		var arm_r := avatar.get_node_or_null("ArmRightPivot") as Node3D
		var arm_l := avatar.get_node_or_null("ArmLeftPivot") as Node3D
		_arm_r_base_z = arm_r.rotation.z if arm_r != null else 0.0
		_arm_l_base_z = arm_l.rotation.z if arm_l != null else 0.0
		_bases_ready = true
	var w := _weight
	match _kind:
		Kind.WAVE:
			_apply_wave(avatar, w)
		Kind.SIT:
			_apply_sit(avatar, w)
		Kind.PHOTO:
			_apply_photo(avatar, w)
		Kind.INSPECT:
			_apply_inspect(avatar, w, delta)

func _pivot(avatar: Node3D, pivot_name: String) -> Node3D:
	return avatar.get_node_or_null(pivot_name) as Node3D

func _apply_wave(avatar: Node3D, w: float) -> void:
	var arm_r := _pivot(avatar, "ArmRightPivot")
	if arm_r == null:
		return
	arm_r.rotation.x = lerpf(arm_r.rotation.x, WAVE_ARM_X, w)
	arm_r.rotation.z = _arm_r_base_z + sin(_elapsed * WAVE_WAG_SPEED) * WAVE_WAG * w

func _apply_sit(avatar: Node3D, w: float) -> void:
	for pivot_name in ["LegLeftPivot", "LegRightPivot"]:
		var leg := _pivot(avatar, pivot_name)
		if leg != null:
			leg.rotation.x = lerpf(leg.rotation.x, SIT_LEG_X, w)
	for pivot_name in ["ArmLeftPivot", "ArmRightPivot"]:
		var arm := _pivot(avatar, pivot_name)
		if arm != null:
			arm.rotation.x = lerpf(arm.rotation.x, SIT_ARM_X, w)
	avatar.position.y = lerpf(avatar.position.y, -SIT_DROP, w)
	avatar.rotation.x = lerpf(avatar.rotation.x, SIT_LEAN, w)

func _apply_photo(avatar: Node3D, w: float) -> void:
	for pivot_name in ["ArmLeftPivot", "ArmRightPivot"]:
		var arm := _pivot(avatar, pivot_name)
		if arm != null:
			arm.rotation.x = lerpf(arm.rotation.x, PHOTO_ARM_X, w)
			arm.rotation.z = lerpf(arm.rotation.z, 0.0, w)
	avatar.rotation.x = lerpf(avatar.rotation.x, PHOTO_LEAN, w)

func _apply_inspect(avatar: Node3D, w: float, delta: float) -> void:
	avatar.rotation.y = lerp_angle(avatar.rotation.y, _face_yaw, minf(delta * 6.0, 1.0) * w)
	avatar.rotation.x = lerpf(avatar.rotation.x, INSPECT_LEAN, w)
	avatar.position.y = lerpf(avatar.position.y, -INSPECT_DROP, w)
	for pivot_name in ["ArmLeftPivot", "ArmRightPivot"]:
		var arm := _pivot(avatar, pivot_name)
		if arm != null:
			arm.rotation.x = lerpf(arm.rotation.x, INSPECT_ARM_X, w)
