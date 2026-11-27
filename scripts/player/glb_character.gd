extends RefCounted
## GLB character driver (CharacterCreator / MakeHuman rigs).
##
## The GDScript-built characters animate pivots (walk_cycle.gd for the
## legs/arms, emotes.gd for the poses). A GLB character has a Skeleton3D
## with an AnimationPlayer instead, so this driver owns its animation:
## the model's own idle / walk / run / jump / land clips for movement,
## plus procedural bone-pose emotes (G wave, X sit, R photo pose,
## I inspect) built as global-space delta rotations. The driver does
## nothing for built (pivot) characters — player.gd only calls it for
## avatars where is_glb_avatar() is true.
##
## Clip speeds (measured from the CharacterCreator clips): the clips are
## in place (no root motion — the Root bone only bobs a few millimetres),
## so playback is scaled to the ground speed and the feet plant instead
## of sliding: walk 1.3032 m/s, run 2.9141 m/s.
##   walk speed_scale = planar_speed / 1.3032
##   run  speed_scale = planar_speed / 2.9141
##
## Emote poses are global-space deltas, because the rig's local bone
## frames are heavily rotated (thigh rest euler is about
## (-0.28, -2.66, 2.88)) and guessing local axes does not work. At
## emote start the current pose is captured (local + global rotation per
## bone) and the AnimationPlayer is stopped — verified: stop(false)
## leaves the bone poses alone, and play() resumes writing them. The
## target local rotation for each emote bone is computed top-down
## (parent before child) as
##   target_local = parent_target_global^-1 * (delta * parent_target_global * captured_local)
## so a child compensates for its parent's motion (the calves stay
## pointing down while the thighs fold forward when sitting). On finish
## (or cancel) every touched bone is restored to its captured pose and
## the player resumes, so the clips take over cleanly.
## First-person head hiding: player.gd sets the "fpp_head_hidden" meta
## on the avatar (via CharacterModels.hide_first_person_parts); the
## driver scales the head bone to ~0 every frame while it is set, so the
## Body mesh's head — which cannot be hidden by name — collapses to the
## neck. The face and hair meshes are hidden by name as well.
##
## Keys (wired in player.gd, same as the pivot emotes):
##   G — wave (right arm up, ~2 s, standing still)
##   X — sit / stand toggle (legs fold, body lowers, stays until X or move)
##   R — photo pose (both arms up like holding a camera, ~1.5 s)
##   I — inspect artwork (only near a wall frame: turn, lean in, ~3 s)
## Movement cancels an active emote; crouching cancels sitting.

const WALK_CLIP_SPEED := 1.3032
const RUN_CLIP_SPEED := 2.9141

const WAVE_DURATION := 2.0
const PHOTO_DURATION := 1.5
const INSPECT_DURATION := 3.0
const BLEND_IN := 0.25
const BLEND_OUT := 0.25
const SIT_BLEND := 0.4
const SIT_DROP := 0.42
const SIT_LEAN := 0.08
const PHOTO_LEAN := 0.05
const INSPECT_LEAN := 0.18
const INSPECT_DROP := 0.05
const WAVE_WAG := 0.4
const WAVE_WAG_SPEED := 9.0
const HEAD_HIDDEN_SCALE := 0.001

# Emote bone lists, parent-first order: [bone name, global-space delta euler].
# The deltas are rotations in skeleton space (character faces +Z, up is +Y):
#   RotX(-x) swings a hanging limb forward and up; RotX(+x) the other way.
# The wave's wag is applied to the lowerarm, not the hand: rotating the
# hand bone alone does not move the hand's position (its origin is the
# wrist), while the lowerarm carries the hand side to side.
const WAVE_BONES := [
	["upperarm_r", Vector3(-2.0, 0.0, -0.4)],
	["lowerarm_r", Vector3(-0.7, 0.0, 0.0)],
]
const SIT_BONES := [
	["thigh_l", Vector3(-1.45, 0.0, 0.0)],
	["thigh_r", Vector3(-1.45, 0.0, 0.0)],
	["calf_l", Vector3(1.45, 0.0, 0.0)],
	["calf_r", Vector3(1.45, 0.0, 0.0)],
	["spine_03", Vector3(0.1, 0.0, 0.0)],
]
const PHOTO_BONES := [
	["upperarm_l", Vector3(-1.75, 0.0, 0.3)],
	["upperarm_r", Vector3(-1.75, 0.0, -0.3)],
	["lowerarm_l", Vector3(-0.5, 0.0, 0.0)],
	["lowerarm_r", Vector3(-0.5, 0.0, 0.0)],
]
const INSPECT_BONES := [
	["spine_03", Vector3(0.18, 0.0, 0.0)],
	["upperarm_l", Vector3(-0.1, 0.0, 0.0)],
	["upperarm_r", Vector3(-0.1, 0.0, 0.0)],
]

enum Kind { NONE, WAVE, SIT, PHOTO, INSPECT }

var _avatar: Node3D = null
var _skel: Skeleton3D = null
var _player: AnimationPlayer = null
var _hand_anchor: Node3D = null
var _hand_idx := -1
var _head_idx := -1
var _was_on_floor := true

var _kind: int = Kind.NONE
var _timer := 0.0
var _elapsed := 0.0
var _weight := 0.0
var _ending := false
var _face_yaw := 0.0
var _inspect_finished := false
var _pose_captured := false
var _emote_bones: Array = []
var _wag_bone := -1
var _captured: Dictionary = {}
var _targets: Dictionary = {}

## True when the avatar is a GLB character this driver can animate:
## a Skeleton3D with an AnimationPlayer (the built characters have
## neither — they use pivots).
static func is_glb_avatar(avatar: Node) -> bool:
	if avatar == null or not is_instance_valid(avatar):
		return false
	return avatar.find_child("Skeleton3D", true, false) != null and avatar.find_child("AnimationPlayer", true, false) != null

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
	_pose_captured = false
	_emote_bones = WAVE_BONES
	_wag_bone = -1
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
	_pose_captured = false
	_emote_bones = SIT_BONES
	_wag_bone = -1
	return true

## Raise both arms like holding a camera, ~1.5 s.
func request_photo() -> bool:
	if _kind != Kind.NONE:
		return false
	_kind = Kind.PHOTO
	_timer = PHOTO_DURATION
	_elapsed = 0.0
	_ending = false
	_pose_captured = false
	_emote_bones = PHOTO_BONES
	_wag_bone = -1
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
	_pose_captured = false
	_emote_bones = INSPECT_BONES
	_wag_bone = -1
	return true

## Blend the active emote out (movement, crouch-while-sitting, character
## switch, painting view, video panel). The pose is gone within a
## quarter of a second.
func cancel() -> void:
	if _kind != Kind.NONE:
		_ending = true

## Advance the animation for one physics frame. Call after the walk
## cycle, with the same movement state player.gd already computed.
## Does nothing for non-GLB avatars.
func step(avatar: Node3D, delta: float, planar_speed: float, moving: bool, crouching: bool, sprinting: bool, on_floor: bool) -> void:
	if not _resolve(avatar):
		return
	_apply_head_hide()
	_update_hand_anchor()
	if _kind != Kind.NONE:
		if _advance_emote(delta, moving, crouching):
			return
		# Emote just ended: fall through and resume the clips below.
	_select_clip(planar_speed, moving, sprinting, on_floor)

func _resolve(avatar: Node3D) -> bool:
	if avatar == _avatar and _skel != null and is_instance_valid(_skel) and _player != null and is_instance_valid(_player):
		return true
	_avatar = avatar
	_skel = null
	_player = null
	_hand_anchor = null
	_hand_idx = -1
	_head_idx = -1
	_kind = Kind.NONE
	_weight = 0.0
	_ending = false
	_pose_captured = false
	_captured.clear()
	_targets.clear()
	_was_on_floor = true
	if avatar == null or not is_instance_valid(avatar):
		return false
	_skel = avatar.find_child("Skeleton3D", true, false) as Skeleton3D
	_player = avatar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _skel == null or _player == null:
		return false
	_head_idx = _skel.find_bone("head")
	_hand_idx = _skel.find_bone("hand_r")
	_hand_anchor = avatar.find_child("HandAnchor", true, false) as Node3D
	return true

## Keep the HandAnchor on the right hand, aligned with the skeleton:
## its -Y points down and its -Z points forward, so a frame placed at
## (0, -0.22, 0) hangs straight below the hand. Runs every physics
## frame, so the anchor follows the hand through walks and emotes.
func _update_hand_anchor() -> void:
	if _hand_anchor == null or _skel == null or _hand_idx < 0:
		return
	var hand_pos: Vector3 = _skel.global_transform * _skel.get_bone_global_pose(_hand_idx).origin
	_hand_anchor.global_transform = Transform3D(_skel.global_transform.basis.orthonormalized(), hand_pos)

## Collapse the head bone while the avatar is in first-person (or the
## painting view), so the Body mesh's head does not swallow the camera.
## The clips carry no scale tracks, so the scale persists between frames.
func _apply_head_hide() -> void:
	if _head_idx < 0:
		return
	var target := HEAD_HIDDEN_SCALE if _avatar.has_meta("fpp_head_hidden") else 1.0
	var cur: Vector3 = _skel.get_bone_pose_scale(_head_idx)
	if absf(cur.x - target) > 0.001:
		_skel.set_bone_pose_scale(_head_idx, Vector3.ONE * target)

func _select_clip(planar_speed: float, moving: bool, sprinting: bool, on_floor: bool) -> void:
	if _player == null:
		return
	# Let the landing clip play out before switching to idle / walk.
	if _player.current_animation == "land" and _player.is_playing():
		_player.speed_scale = 1.0
		_was_on_floor = on_floor
		return
	var want := "idle"
	var rate := 1.0
	if not on_floor:
		want = "jump"
	elif moving:
		if sprinting and _player.has_animation("run"):
			want = "run"
			rate = planar_speed / RUN_CLIP_SPEED
		elif _player.has_animation("walk"):
			want = "walk"
			rate = planar_speed / WALK_CLIP_SPEED
	elif not _player.has_animation("idle"):
		want = ""
	# Play the landing clip once when we touch down again.
	if on_floor and not _was_on_floor and _player.has_animation("land"):
		want = "land"
		rate = 1.0
	_was_on_floor = on_floor
	if want == "":
		return
	if _player.current_animation != want:
		_player.play(want, 0.15)
	_player.speed_scale = rate

## Advance the active emote. Returns true while it is still playing.
func _advance_emote(delta: float, moving: bool, crouching: bool) -> bool:
	if not _pose_captured:
		_begin_emote()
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
		_restore_pose()
		_kind = Kind.NONE
		_ending = false
		_pose_captured = false
		return false
	_apply_emote(_weight, delta)
	return true

## Freeze the clips and capture the current pose, then compute the
## emote's target local rotations top-down.
func _begin_emote() -> void:
	_pose_captured = true
	_captured.clear()
	_targets.clear()
	_player.stop(false)
	var bone_count := _skel.get_bone_count()
	for i in bone_count:
		_captured[i] = {
			"local_rot": _skel.get_bone_pose_rotation(i),
			"local_pos": _skel.get_bone_pose_position(i),
			"local_scale": _skel.get_bone_pose_scale(i),
			"global_rot": _skel.get_bone_global_pose(i).basis,
		}
	var parent_target_global: Dictionary = {}
	for entry in _emote_bones:
		var bname: String = entry[0]
		var bi := _skel.find_bone(bname)
		if bi < 0:
			continue
		if bname == "lowerarm_r" and _kind == Kind.WAVE:
			_wag_bone = bi
		var delta_euler: Vector3 = entry[1]
		var delta := Basis.from_euler(delta_euler)
		var parent_idx := _skel.get_bone_parent(bi)
		var parent_global: Basis
		if parent_target_global.has(parent_idx):
			parent_global = parent_target_global[parent_idx]
		elif _captured.has(parent_idx):
			parent_global = _captured[parent_idx]["global_rot"]
		else:
			parent_global = Basis.IDENTITY
		var local_rot: Quaternion = _captured[bi]["local_rot"]
		var child_global_if_parent_moved: Basis = parent_global * Basis(local_rot)
		var target_global: Basis = delta * child_global_if_parent_moved
		var target_local: Quaternion = (parent_global.inverse() * target_global).get_rotation_quaternion()
		_targets[bi] = target_local
		parent_target_global[bi] = target_global

func _apply_emote(w: float, delta: float) -> void:
	for bi in _targets:
		var base: Quaternion = _captured[bi]["local_rot"]
		var target_rot: Quaternion = _targets[bi]
		var rot: Quaternion = base.slerp(target_rot, w)
		if bi == _wag_bone:
			var wag := Quaternion(Vector3(0, 0, 1), sin(_elapsed * WAVE_WAG_SPEED) * WAVE_WAG * w)
			rot = wag * rot
		_skel.set_bone_pose_rotation(bi, rot)
	match _kind:
		Kind.SIT:
			_avatar.position.y = lerpf(_avatar.position.y, -SIT_DROP, w)
			_avatar.rotation.x = lerpf(_avatar.rotation.x, SIT_LEAN, w)
		Kind.PHOTO:
			_avatar.rotation.x = lerpf(_avatar.rotation.x, PHOTO_LEAN, w)
		Kind.INSPECT:
			_avatar.rotation.y = lerp_angle(_avatar.rotation.y, _face_yaw, minf(delta * 6.0, 1.0) * w)
			_avatar.rotation.x = lerpf(_avatar.rotation.x, INSPECT_LEAN, w)
			_avatar.position.y = lerpf(_avatar.position.y, -INSPECT_DROP, w)

## Put every touched bone back to its captured pose and let the clips
## take over again. The avatar's turn (inspect) is the new facing and
## stays; the sit/photo lean and drop are reset.
func _restore_pose() -> void:
	for i in _captured:
		_skel.set_bone_pose_rotation(i, _captured[i]["local_rot"])
		_skel.set_bone_pose_position(i, _captured[i]["local_pos"])
		_skel.set_bone_pose_scale(i, _captured[i]["local_scale"])
	_avatar.position.y = 0.0
	_avatar.rotation.x = 0.0
	_captured.clear()
	_targets.clear()
