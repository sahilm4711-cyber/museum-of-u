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
##  (j) FIT (2026-11-28 rebuild): the garments taper with the body
##      (chest > waist < flared hem; obi narrower than bust and hips),
##      sleeves are tapered cylinders with a wide cuff (female open),
##      the collar has a ring wrapping the neck, and the obi bow is
##      three-dimensional with hanging tails.
##  (k) DEPTH + CUFF (2026-11-28 second pass): the waist tapers in
##      DEPTH too (waist depth < 0.8x chest depth), the cuff opening
##      is narrow (r <= 0.09, was 0.14), and the female yukata cuff
##      + lower sleeve ride the lowerarm bone (split sleeve).
## Fallback path (built directly via _build_male / _build_female):
##  (i) the same Festival* pieces exist, old outfit names (Shoe*,
##      Torso, Dress, Sash, Belt) are gone, pivots + HandAnchor are
##      intact, height is 1.78 / 1.68 m within 0.02.
## Run: godot --headless --path . -s res://tests/test_festival_clothes.gd

const CharacterModels = preload("res://scripts/player/character_models.gd")
const GlbCharacter = preload("res://scripts/player/glb_character.gd")

const MALE_PIECES := {
	"FestivalHappi": "spine_03",
	"FestivalHappiMid": "spine_03",
	"FestivalHappiWaist": "spine_03",
	"FestivalHappiSkirt": "spine_03",
	"FestivalHappiHem": "spine_03",
	"FestivalHappiWrap": "spine_03",
	"FestivalHappiCollarRing": "spine_03",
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
	"FestivalGetaLeftToothFront": "foot_l",
	"FestivalGetaLeftToothBack": "foot_l",
	"FestivalGetaRightToothFront": "foot_r",
	"FestivalGetaRightToothBack": "foot_r",
}
const FEMALE_PIECES := {
	"FestivalYukata": "spine_03",
	"FestivalYukataMid": "spine_03",
	"FestivalYukataWaist": "spine_03",
	"FestivalYukataSkirt": "spine_03",
	"FestivalYukataHem": "spine_03",
	"FestivalYukataUnder": "spine_03",
	"FestivalYukataCollarRing": "spine_03",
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
	"FestivalObiBowTailLeft": "spine_01",
	"FestivalObiBowTailRight": "spine_01",
	"FestivalYukataSleeveLeft": "upperarm_l",
	"FestivalYukataSleeveRight": "upperarm_r",
	"FestivalYukataSleeveLowLeft": "lowerarm_l",
	"FestivalYukataSleeveLowRight": "lowerarm_r",
	"FestivalYukataCuffLeft": "lowerarm_l",
	"FestivalYukataCuffRight": "lowerarm_r",
	"FestivalKanzashiPin": "head",
	"FestivalKanzashiPetal1": "head",
	"FestivalKanzashiPetal2": "head",
	"FestivalKanzashiPetal3": "head",
	"FestivalKanzashiPetal4": "head",
	"FestivalKanzashiPetal5": "head",
	"FestivalKanzashiCenter": "head",
	"FestivalGetaLeft": "foot_l",
	"FestivalGetaRight": "foot_r",
	"FestivalGetaLeftToothFront": "foot_l",
	"FestivalGetaLeftToothBack": "foot_l",
	"FestivalGetaRightToothFront": "foot_r",
	"FestivalGetaRightToothBack": "foot_r",
}
const MALE_CLOTH := ["Cloth_jacket", "Cloth_tshirt", "Cloth_jeans", "Cloth_shoes", "Cloth_briefs"]
const FEMALE_CLOTH := ["Cloth_dress", "Cloth_shoes", "Cloth_bra", "Cloth_panties"]
const FALLBACK_PIECES := {
	"male": ["FestivalHappi", "FestivalHappiMid", "FestivalHappiWaist", "FestivalHappiSkirt", "FestivalHappiHem", "FestivalHappiCollarRing", "FestivalHappiCollarLeft", "FestivalHappiCollarRight", "FestivalHappiSleeveLeft", "FestivalHappiSleeveRight", "FestivalHachimaki", "FestivalHachimakiKnot", "FestivalGetaLeft", "FestivalGetaRight", "FestivalGetaLeftToothFront", "FestivalGetaRightToothFront"],
	"female": ["FestivalYukata", "FestivalYukataMid", "FestivalYukataWaist", "FestivalYukataSkirt", "FestivalYukataHem", "FestivalYukataCollarRing", "FestivalYukataCollarLeft", "FestivalYukataCollarRight", "FestivalObi", "FestivalObiBowLeft", "FestivalObiBowRight", "FestivalObiBowTailLeft", "FestivalObiBowTailRight", "FestivalYukataSleeveLeft", "FestivalYukataSleeveRight", "FestivalKanzashiPin", "FestivalKanzashiCenter", "FestivalGetaLeft", "FestivalGetaRight", "FestivalGetaLeftToothFront", "FestivalGetaRightToothFront"],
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

func _cyl_radii(mi: MeshInstance3D) -> Array:
	if mi == null or not (mi.mesh is CylinderMesh):
		return []
	var c := mi.mesh as CylinderMesh
	return [c.top_radius, c.bottom_radius]

## (j) Fit checks (2026-11-28 rebuild — "made more accurately for
## body"): the garments must TAPER with the body, not read as boxes.
## Male happi: chest tapers shoulders->waist, waist narrower than
## shoulders, skirt flares to the hem, sleeves are tapered cylinders
## (wide cuff), collar ring wraps the neck. Female yukata: bodice
## tapers, skirt flares, obi CINCHES (narrower than bust and hips),
## sleeves are tapered cylinders with an open cuff, bow loops are
## three-dimensional (not flat bands).
func _check_fit_glb(gender: String, avatar: Node3D) -> void:
	var robe_name := "FestivalHappi" if gender == "male" else "FestivalYukata"
	var robe := avatar.find_child(robe_name, true, false) as MeshInstance3D
	var radii := _cyl_radii(robe)
	check(not radii.is_empty(), "%s fit: %s is a tapered cylinder" % [gender, robe_name])
	if not radii.is_empty():
		check(float(radii[0]) > float(radii[1]), "%s fit: %s tapers shoulders->waist (top %.3f > bottom %.3f)" % [gender, robe_name, float(radii[0]), float(radii[1])])
	if gender == "male":
		var waist := avatar.find_child("FestivalHappiWaist", true, false) as MeshInstance3D
		var wr := _cyl_radii(waist)
		if not wr.is_empty() and not radii.is_empty():
			check(float(wr[1]) < float(radii[0]), "%s fit: waist narrower than shoulders (waist bottom %.3f < chest top %.3f)" % [gender, float(wr[1]), float(radii[0])])
		var skirt := avatar.find_child("FestivalHappiSkirt", true, false) as MeshInstance3D
		var sr := _cyl_radii(skirt)
		if not sr.is_empty():
			check(float(sr[1]) > float(sr[0]), "%s fit: happi skirt flares to the hem (bottom %.3f > top %.3f)" % [gender, float(sr[1]), float(sr[0])])
		var sleeve := avatar.find_child("FestivalHappiSleeveLeft", true, false) as MeshInstance3D
		check(sleeve != null and sleeve.mesh is CylinderMesh, "%s fit: happi sleeve is a cylinder, not a flat panel" % gender)
		var svr := _cyl_radii(sleeve)
		if not svr.is_empty():
			check(float(svr[1]) > float(svr[0]), "%s fit: happi sleeve tapers to a wide cuff (bottom %.3f > top %.3f)" % [gender, float(svr[1]), float(svr[0])])
		var ring := avatar.find_child("FestivalHappiCollarRing", true, false) as MeshInstance3D
		check(ring != null and ring.mesh is TorusMesh, "%s fit: collar ring exists (wraps the neck)" % gender)
		if ring != null and ring.mesh is TorusMesh:
			check((ring.mesh as TorusMesh).outer_radius * 2.0 < 0.45, "%s fit: collar ring narrower than shoulders (dia %.3f < 0.45)" % [gender, (ring.mesh as TorusMesh).outer_radius * 2.0])
		var cl := avatar.find_child("FestivalHappiCollarLeft", true, false) as MeshInstance3D
		var cr := avatar.find_child("FestivalHappiCollarRight", true, false) as MeshInstance3D
		if cl != null and cr != null:
			check(signf(cl.position.x) != signf(cr.position.x), "%s fit: collar bands wrap both sides of the neck" % gender)
	else:
		var skirt := avatar.find_child("FestivalYukataSkirt", true, false) as MeshInstance3D
		var sr := _cyl_radii(skirt)
		if not sr.is_empty():
			check(float(sr[1]) > float(sr[0]), "%s fit: yukata skirt flares to the knee (bottom %.3f > top %.3f)" % [gender, float(sr[1]), float(sr[0])])
		var obi := avatar.find_child("FestivalObi", true, false) as MeshInstance3D
		var obi_r := _cyl_radii(obi)
		if not obi_r.is_empty() and not radii.is_empty() and not sr.is_empty():
			check(float(obi_r[0]) < float(radii[0]), "%s fit: obi cinches vs bust (obi %.3f < bodice top %.3f)" % [gender, float(obi_r[0]), float(radii[0])])
			check(float(obi_r[0]) < float(sr[1]), "%s fit: obi cinches vs hips (obi %.3f < skirt bottom %.3f)" % [gender, float(obi_r[0]), float(sr[1])])
		var sleeve := avatar.find_child("FestivalYukataSleeveLeft", true, false) as MeshInstance3D
		check(sleeve != null and sleeve.mesh is CylinderMesh, "%s fit: yukata sleeve is a cylinder, not a flat panel" % gender)
		var svr := _cyl_radii(sleeve)
		if not svr.is_empty():
			check(float(svr[1]) > float(svr[0]), "%s fit: yukata sleeve tapers to a wide cuff (bottom %.3f > top %.3f)" % [gender, float(svr[1]), float(svr[0])])
		if sleeve != null and sleeve.mesh is CylinderMesh:
			check(not (sleeve.mesh as CylinderMesh).cap_bottom, "%s fit: yukata sleeve has a real open cuff" % gender)
		var ring := avatar.find_child("FestivalYukataCollarRing", true, false) as MeshInstance3D
		check(ring != null and ring.mesh is TorusMesh, "%s fit: collar ring exists (wraps the neck)" % gender)
		if ring != null and ring.mesh is TorusMesh:
			check((ring.mesh as TorusMesh).outer_radius * 2.0 < 0.39, "%s fit: collar ring narrower than shoulders (dia %.3f < 0.39)" % [gender, (ring.mesh as TorusMesh).outer_radius * 2.0])
		var bow := avatar.find_child("FestivalObiBowLeft", true, false) as MeshInstance3D
		check(bow != null and bow.mesh is BoxMesh and (bow.mesh as BoxMesh).size.z >= 0.05, "%s fit: obi bow loop is 3D, not a flat band" % gender)
		var tail := avatar.find_child("FestivalObiBowTailLeft", true, false) as MeshInstance3D
		check(tail != null and tail.visible, "%s fit: obi bow has hanging tails" % gender)
	# (k) DEPTH taper (2026-11-28 second pass — the side view read
	# as a box): garment depth at the waist is well under the
	# chest depth, and the cuff opening is narrow (was r 0.14, a
	# disc from the side). Depth = 2 * radius * scale.z.
	var chest_depth := 0.0
	var waist_depth := 0.0
	if not radii.is_empty():
		chest_depth = 2.0 * float(radii[0]) * robe.scale.z
	var waist_name := "FestivalHappiWaist" if gender == "male" else "FestivalYukataWaist"
	var waist_m := avatar.find_child(waist_name, true, false) as MeshInstance3D
	var waist_r := _cyl_radii(waist_m)
	if not waist_r.is_empty():
		waist_depth = 2.0 * float(waist_r[1]) * waist_m.scale.z
	check(chest_depth > 0.0 and waist_depth > 0.0 and waist_depth < 0.8 * chest_depth, "%s fit: waist depth %.3f < 0.8x chest depth %.3f (side view tapers)" % [gender, waist_depth, chest_depth])
	var cuff_name := "FestivalHappiCuffLeft" if gender == "male" else "FestivalYukataCuffLeft"
	var cuff := avatar.find_child(cuff_name, true, false) as MeshInstance3D
	if cuff != null and cuff.mesh is CylinderMesh:
		check((cuff.mesh as CylinderMesh).top_radius <= 0.09, "%s fit: cuff opening narrow (r %.3f <= 0.09, was 0.14)" % [gender, (cuff.mesh as CylinderMesh).top_radius])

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
	# (j) fit: taper, cinch, sleeves, collar ring, 3D bow.
	_check_fit_glb(gender, avatar)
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
	# (k) second pass: narrow cuff opening (was r 0.14, a disc).
	var cuff_name := "FestivalHappiCuffLeft" if gender == "male" else "FestivalYukataCuffLeft"
	var cuff := avatar.find_child(cuff_name, true, false) as MeshInstance3D
	if cuff != null and cuff.mesh is CylinderMesh:
		check((cuff.mesh as CylinderMesh).top_radius <= 0.09, "%s fallback: cuff opening narrow (r %.3f <= 0.09)" % [gender, (cuff.mesh as CylinderMesh).top_radius])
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
