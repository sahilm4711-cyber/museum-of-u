extends SceneTree
## Festival clothes test (matsuri wear for both characters).
## GLB path: the original Cloth_* meshes are hidden, GDScript-built
## happi / yukata pieces are attached to the skeleton bones, heights
## stay 1.78 / 1.68 m, clips and emotes are untouched.
## Fallback path: the GDScript-built characters wear the same festival
## outfit (same Festival* names and palette).
## Checks per gender (GLB avatar from CharacterModels.build_avatar):
##  (a) every original Cloth_* mesh is hidden;
##  (b) every expected Festival* piece exists and is visible;
##  (c) every Festival* mesh rides a BoneAttachment3D on the right
##      bone (happi/yukata -> spine_03, obi -> spine_01, hachimaki /
##      kanzashi -> head, sleeves -> upperarm_l/r, pants -> thigh/calf,
##      geta -> foot_l/r);
##  (d) height is 1.78 / 1.68 m within 0.02;
##  (e) no Festival piece is larger than 2 m in any dimension and no
##      piece sits further than 1 m from its bone;
##  (f) show_all_parts does not resurrect the hidden Cloth_* meshes;
##  (g) the walk / run / idle clips are still there (no re-keying) and
##      the avatar still routes to the GLB driver;
##  (h) the happi is indigo and the yukata is sakura pink.
## Fallback path (built directly via _build_male / _build_female):
##  (i) the same Festival* pieces exist, old outfit names (Shoe*,
##      Torso, Dress, Sash, Belt) are gone, pivots + HandAnchor are
##      intact, height is 1.78 / 1.68 m within 0.02.
## Run: godot --headless --path . -s res://tests/test_festival_clothes.gd

const CharacterModels = preload("res://scripts/player/character_models.gd")
const GlbCharacter = preload("res://scripts/player/glb_character.gd")

const MALE_PIECES := {
	"FestivalHappi": "spine_03",
	"FestivalHappiHem": "spine_03",
	"FestivalHappiWrap": "spine_03",
	"FestivalHappiCollarLeft": "spine_03",
	"FestivalHappiCollarRight": "spine_03",
	"FestivalHappiCrestLeft": "spine_03",
	"FestivalHappiCrestRight": "spine_03",
	"FestivalHappiCrestBack": "spine_03",
	"FestivalHappiSleeveLeft": "upperarm_l",
	"FestivalHappiSleeveRight": "upperarm_r",
	"FestivalHappiCuffLeft": "upperarm_l",
	"FestivalHappiCuffRight": "upperarm_r",
	"FestivalHachimaki": "head",
	"FestivalHachimakiKnot": "head",
	"FestivalHachimakiTailLeft": "head",
	"FestivalHachimakiTailRight": "head",
	"FestivalPantsThighLeft": "thigh_l",
	"FestivalPantsThighRight": "thigh_r",
	"FestivalPantsShinLeft": "calf_l",
	"FestivalPantsShinRight": "calf_r",
	"FestivalPantsKneeLeft": "calf_l",
	"FestivalPantsKneeRight": "calf_r",
	"FestivalPantsSeat": "spine_03",
	"FestivalGetaLeft": "foot_l",
	"FestivalGetaRight": "foot_r",
}
const FEMALE_PIECES := {
	"FestivalYukata": "spine_03",
	"FestivalYukataUnder": "spine_03",
	"FestivalYukataCollarLeft": "spine_03",
	"FestivalYukataCollarRight": "spine_03",
	"FestivalYukataFlowerFront": "spine_03",
	"FestivalYukataFlowerLeft": "spine_03",
	"FestivalYukataFlowerRight": "spine_03",
	"FestivalYukataFlowerBack": "spine_03",
	"FestivalObi": "spine_01",
	"FestivalObiTrimTop": "spine_01",
	"FestivalObiTrimBottom": "spine_01",
	"FestivalObiBowLeft": "spine_01",
	"FestivalObiBowRight": "spine_01",
	"FestivalObiKnot": "spine_01",
	"FestivalYukataSleeveLeft": "upperarm_l",
	"FestivalYukataSleeveRight": "upperarm_r",
	"FestivalYukataCuffLeft": "upperarm_l",
	"FestivalYukataCuffRight": "upperarm_r",
	"FestivalKanzashiPin": "head",
	"FestivalKanzashiPetal1": "head",
	"FestivalKanzashiPetal2": "head",
	"FestivalKanzashiPetal3": "head",
	"FestivalKanzashiPetal4": "head",
	"FestivalKanzashiPetal5": "head",
	"FestivalKanzashiCenter": "head",
	"FestivalGetaLeft": "foot_l",
	"FestivalGetaRight": "foot_r",
}
const MALE_CLOTH := ["Cloth_jacket", "Cloth_tshirt", "Cloth_jeans", "Cloth_shoes", "Cloth_briefs"]
const FEMALE_CLOTH := ["Cloth_dress", "Cloth_shoes", "Cloth_bra", "Cloth_panties"]
const FALLBACK_PIECES := {
	"male": ["FestivalHappi", "FestivalHappiHem", "FestivalHappiCollarLeft", "FestivalHappiCollarRight", "FestivalHappiSleeveLeft", "FestivalHappiSleeveRight", "FestivalHachimaki", "FestivalHachimakiKnot", "FestivalGetaLeft", "FestivalGetaRight"],
	"female": ["FestivalYukata", "FestivalYukataCollarLeft", "FestivalYukataCollarRight", "FestivalObi", "FestivalObiBowLeft", "FestivalObiBowRight", "FestivalYukataSleeveLeft", "FestivalYukataSleeveRight", "FestivalKanzashiPin", "FestivalKanzashiCenter", "FestivalGetaLeft", "FestivalGetaRight"],
}
const FALLBACK_GONE := ["ShoeLeft", "ShoeRight", "Torso", "Dress", "Sash", "Belt", "ShirtFront", "HairClip"]

var failures: Array[String] = []
var passes := 0
var frame := 0

func _initialize() -> void:
	pass

func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("PASS " + label)
	else:
		print("FAIL " + label)
		failures.append(label)

func _world_aabb(node: Node3D) -> AABB:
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

func _attached_bone(mesh_node: Node) -> String:
	var n := mesh_node.get_parent()
	while n != null:
		if n is BoneAttachment3D:
			return (n as BoneAttachment3D).bone_name
		n = n.get_parent()
	return ""

func _albedo(mi: MeshInstance3D) -> Color:
	if mi.material_override is StandardMaterial3D:
		return (mi.material_override as StandardMaterial3D).albedo_color
	return Color(-1, -1, -1)

func _check_glb(gender: String) -> void:
	var avatar := CharacterModels.build_avatar(gender)
	if avatar == null:
		check(false, "%s: build_avatar returned an avatar" % gender)
		return
	root.add_child(avatar)
	var want_height := 1.78 if gender == "male" else 1.68
	var pieces: Dictionary = MALE_PIECES if gender == "male" else FEMALE_PIECES
	var cloth: Array = MALE_CLOTH if gender == "male" else FEMALE_CLOTH
	check(GlbCharacter.is_glb_avatar(avatar), "%s: avatar routes to the GLB driver" % gender)
	# (a) original garments hidden.
	for c in cloth:
		var m := avatar.find_child(c, true, false) as MeshInstance3D
		check(m != null and not m.visible, "%s: original %s is hidden" % [gender, c])
	# (b) + (c) festival pieces present, visible, on the right bone.
	var skel := avatar.find_child("Skeleton3D", true, false) as Skeleton3D
	check(skel != null, "%s: skeleton exists" % gender)
	for piece in pieces:
		var want_bone: String = pieces[piece]
		var m := avatar.find_child(piece, true, false) as MeshInstance3D
		check(m != null, "%s: %s exists" % [gender, piece])
		if m == null:
			continue
		check(m.visible, "%s: %s is visible" % [gender, piece])
		check(_attached_bone(m) == want_bone, "%s: %s rides bone %s (found '%s')" % [gender, piece, want_bone, _attached_bone(m)])
		# (e) size + distance bounds.
		var wa := m.get_global_transform() * m.get_aabb()
		var max_dim := maxf(maxf(wa.size.x, wa.size.y), wa.size.z)
		check(max_dim <= 2.0, "%s: %s max dimension <= 2 m (%.2f)" % [gender, piece, max_dim])
		if skel != null:
			var bi := skel.find_bone(want_bone)
			if bi >= 0:
				var bone_pos: Vector3 = skel.global_transform * skel.get_bone_global_pose(bi).origin
				var d := wa.get_center().distance_to(bone_pos)
				check(d <= 1.0, "%s: %s within 1 m of bone %s (%.2f)" % [gender, piece, want_bone, d])
				# Snug check (tighter than the required 1 m): every
				# piece is authored on its own bone, so a left/right
				# swap or a wrong offset base shows up here first.
				# Horizontal distance only: robe hems and skirt
				# blossoms legitimately hang 0.3-0.4 m BELOW their
				# chest bone, but nothing should sit sideways of it.
				var dh := Vector2(wa.get_center().x - bone_pos.x, wa.get_center().z - bone_pos.z).length()
				check(dh <= 0.3, "%s: %s snug on bone %s (horizontal %.2f)" % [gender, piece, want_bone, dh])
	# (d) height unchanged.
	var height := _world_aabb(avatar).size.y
	check(absf(height - want_height) <= 0.02, "%s: height %.2f m (want %.2f +- 0.02)" % [gender, height, want_height])
	# (f) show_all_parts keeps the original garments hidden.
	CharacterModels.show_all_parts(avatar)
	for c in cloth:
		var m := avatar.find_child(c, true, false) as MeshInstance3D
		check(m != null and not m.visible, "%s: %s stays hidden after show_all_parts" % [gender, c])
	var fest := avatar.find_child("FestivalHappi" if gender == "male" else "FestivalYukata", true, false) as MeshInstance3D
	check(fest != null and fest.visible, "%s: festival robe stays visible after show_all_parts" % gender)
	# (g) clips untouched.
	var ap := avatar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	check(ap != null and ap.has_animation("idle") and ap.has_animation("walk") and ap.has_animation("run"), "%s: idle/walk/run clips still present" % gender)
	# (h) palette: happi indigo, yukata sakura pink.
	var robe := avatar.find_child("FestivalHappi" if gender == "male" else "FestivalYukata", true, false) as MeshInstance3D
	if robe != null:
		var alb := _albedo(robe)
		if gender == "male":
			check(alb.r < 0.2 and alb.g < 0.25 and alb.b > 0.25, "%s: happi is indigo (albedo %s)" % [gender, str(alb)])
		else:
			check(alb.r > 0.9 and alb.g > 0.5 and alb.g < 0.75 and alb.b > 0.6, "%s: yukata is sakura pink (albedo %s)" % [gender, str(alb)])
	avatar.queue_free()

func _check_fallback(gender: String) -> void:
	var avatar := Node3D.new()
	avatar.name = "Avatar"
	if gender == "female":
		CharacterModels._build_female(avatar)
	else:
		CharacterModels._build_male(avatar)
	root.add_child(avatar)
	var want_height := 1.78 if gender == "male" else 1.68
	for piece in FALLBACK_PIECES[gender]:
		var m := avatar.find_child(piece, true, false) as MeshInstance3D
		check(m != null and m.visible, "%s fallback: %s exists and is visible" % [gender, piece])
	for gone in FALLBACK_GONE:
		check(avatar.find_child(gone, true, false) == null, "%s fallback: old %s is gone" % [gender, gone])
	check(avatar.find_child("LegLeftPivot", true, false) != null, "%s fallback: LegLeftPivot intact" % gender)
	check(avatar.find_child("ArmRightPivot", true, false) != null, "%s fallback: ArmRightPivot intact" % gender)
	check(avatar.find_child("HandAnchor", true, false) != null, "%s fallback: HandAnchor intact" % gender)
	var height := _world_aabb(avatar).size.y
	check(absf(height - want_height) <= 0.02, "%s fallback: height %.2f m (want %.2f +- 0.02)" % [gender, height, want_height])
	avatar.queue_free()

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		_check_glb("male")
		_check_glb("female")
		_check_fallback("male")
		_check_fallback("female")
		if failures.is_empty():
			print("TEST_FESTIVAL_RESULT: ALL PASS (%d checks)" % passes)
		else:
			print("TEST_FESTIVAL_RESULT: %d FAILURES (%d passed): %s" % [failures.size(), passes, ", ".join(failures)])
			quit(1)
			return true
		print("TEST_FESTIVAL_DONE")
		quit(0)
		return true
	return false
