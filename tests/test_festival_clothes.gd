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
##      bone (happi/yukata bodice -> spine_03, lower robe waist /
##      skirt / hem + male seat -> spine_01, obi -> spine_01,
##      hachimaki / kanzashi -> head, sleeves -> upperarm_l/r,
##      pants -> thigh/calf, geta -> foot_l/r);
##  (n) GARMENT FIX (2026-11-28): the inspect leans FORWARD (chest
##      world-z moves forward, avatar rotation.x ~ -0.18) and the
##      lower garments do not drift off the pelvis through it; the
##      female strafe thigh stays inside the skirt cone at the worst
##      stride phases (seek 0.25 / 0.75); the fallback inspect leans
##      forward too.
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
##  (l) GLB INVENTORY (Phase 4, 2026-11-28): all 12 clips exist on
##      both GLBs; head + neck_01 bones exist, eye_l / eye_r / jaw
##      do NOT (no eye/jaw bone — blink is a mesh-scale fake and
##      jaw/lip movement is not buildable); every GLB mesh material
##      has a non-null albedo texture except the single Cornea
##      surface on the Eyes mesh; the loose texture files are gone
##      from assets/models/characters/; "character.outfit" exists
##      with [modern, festival, kimono] defaulting to festival;
##      idle rotation + fall + strafe selection are exercised
##      numerically and through the live driver (no live player).
##  (m) OUTFITS (Phase 4): "modern" shows the original GLB
##      garments with no Festival pieces; "kimono" hides them, uses
##      the kimono palette, and drops the hem below the festival hem.
## Fallback path (built directly via _build_male / _build_female):
##  (i) the same Festival* pieces exist, old outfit names (Shoe*,
##      Torso, Dress, Sash, Belt) are gone, pivots + HandAnchor are
##      intact, height is 1.78 / 1.68 m within 0.02.
## Run: godot --headless --path . -s res://tests/test_festival_clothes.gd

const CharacterModels = preload("res://scripts/player/character_models.gd")
const GlbCharacter = preload("res://scripts/player/glb_character.gd")
const Emotes = preload("res://scripts/player/emotes.gd")
const FestivalClothes = preload("res://scripts/player/festival_clothes.gd")
const Schema = preload("res://scripts/settings/settings_schema.gd")

const ALL_CLIPS := ["fall", "idle", "idle_breathe", "idle_fidget", "idle_look", "jump", "land", "run", "strafe_left", "strafe_right", "walk", "walk_back"]

const MALE_PIECES := {
	"FestivalHappi": "spine_03",
	"FestivalHappiMid": "spine_03",
	"FestivalHappiWaist": "spine_01",
	"FestivalHappiSkirt": "spine_01",
	"FestivalHappiHem": "spine_01",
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
	"FestivalPantsSeat": "spine_01",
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
	"FestivalYukataWaist": "spine_01",
	"FestivalYukataSkirt": "spine_01",
	"FestivalYukataHem": "spine_01",
	"FestivalYukataUnder": "spine_03",
	"FestivalYukataCollarRing": "spine_03",
	"FestivalYukataCollarLeft": "spine_03",
	"FestivalYukataCollarRight": "spine_03",
	"FestivalYukataFlowerFront": "spine_01",
	"FestivalYukataFlowerLeft": "spine_01",
	"FestivalYukataFlowerRight": "spine_01",
	"FestivalYukataFlowerBack": "spine_01",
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
# (n) staged garment-fix state: BoneAttachment3D transforms lag bone
# pose changes by a frame (probe-verified), so the inspect / strafe
# poses are SET in one frame and READ in the next.
var _gf_inspect: Array = []
var _gf_fallback: Array = []
var _gf_strafe: Dictionary = {}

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

func _check_glb_inventory(gender: String) -> void:
	var avatar := CharacterModels.build_avatar(gender)
	root.add_child(avatar)
	var ap := avatar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	check(ap != null, "%s inventory: AnimationPlayer exists" % gender)
	if ap != null:
		for clip in ALL_CLIPS:
			check(ap.has_animation(clip), "%s inventory: clip %s exists" % [gender, clip])
	var skel := avatar.find_child("Skeleton3D", true, false) as Skeleton3D
	check(skel != null, "%s inventory: skeleton exists" % gender)
	if skel != null:
		check(skel.find_bone("head") >= 0, "%s inventory: head bone exists" % gender)
		check(skel.find_bone("neck_01") >= 0, "%s inventory: neck_01 bone exists (look-at target)" % gender)
		# No eye / jaw bone: the audit fact the blink + look-at
		# fakes are built around (the bake also dropped all 92
		# morph targets, so nothing here can move a jaw).
		check(skel.find_bone("eye_l") < 0, "%s inventory: no eye_l bone" % gender)
		check(skel.find_bone("eye_r") < 0, "%s inventory: no eye_r bone" % gender)
		check(skel.find_bone("jaw") < 0, "%s inventory: no jaw bone — jaw/lip movement not buildable" % gender)
	# Eyelashes node: the blink target (mesh-scale fake).
	var lashes := avatar.find_child("Eyelashes", true, false) as MeshInstance3D
	check(lashes != null, "%s inventory: Eyelashes mesh exists (blink target)" % gender)
	# Every GLB mesh material has a non-null albedo texture, except
	# exactly one surface: Cornea on the Eyes mesh. Festival pieces
	# are skipped — they use material_override (GDScript colours,
	# no texture) instead of surface materials.
	var null_tex: Array[String] = []
	var checked := 0
	for mi in avatar.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.material_override != null or m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s)
			if not (mat is StandardMaterial3D):
				continue
			checked += 1
			if (mat as StandardMaterial3D).albedo_texture == null:
				null_tex.append("%s:%s" % [m.name, (mat as StandardMaterial3D).resource_name])
	check(checked > 0, "%s inventory: checked %d GLB surface materials" % [gender, checked])
	check(null_tex.size() == 1, "%s inventory: exactly one GLB material lacks an albedo texture (Cornea), got %s" % [gender, str(null_tex)])
	if null_tex.size() == 1:
		check(null_tex[0].begins_with("Eyes:"), "%s inventory: the texture-less material is on the Eyes mesh (Cornea), got %s" % [gender, null_tex[0]])
	# Loose texture files are gone: only the two GLBs + imports remain.
	var dir := DirAccess.open("res://assets/models/characters")
	check(dir != null, "%s inventory: characters dir opens" % gender)
	if dir != null:
		var files := dir.get_files()
		check(files.size() == 4, "%s inventory: characters dir has exactly 4 files (got %d: %s)" % [gender, files.size(), ", ".join(files)])
		for f in files:
			check(f in ["male.glb", "female.glb", "male.glb.import", "female.glb.import"], "%s inventory: only GLB+import remains, found %s" % [gender, f])
	# Outfit setting in the schema.
	check(Schema.RULES.has("character.outfit"), "inventory: character.outfit exists in the settings schema")
	if Schema.RULES.has("character.outfit"):
		var rule: Array = Schema.RULES["character.outfit"]
		check(str(rule[0]) == "festival", "inventory: character.outfit default is festival (got %s)" % str(rule[0]))
		for v in ["modern", "festival", "kimono"]:
			check(str(v) in rule[1], "inventory: character.outfit allows %s" % v)
	# Idle rotation + strafe selection, numeric via the driver.
	var choices := GlbCharacter.idle_clip_choices()
	check(choices.size() == 4, "inventory: idle rotation has 4 variants (got %d)" % choices.size())
	for c in ["idle", "idle_breathe", "idle_fidget", "idle_look"]:
		check(c in choices, "inventory: idle rotation includes %s" % c)
	for i in 20:
		check(GlbCharacter.random_idle_clip() in choices, "inventory: random_idle_clip() stays in the idle set")
	var available: Array = []
	for clip in ALL_CLIPS:
		available.append(clip)
	check(GlbCharacter.select_move_clip(Vector2(0, -1), false, available) == "walk", "inventory: forward input selects walk")
	check(GlbCharacter.select_move_clip(Vector2(0, -1), true, available) == "run", "inventory: forward+sprint selects run")
	check(GlbCharacter.select_move_clip(Vector2(0, 1), false, available) == "walk_back", "inventory: backward input selects walk_back")
	check(GlbCharacter.select_move_clip(Vector2(-1, 0), false, available) == "strafe_left", "inventory: left input selects strafe_left")
	check(GlbCharacter.select_move_clip(Vector2(1, 0), false, available) == "strafe_right", "inventory: right input selects strafe_right")
	check(GlbCharacter.select_move_clip(Vector2(-0.7, -0.7), false, available) == "walk", "inventory: forward-left diagonal stays walk")
	check(GlbCharacter.select_move_clip(Vector2.ZERO, false, available) == "walk", "inventory: no input falls back to walk")
	# Fall + land + idle rotation + strafe through the live driver
	# (no live player needed): hold the avatar airborne, touch down,
	# then walk and step sideways.
	if ap != null:
		var driver := GlbCharacter.new()
		for i in 25:
			driver.step(avatar, 1.0 / 60.0, 0.0, false, false, false, false)
		check(ap.current_animation == "fall", "%s inventory: airborne >0.3 s plays fall (got %s)" % [gender, ap.current_animation])
		driver.step(avatar, 1.0 / 60.0, 0.0, false, false, false, true)
		check(ap.current_animation == "land", "%s inventory: touchdown plays land (got %s)" % [gender, ap.current_animation])
		if ap.has_animation("walk"):
			ap.play("walk")
		driver.step(avatar, 1.0 / 60.0, 0.0, false, false, false, true)
		check(ap.current_animation in choices, "%s inventory: entering idle picks an idle variant (got %s)" % [gender, ap.current_animation])
		driver.step(avatar, 1.0 / 60.0, 1.3, true, false, false, true, Vector2(-1, 0))
		check(ap.current_animation == "strafe_left", "%s inventory: live left strafe plays strafe_left (got %s)" % [gender, ap.current_animation])
		driver.step(avatar, 1.0 / 60.0, 1.3, true, false, false, true, Vector2(0, 1))
		check(ap.current_animation == "walk_back", "%s inventory: live backward step plays walk_back (got %s)" % [gender, ap.current_animation])
		# Inspect requested BEFORE the driver's first step must
		# survive _resolve (regression: _resolve used to wipe a
		# pending emote, so the inspect never played): the avatar
		# turns toward the painting and the head leads it.
		var driver2 := GlbCharacter.new()
		check(driver2.request_inspect(0.6), "%s inventory: inspect requested before first step" % gender)
		driver2.step(avatar, 1.0 / 60.0, 0.0, false, false, false, true)
		var head_idx := skel.find_bone("head")
		var head_early: Quaternion = skel.get_bone_pose_rotation(head_idx) if head_idx >= 0 else Quaternion.IDENTITY
		for i in 50:
			driver2.step(avatar, 1.0 / 60.0, 0.0, false, false, false, true)
		check(avatar.rotation.y > 0.3, "%s inventory: inspect turns the avatar toward the painting (yaw %.2f, want ~0.6)" % [gender, avatar.rotation.y])
		if head_idx >= 0:
			var head_late: Quaternion = skel.get_bone_pose_rotation(head_idx)
			var turn := 2.0 * acos(clampf(absf(head_early.dot(head_late)), 0.0, 1.0))
			check(turn > 0.05, "%s inventory: inspect look-at moves the head bone (%.2f rad)" % [gender, turn])
	avatar.queue_free()

## (m) Outfits: "modern" shows the original GLB garments with no
## Festival pieces; "kimono" hides them, uses the kimono palette,
## and drops the hem below the festival hem.
func _check_outfits(gender: String) -> void:
	var cloth: Array = MALE_CLOTH if gender == "male" else FEMALE_CLOTH
	var robe_name := "FestivalHappi" if gender == "male" else "FestivalYukata"
	var hem_name := "FestivalHappiHem" if gender == "male" else "FestivalYukataHem"
	var modern := CharacterModels.build_avatar(gender, "modern")
	root.add_child(modern)
	check(not FestivalClothes.is_festival_avatar(modern), "%s outfit modern: not a festival avatar" % gender)
	check(FestivalClothes.outfit_of(modern) == "modern", "%s outfit modern: meta is modern" % gender)
	check(modern.find_child(robe_name, true, false) == null, "%s outfit modern: no %s" % [gender, robe_name])
	for c in cloth:
		var m := modern.find_child(c, true, false) as MeshInstance3D
		check(m != null and m.visible, "%s outfit modern: original %s is visible" % [gender, c])
	modern.queue_free()
	var fest := CharacterModels.build_avatar(gender, "festival")
	root.add_child(fest)
	var fest_hem := fest.find_child(hem_name, true, false) as MeshInstance3D
	var kimono := CharacterModels.build_avatar(gender, "kimono")
	root.add_child(kimono)
	check(FestivalClothes.outfit_of(kimono) == "kimono", "%s outfit kimono: meta is kimono" % gender)
	check(FestivalClothes.is_festival_avatar(kimono), "%s outfit kimono: original garments stay hidden" % gender)
	for c in cloth:
		var m2 := kimono.find_child(c, true, false) as MeshInstance3D
		check(m2 != null and not m2.visible, "%s outfit kimono: original %s is hidden" % [gender, c])
	var kim_hem := kimono.find_child(hem_name, true, false) as MeshInstance3D
	var kim_robe := kimono.find_child(robe_name, true, false) as MeshInstance3D
	if fest_hem != null and kim_hem != null:
		check(kim_hem.position.y < fest_hem.position.y - 0.1, "%s outfit kimono: hem lower than festival (kimono %.2f < festival %.2f)" % [gender, kim_hem.position.y, fest_hem.position.y])
	if kim_robe != null:
		var alb := _albedo(kim_robe)
		if gender == "male":
			check(alb == FestivalClothes.KIMONO_INDIGO, "%s outfit kimono: robe is dark indigo (albedo %s)" % [gender, str(alb)])
		else:
			check(alb == FestivalClothes.KIMONO_RED, "%s outfit kimono: robe is deep red (albedo %s)" % [gender, str(alb)])
	fest.queue_free()
	kimono.queue_free()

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


## (n) helpers.
func _bone_world_pos(skel: Skeleton3D, bname: String) -> Vector3:
	if skel == null:
		return Vector3.ZERO
	var bi := skel.find_bone(bname)
	if bi < 0:
		return Vector3.ZERO
	return skel.global_transform * skel.get_bone_global_pose(bi).origin

func _mesh_center(avatar: Node3D, mname: String) -> Vector3:
	var m := avatar.find_child(mname, true, false) as MeshInstance3D
	if m == null or m.mesh == null:
		return Vector3.ZERO
	return (m.get_global_transform() * m.get_aabb()).get_center()

func _mesh_world_aabb(avatar: Node3D, mname: String) -> AABB:
	var m := avatar.find_child(mname, true, false) as MeshInstance3D
	if m == null or m.mesh == null:
		return AABB()
	return m.get_global_transform() * m.get_aabb()

## (n) Inspect, frame 3: build the avatar, record the idle baseline,
## request the inspect and step it to full weight. The reads happen
## in frame 4, after the BoneAttachment3D transforms have flushed.
func _garmentfix_start_inspect(gender: String) -> void:
	var avatar := CharacterModels.build_avatar(gender)
	if avatar == null:
		check(false, "%s garmentfix: build_avatar returned an avatar" % gender)
		return
	root.add_child(avatar)
	var skel := avatar.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		check(false, "%s garmentfix: skeleton exists" % gender)
		avatar.queue_free()
		return
	var skirt_name := "FestivalHappiSkirt" if gender == "male" else "FestivalYukataSkirt"
	var waist_name := "FestivalHappiWaist" if gender == "male" else "FestivalYukataWaist"
	var hem_name := "FestivalHappiHem" if gender == "male" else "FestivalYukataHem"
	var driver := GlbCharacter.new()
	check(driver.request_inspect(0.0), "%s garmentfix: inspect requests" % gender)
	# Local-space baselines: a rigid pitch about the feet changes
	# WORLD z-offsets between points at different heights, so the
	# drift is measured in the avatar's own frame (identity here).
	var inv0 := avatar.global_transform.affine_inverse()
	_gf_inspect.append({
		"gender": gender, "avatar": avatar, "skel": skel,
		"skirt": skirt_name, "waist": waist_name, "hem": hem_name,
		"chest0": _bone_world_pos(skel, "spine_03"),
		"pelvis0l": inv0 * _bone_world_pos(skel, "pelvis"),
		"skirt0l": inv0 * _mesh_center(avatar, skirt_name),
		"hem0l": inv0 * _mesh_center(avatar, hem_name),
		"seat0l": inv0 * _mesh_center(avatar, "FestivalPantsSeat") if gender == "male" else Vector3.ZERO,
	})
	for i in 30:
		driver.step(avatar, 1.0 / 60.0, 0.0, false, false, false, true)

## (n) Inspect, frame 4: the lean direction and the waist gap.
func _garmentfix_finish_inspect() -> void:
	for rec in _gf_inspect:
		var gender: String = rec["gender"]
		var avatar: Node3D = rec["avatar"]
		var skel: Skeleton3D = rec["skel"]
		# (a) Lean direction: the avatar faces -Z in world space,
		# so leaning toward the painting is a NEGATIVE rotation.x
		# and a chest world-z that moved FORWARD (more negative).
		# The old +0.18 pitched the chest +0.21 m BACKWARD
		# (probe-verified in the Phase 4 renders).
		check(avatar.rotation.x < -0.15, "%s garmentfix: inspect pitch leans forward (rot.x %.3f, want ~-0.18)" % [gender, avatar.rotation.x])
		var chest1 := _bone_world_pos(skel, "spine_03")
		var chest0 := Vector3(rec["chest0"])
		check(chest1.z < chest0.z - 0.10, "%s garmentfix: chest moved forward in inspect (z %.3f -> %.3f)" % [gender, chest0.z, chest1.z])
		# (b) No waist gap: the lower garments ride spine_01 (the
		# hips) now, so their offset from the pelvis must not
		# change through the inspect. Measured in AVATAR-LOCAL
		# space: the rigid pitch about the feet changes world
		# z-offsets between points at different heights by up to
		# 0.033 m even for a perfectly rigid garment, so a world
		# comparison false-fails. With the old spine_03 attachment
		# the skirt centre drifted +0.05..0.07 m back from the
		# pelvis in local space and the skirt front opened to bare
		# skin. The waist itself sits AT the spine_03 pivot, so
		# its swing is ~0.01 m and cannot discriminate — the hem
		# (0.34-0.53 m below the pivot) and the male seat (the
		# crotch-gap piece) are checked instead.
		var inv1 := avatar.global_transform.affine_inverse()
		var pelvis1 := _bone_world_pos(skel, "pelvis")
		var pelvis1l := inv1 * pelvis1
		var skirt1l := inv1 * _mesh_center(avatar, String(rec["skirt"]))
		var hem1l := inv1 * _mesh_center(avatar, String(rec["hem"]))
		var pelvis0l := Vector3(rec["pelvis0l"])
		var skirt_drift := absf((skirt1l.z - pelvis1l.z) - (Vector3(rec["skirt0l"]).z - pelvis0l.z))
		var hem_drift := absf((hem1l.z - pelvis1l.z) - (Vector3(rec["hem0l"]).z - pelvis0l.z))
		check(skirt_drift < 0.015, "%s garmentfix: skirt stays with pelvis in inspect (local drift %.3f, want < 0.015)" % [gender, skirt_drift])
		check(hem_drift < 0.015, "%s garmentfix: hem stays with pelvis in inspect (local drift %.3f, want < 0.015)" % [gender, hem_drift])
		if gender == "male":
			var seat1l := inv1 * _mesh_center(avatar, "FestivalPantsSeat")
			var seat_drift := absf((seat1l.z - pelvis1l.z) - (Vector3(rec["seat0l"]).z - pelvis0l.z))
			check(seat_drift < 0.015, "male garmentfix: seat stays with pelvis in inspect (local drift %.3f, want < 0.015)" % seat_drift)
		# Overlap sanity: the pelvis still sits inside the waist
		# garment's z-range after the inspect settles.
		var wa := _mesh_world_aabb(avatar, String(rec["waist"]))
		check(pelvis1.z >= wa.position.z and pelvis1.z <= wa.position.z + wa.size.z, "%s garmentfix: pelvis z %.3f inside waist AABB z [%.3f, %.3f] after inspect" % [gender, pelvis1.z, wa.position.z, wa.position.z + wa.size.z])
		avatar.queue_free()
	_gf_inspect.clear()

## (n) Fallback inspect, frame 3: same lean, pivot driver.
func _garmentfix_start_fallback(gender: String) -> void:
	var avatar := Node3D.new()
	avatar.name = "Avatar"
	if gender == "female":
		CharacterModels._build_female(avatar)
	else:
		CharacterModels._build_male(avatar)
	root.add_child(avatar)
	var em := Emotes.new()
	check(em.request_inspect(0.0), "%s garmentfix fallback: inspect requests" % gender)
	_gf_fallback.append({"gender": gender, "avatar": avatar, "emote": em})
	for i in 30:
		em.step(avatar, 1.0 / 60.0, false, false)

## (n) Fallback inspect, frame 4.
func _garmentfix_finish_fallback() -> void:
	for rec in _gf_fallback:
		var gender: String = rec["gender"]
		var avatar: Node3D = rec["avatar"]
		check(avatar.rotation.x < -0.15, "%s garmentfix fallback: inspect pitch leans forward (rot.x %.3f, want ~-0.18)" % [gender, avatar.rotation.x])
		avatar.queue_free()
	_gf_fallback.clear()

## (n) Strafe, frame 4: build both avatars and seek the first worst
## phase (0.25 — the forward thigh at full swing). Reads in frame 5.
func _garmentfix_start_strafe() -> void:
	for gender in ["female", "male"]:
		var avatar := CharacterModels.build_avatar(gender)
		if avatar == null:
			check(false, "%s garmentfix strafe: build_avatar returned an avatar" % gender)
			continue
		root.add_child(avatar)
		var skel := avatar.find_child("Skeleton3D", true, false) as Skeleton3D
		var ap := avatar.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if skel == null or ap == null or not ap.has_animation("strafe_left"):
			check(false, "%s garmentfix strafe: skeleton + strafe_left clip exist" % gender)
			avatar.queue_free()
			continue
		var anim := ap.get_animation("strafe_left")
		ap.play("strafe_left")
		ap.seek(anim.length * 0.25, true)
		ap.speed_scale = 0.0
		_gf_strafe[gender] = {"avatar": avatar, "skel": skel, "ap": ap, "anim": anim}

## (n) Strafe, frames 5/6: the thigh must stay inside the skirt cone.
## The thigh midpoint (hip->knee) is tested against the skirt's
## elliptical surface at that height (radii read off the skirt mesh
## itself, so the check tracks the flare), with a 0.07 m thigh-radius
## allowance at mid-thigh (tapers hip 0.09 -> knee 0.055). Before
## the flare widening the forward thigh sat ~0.01 m OUTSIDE the
## cone at seek 0.25 / 0.75; after it, ~0.026 m inside. The male
## happi ends at the hip over pants, so for male the check is the
## pelvis still sitting inside the happi skirt's z-range.
func _garmentfix_check_strafe(seek: float) -> void:
	if _gf_strafe.has("female"):
		var rec: Dictionary = _gf_strafe["female"]
		var avatar: Node3D = rec["avatar"]
		var skel: Skeleton3D = rec["skel"]
		var skirt := avatar.find_child("FestivalYukataSkirt", true, false) as MeshInstance3D
		check(skirt != null and skirt.mesh is CylinderMesh, "female garmentfix strafe: yukata skirt is a cylinder")
		if skirt != null and skirt.mesh is CylinderMesh:
			var cyl := skirt.mesh as CylinderMesh
			var sa := skirt.get_global_transform() * skirt.get_aabb()
			var axis := Vector2(sa.get_center().x, sa.get_center().z)
			var y_top := sa.position.y + sa.size.y
			var y_bot := sa.position.y
			for leg in [["thigh_l", "calf_l"], ["thigh_r", "calf_r"]]:
				var hip := _bone_world_pos(skel, leg[0])
				var knee := _bone_world_pos(skel, leg[1])
				var mid := (hip + knee) * 0.5
				if mid.y < y_bot or mid.y > y_top:
					continue
				var t := clampf((y_top - mid.y) / maxf(y_top - y_bot, 0.001), 0.0, 1.0)
				var r := lerpf(cyl.top_radius, cyl.bottom_radius, t)
				var a := r
				var b := r * skirt.scale.z
				var d := Vector2(mid.x - axis.x, mid.z - axis.y)
				var rad := d.length()
				if rad < 0.0001:
					continue
				var dir := d / rad
				var surf := 1.0 / sqrt(pow(dir.x / a, 2.0) + pow(dir.y / b, 2.0))
				check(rad + 0.07 < surf, "female garmentfix strafe: seek %.2f %s thigh inside skirt cone (rad %.3f + 0.07 < surf %.3f)" % [seek, leg[0], rad, surf])
	if _gf_strafe.has("male"):
		var rec2: Dictionary = _gf_strafe["male"]
		var avatar2: Node3D = rec2["avatar"]
		var skel2: Skeleton3D = rec2["skel"]
		var pelvis := _bone_world_pos(skel2, "pelvis")
		var sa2 := _mesh_world_aabb(avatar2, "FestivalHappiSkirt")
		check(pelvis.z >= sa2.position.z and pelvis.z <= sa2.position.z + sa2.size.z, "male garmentfix strafe: pelvis z %.3f inside happi skirt AABB z [%.3f, %.3f] at strafe %.2f" % [pelvis.z, sa2.position.z, sa2.position.z + sa2.size.z, seek])

## (n) Strafe: move both avatars to the next worst phase.
func _garmentfix_seek_strafe(seek: float) -> void:
	for gender in _gf_strafe:
		var rec: Dictionary = _gf_strafe[gender]
		var ap: AnimationPlayer = rec["ap"]
		var anim: Animation = rec["anim"]
		ap.seek(anim.length * seek, true)
		ap.speed_scale = 0.0

func _garmentfix_finish_strafe() -> void:
	for gender in _gf_strafe:
		var avatar: Node3D = (_gf_strafe[gender] as Dictionary)["avatar"]
		avatar.queue_free()
	_gf_strafe.clear()

func _garmentfix_report() -> void:
	if failures.is_empty():
		print("TEST_FESTIVAL_RESULT: ALL PASS (%d checks)" % passes)
	else:
		print("TEST_FESTIVAL_RESULT: %d FAILURES (%d passed): %s" % [failures.size(), passes, ", ".join(failures)])
		quit(1)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		_check_glb("male")
		_check_glb("female")
		_check_fallback("male")
		_check_fallback("female")
		_check_glb_inventory("male")
		_check_glb_inventory("female")
		_check_outfits("male")
		_check_outfits("female")
		# (n) garment fix: poses are SET here, READ next frame —
		# BoneAttachment3D transforms lag bone pose changes by a
		# frame (probe-verified in the garment-fix renders).
		_garmentfix_start_inspect("male")
		_garmentfix_start_inspect("female")
		_garmentfix_start_fallback("male")
		_garmentfix_start_fallback("female")
	elif frame == 4:
		_garmentfix_finish_inspect()
		_garmentfix_finish_fallback()
		_garmentfix_start_strafe()
	elif frame == 5:
		_garmentfix_check_strafe(0.25)
		_garmentfix_seek_strafe(0.75)
	elif frame == 6:
		_garmentfix_check_strafe(0.75)
		_garmentfix_finish_strafe()
		_garmentfix_report()
		print("TEST_FESTIVAL_DONE")
		quit(0)
		return true
	return false
