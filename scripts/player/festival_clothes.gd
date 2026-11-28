extends RefCounted
## Festival (matsuri) clothes for the visitor characters.
##
## Pro: "change cloths of character and apply the cloth japanese cloth
## you know about what i telling you like this people were in festival".
## Male: indigo happi coat (white crest, gold hem) + ivory hachimaki
## headband + dark indigo pants + wooden geta. Female: sakura-pink
## yukata (floral, ivory + deep-pink blossoms) + indigo obi with a
## gold-trimmed back bow + gold/pink kanzashi hair pin + wooden geta.
## Palette (master spec): sakura pink, indigo / midnight blue, warm
## gold, ivory.
##
## Route 2 (GDScript-built clothes on the GLB skeletons): the
## CharacterCreator garment library has no yukata / kimono / happi
## (only T-shirt, jeans, skirt, shoes, shorts, long-sleeve shirt,
## hoodie, jacket, ankle boots, dress, long trench coat, underwear),
## so the GLBs cannot be re-baked in festival wear. Instead the
## original Cloth_* meshes are hidden and rigid festival pieces are
## attached to the skeleton bones. Every piece is a MeshInstance3D
## authored in skeleton space, parented under a BoneAttachment3D for
## its bone with an intermediate "Offset" node whose transform is the
## bone's idle-frame-0 global pose inverted — so at setup the piece
## sits exactly where it was authored, and during walk / run / emotes
## it rides the bone rigidly. (The stored rest is a wide A-pose, the
## clips hang the arms, so the offset must come from the live pose
## after seeking idle to 0, not from the rest.)
## ignored in this Godot build — verified by probe — but its CHILDREN
## keep their transforms, which is what the Offset node relies on.
## The same probe verified a child offset follows a rotated bone.)
## The pieces are named "Festival*" so tests and the first-person
## hide logic can find them; none of the names contain "head",
## "hair", "eye", "brow", "lash", "teeth" or "tongue", so
## hide_first_person_parts leaves them alone, and the hachimaki /
## kanzashi ride the head bone, so they collapse with it in
## first-person view (the head bone is scaled to ~0 there).
##
## Leg poke-through: the male happi ends at the hip (hem y 0.80)
## over dark indigo pants (same dark family as the coat, so any
## graze at the run stride's peak is invisible); the female yukata
## ends just above the knee (hem y 0.52, knee-length festival
## yukata, as worn for bon-odori dancing) with a 0.48 m flare —
## the measured thigh swing is 30 deg in walk / 52 deg in run, and
## the flare clears it in walk with only a few millimetres of graze
## at the run peak. The male sleeves end just above the elbow
## (rolled-up festival style), so the bending forearm never
## pierces them; the female sleeves are long to the wrist with a
## wide open cuff, so the forearm stays inside through the walk.
##
## Rebuild (2026-11-28, Pro: "made more accurately for body"):
## the old single-tube robes read as cardboard boxes, so each
## garment is now tapered segments (chest -> waist -> flared
## hem) that follow the body's real taper, the collars wrap the
## neck (ring + V bands), the obi cinches (narrower than bust and
## hips) with a 3D back bow and tails, and the sleeves are real
## tapered cylinders. Verified by renders, not numbers only.
##
## Second pass (2026-11-28, side views still failed): the waist
## now tapers in DEPTH too — each segment has its own scale.z
## (chest 0.72-0.85 -> waist 0.64-0.68 -> flare 0.66-0.72) with a
## small forward shift (cz) at the waist, because the Body's belly
## front (z 0.146 male / 0.158 female, measured) forbids shrinking
## the waist front: the taper comes from the back pulling in.
## Waist depth is 0.73x chest (male) / 0.69x (female). The sleeves
## now HANG along the measured arm line (the arm hangs only
## 5-7 deg off vertical at idle, so rot_z is 0.09-0.12, not
## 0.72-0.74) with narrow cuffs (r 0.074 male / 0.060 female,
## was 0.14) — no more giant disc facing the side camera. The
## female GLB sleeve is split at the elbow (upper rides the
## upperarm bone, lower + cuff ride the lowerarm bone) because
## the elbow bends 12.8 deg at idle and more in walk.
##
## The same pieces are built for the GDScript fallback characters
## (character_models.gd _build_male / _build_female) with the same
## names and palette, so both character paths match.

const INDIGO := Color(0.10, 0.14, 0.35)
const INDIGO_DARK := Color(0.07, 0.10, 0.26)
const INDIGO_DEEP := Color(0.08, 0.11, 0.28)
const SAKURA := Color(0.96, 0.62, 0.68)
const SAKURA_DEEP := Color(0.85, 0.45, 0.55)
const IVORY := Color(0.94, 0.90, 0.82)
const GOLD := Color(0.85, 0.68, 0.30)
const WOOD := Color(0.32, 0.20, 0.10)
const WOOD_DARK := Color(0.22, 0.13, 0.07)

## Kimono variant (Phase 4, "character.outfit" = "kimono"): the same
## yukata / happi builder with a longer hem and a different palette —
## same primitives, no new assets. Male: dark indigo robe, hem
## dropped 0.25 m; female: deep-red robe with sakura accents, hem
## dropped 0.22 m (ankle-length formal kimono instead of the
## knee-length festival yukata).
const KIMONO_INDIGO := Color(0.05, 0.07, 0.20)
const KIMONO_INDIGO_DEEP := Color(0.04, 0.05, 0.16)
const KIMONO_RED := Color(0.55, 0.12, 0.18)
const KIMONO_RED_DEEP := Color(0.42, 0.08, 0.14)

# Original CharacterCreator garment meshes, by gender. Hidden when
# the festival clothes go on (the Body / hair / face meshes stay).
const MALE_CLOTH := ["Cloth_jacket", "Cloth_tshirt", "Cloth_jeans", "Cloth_shoes", "Cloth_briefs"]
const FEMALE_CLOTH := ["Cloth_dress", "Cloth_shoes", "Cloth_bra", "Cloth_panties"]

## Dress a GLB avatar in festival wear. Call once, after the loader
## has normalised the model and started "idle" (the bone rest poses
## are what the offsets are computed from). Sets the
## "festival_clothes" meta on the wrapper, which show_all_parts uses
## to keep the original garments hidden. `outfit` is "festival" or
## "kimono" (same builder, longer hem + different palette — see the
## KIMONO_* constants); anything else behaves as "festival".
static func apply_to_glb_avatar(wrapper: Node3D, model: Node3D, gender: String, outfit := "festival") -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	# Seek the clips' neutral posture BEFORE building the pieces:
	# the skeleton's stored rest is a wide A-pose, but the clips
	# hang the arms (the idle clip's first upperarm key is 35.8 deg
	# off rest, measured from the GLB). The offsets below are taken
	# from the live bone poses, so idle frame 0 must be applied
	# first, or every arm-attached piece sits ~36 deg off.
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null and player.has_animation("idle"):
		player.play("idle")
		player.seek(0.0, true)
	for cloth_name in (MALE_CLOTH if gender == "male" else FEMALE_CLOTH):
		var cloth := model.find_child(cloth_name, true, false) as MeshInstance3D
		if cloth != null:
			cloth.visible = false
	if outfit == "kimono":
		if gender == "female":
			_build_female_glb(skeleton, {"robe": KIMONO_RED, "robe_deep": KIMONO_RED_DEEP, "accent": SAKURA, "hem_drop": 0.22})
		else:
			_build_male_glb(skeleton, {"robe": KIMONO_INDIGO, "robe_deep": KIMONO_INDIGO_DEEP, "hem_drop": 0.25})
		wrapper.set_meta("character_outfit", "kimono")
	elif gender == "female":
		_build_female_glb(skeleton)
	else:
		_build_male_glb(skeleton)
		wrapper.set_meta("character_outfit", "festival")
	wrapper.set_meta("festival_clothes", true)

## Which outfit this avatar was dressed in ("festival" / "kimono" /
## "modern"); "festival" when the meta was never set.
static func outfit_of(avatar: Node) -> String:
	if avatar != null and avatar.has_meta("character_outfit"):
		return str(avatar.get_meta("character_outfit"))
	return "festival"

## True when this avatar wears festival clothes (GLB path).
static func is_festival_avatar(avatar: Node) -> bool:
	return avatar != null and avatar.has_meta("festival_clothes")

# ---------------------------------------------------------------- helpers

static func _mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

## A BoneAttachment3D for `bone_name` with an Offset child whose
## transform is the bone's CURRENT global pose inverted. Meshes
## parented under the returned node are authored in skeleton space:
## at setup they sit exactly where placed, and they ride the bone
## afterwards. (Current pose, not the stored rest — see
## apply_to_glb_avatar: the rest is a wide A-pose, the clips hang
## the arms.)
static func _attach(skeleton: Skeleton3D, bone_name: String) -> Node3D:
	var idx := skeleton.find_bone(bone_name)
	var attach := BoneAttachment3D.new()
	attach.name = "FestivalAttach_%s" % bone_name
	attach.bone_name = bone_name
	skeleton.add_child(attach)
	var offset := Node3D.new()
	offset.name = "FestivalOffset_%s" % bone_name
	if idx >= 0:
		offset.transform = skeleton.get_bone_global_pose(idx).affine_inverse()
	attach.add_child(offset)
	return offset

static func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	part.rotation = rot
	parent.add_child(part)
	return part

static func _cylinder(parent: Node3D, node_name: String, top_radius: float, bottom_radius: float, height: float, pos: Vector3, material: Material, rot := Vector3.ZERO, cap_bottom := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	# An open cuff (cap_bottom=false) lets the forearm show through
	# the sleeve opening instead of capping it with cloth.
	mesh.cap_bottom = cap_bottom
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	part.rotation = rot
	parent.add_child(part)
	return part

static func _capsule(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	part.rotation = rot
	parent.add_child(part)
	return part

static func _sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3, material: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	part.scale = scl
	parent.add_child(part)
	return part

static func _torus(parent: Node3D, node_name: String, inner_radius: float, outer_radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	parent.add_child(part)
	return part

## A blossom on the yukata robe's cone surface: `y` is the height,
## `angle` the direction from the front (+Z), `r_top` / `r_bottom`
## the robe radii at `y_top` / `y_bottom`, `z_scale` the robe's
## Z squash. Placed on the surface (factor 1.0) so it never hides.
static func _robe_flower(parent: Node3D, node_name: String, y: float, angle: float, r_top: float, r_bottom: float, y_top: float, y_bottom: float, z_scale: float, material: Material, z_center := 0.0) -> void:
	var t := clampf((y_top - y) / maxf(y_top - y_bottom, 0.001), 0.0, 1.0)
	var r := lerpf(r_top, r_bottom, t) * 1.0
	var pos := Vector3(r * sin(angle), y, r * cos(angle) * z_scale + z_center)
	_sphere(parent, node_name, 0.02, pos, material, Vector3(1.0, 1.0, 0.45))

## A wooden geta sandal under one foot (GLB skeleton space, front is
## +Z): the sole rides on two wooden teeth (ha) so it reads as a
## sandal, not a flat slipper, and two ivory thong straps rise to
## the instep. `foot_x` is the foot bone's X, `foot_z` its Z. The
## sole sits 0.015 m up on the teeth; the teeth bottoms are the
## lowest point (y 0), so the character height is unchanged.
static func _geta(parent: Node3D, side_name: String, foot_x: float, foot_z: float, sole_w: float, sole_len: float, wood: Material, ivory: Material) -> void:
	_box(parent, "FestivalGeta%s" % side_name, Vector3(sole_w, 0.03, sole_len), Vector3(foot_x, 0.033, foot_z + 0.06), wood)
	# Two teeth under the sole: one near the toe, one near the heel.
	_box(parent, "FestivalGeta%sToothFront" % side_name, Vector3(0.05, 0.015, 0.05), Vector3(foot_x, 0.0075, foot_z + 0.14), wood)
	_box(parent, "FestivalGeta%sToothBack" % side_name, Vector3(0.05, 0.015, 0.05), Vector3(foot_x, 0.0075, foot_z - 0.02), wood)
	for side in [-1.0, 1.0]:
		_box(parent, "FestivalGeta%sStrap%s" % [side_name, "Left" if side < 0.0 else "Right"], Vector3(0.014, 0.008, 0.13), Vector3(foot_x + side * 0.025, 0.065, foot_z + 0.09), ivory, Vector3(-0.5, 0, 0))

# -------------------------------------------------------------------- male
# GLB rest heights (baked male 1.753 m, loader scales to 1.78):
# pelvis 0.923, spine_03 1.140, neck 1.482, head 1.579,
# upperarm 1.379, lowerarm 1.189, thigh 0.918, calf 0.504, foot 0.071.

static func _build_male_glb(skeleton: Skeleton3D, variant := {}) -> void:
	# Kimono variant (Phase 4): `variant` overrides the robe
	# palette and drops the hem — an empty variant is the festival
	# happi exactly as before.
	var robe_color: Color = variant.get("robe", INDIGO)
	var robe_deep_color: Color = variant.get("robe_deep", INDIGO_DEEP)
	var hem_drop := float(variant.get("hem_drop", 0.0))
	var indigo := _mat(robe_color)
	var indigo_dark := _mat(INDIGO_DARK)
	var indigo_deep := _mat(robe_deep_color)
	var ivory := _mat(IVORY)
	var gold := _mat(GOLD, 0.5)
	var wood := _mat(WOOD)
	# Happi coat: FOUR tapered segments that follow the body in
	# WIDTH and in DEPTH (shoulders -> waist -> flared hip hem),
	# not one straight tube. The Body's belly front sits at z 0.146
	# (measured), so the waist front cannot shrink — the depth
	# taper comes from the back pulling in plus a forward shift
	# (cz) at the waist: chest depth 0.353 -> waist 0.256 (0.73x)
	# -> hem flare 0.317. Per-segment scale.z steps down
	# gradually (0.72 / 0.68 / 0.64 / 0.66) so the side silhouette
	# curves in at the waist instead of stepping. The coat rides
	# the chest bone — but ONLY the chest and mid segments: the
	# waist, skirt, hem and seat ride spine_01 (the hips) instead.
	# Garment fix (2026-11-28): the lower segments used to ride
	# spine_03, which the inspect emote rotates +0.18 — every
	# point BELOW the spine_03 pivot then swings BACKWARD away
	# from the hips, opening a skin gap at the crotch/hip while
	# the pelvis stays put (probe: skirt front +0.21 m back,
	# thighs +0.17 m). On spine_01 nothing in the inspect moves
	# them relative to the pelvis, so the gap cannot open.
	var coat := _attach(skeleton, "spine_03")
	var lower := _attach(skeleton, "spine_01")
	var robe := _cylinder(coat, "FestivalHappi", 0.245, 0.235, 0.11, Vector3(0, 1.415, 0), indigo)
	robe.scale.z = 0.72
	var mid := _cylinder(coat, "FestivalHappiMid", 0.235, 0.215, 0.17, Vector3(0, 1.275, 0.01), indigo)
	mid.scale.z = 0.68
	var waist := _cylinder(lower, "FestivalHappiWaist", 0.215, 0.20, 0.17, Vector3(0, 1.105, 0.025), indigo)
	waist.scale.z = 0.64
	var skirt := _cylinder(lower, "FestivalHappiSkirt", 0.20, 0.235, 0.22 + hem_drop, Vector3(0, 0.91 - hem_drop * 0.5, 0.02), indigo)
	skirt.scale.z = 0.66
	var hem := _cylinder(lower, "FestivalHappiHem", 0.235, 0.24, 0.04, Vector3(0, 0.80 - hem_drop, 0.02), gold)
	hem.scale.z = 0.66
	# Left-over-right front wrap + a V collar that WRAPS the neck:
	# an ivory ring around the neck base plus two diagonal bands
	# that meet at the neck and spread down the chest (a V, not the
	# old inverted-V flat triangles). The bands tilt back to follow
	# the robe's taper and sit just proud of its front (front z
	# 0.167 at the chest, so the bands sit at 0.172).
	_box(coat, "FestivalHappiWrap", Vector3(0.14, 0.42, 0.015), Vector3(-0.02, 1.20, 0.163), indigo_deep, Vector3(0.08, 0, 0.12))
	_torus(coat, "FestivalHappiCollarRing", 0.07, 0.105, Vector3(0, 1.465, 0), ivory)
	_box(coat, "FestivalHappiCollarLeft", Vector3(0.05, 0.30, 0.02), Vector3(-0.045, 1.33, 0.172), ivory, Vector3(0.08, 0, -0.33))
	_box(coat, "FestivalHappiCollarRight", Vector3(0.05, 0.30, 0.02), Vector3(0.045, 1.33, 0.172), ivory, Vector3(0.08, 0, 0.33))
	_cylinder(coat, "FestivalHappiCrestLeft", 0.028, 0.028, 0.012, Vector3(-0.10, 1.32, 0.172), ivory, Vector3(PI / 2.0, 0, 0))
	_cylinder(coat, "FestivalHappiCrestRight", 0.028, 0.028, 0.012, Vector3(0.10, 1.32, 0.172), ivory, Vector3(PI / 2.0, 0, 0))
	_cylinder(coat, "FestivalHappiCrestBack", 0.028, 0.028, 0.012, Vector3(0, 1.32, -0.152), ivory, Vector3(PI / 2.0, 0, 0))
	# Happi sleeves: slim TAPERED cylinders HANGING down the arm,
	# not sticking out sideways. Measured at idle the arm hangs
	# almost vertically (shoulder (0.186, 1.375) -> elbow
	# (0.209, 1.125), only 5.3 deg off vertical), so the old
	# 0.72 rad tilt was a wing, not a sleeve — and its wide ivory
	# cuff (r 0.14) faced the side camera as a giant disc. The
	# sleeve now follows the arm line (rot_z 0.092) from the
	# shoulder to just above the elbow, with a narrow cuff
	# (r 0.074, ~1.4x the arm) and an open end so the bare forearm
	# emerges cleanly. GLB left is +X.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var sleeve := _attach(skeleton, "upperarm_l" if left else "upperarm_r")
		var rot_z := 0.092 if left else -0.092
		_cylinder(sleeve, "FestivalHappiSleeveLeft" if left else "FestivalHappiSleeveRight", 0.065, 0.072, 0.30, Vector3(-side * 0.198, 1.25, 0.015), indigo, Vector3(0, 0, rot_z), false)
		_cylinder(sleeve, "FestivalHappiCuffLeft" if left else "FestivalHappiCuffRight", 0.074, 0.074, 0.035, Vector3(-side * 0.212, 1.101, 0.015), ivory, Vector3(0, 0, rot_z))
	# Hachimaki: ivory band around the forehead + gold knot and tails
	# at the back (-Z), on the head bone. Garment fix (2026-11-28):
	# the band sat at eye level (y 1.605) and read as a ring across
	# the eyes from the front — raised +0.03 onto the forehead.
	var band := _attach(skeleton, "head")
	_torus(band, "FestivalHachimaki", 0.088, 0.118, Vector3(0, 1.635, 0.03), ivory)
	_box(band, "FestivalHachimakiKnot", Vector3(0.05, 0.04, 0.03), Vector3(0, 1.63, -0.085), gold)
	_box(band, "FestivalHachimakiTailLeft", Vector3(0.025, 0.16, 0.01), Vector3(-0.02, 1.54, -0.095), ivory, Vector3(0.08, 0, 0.1))
	_box(band, "FestivalHachimakiTailRight", Vector3(0.025, 0.16, 0.01), Vector3(0.02, 1.54, -0.095), ivory, Vector3(0.08, 0, -0.1))
	# Dark indigo pants: thigh + shin tubes riding their own bones
	# (GLB left is +X, hence -side for the positions). The thigh
	# capsule is centred on the thigh segment's midpoint and sized
	# from the measured Body extents (thigh front z 0.119, calf back
	# z -0.064); a knee sphere covers the joint between the tubes.
	# The thigh is elliptical (0.12 wide, 0.16 deep), so its capsule
	# is squashed in X and stretched in Z — a plain circle grazes
	# the front of the thigh at the corners.
	for side in [-1.0, 1.0]:
		var left2: bool = side < 0.0
		var thigh := _attach(skeleton, "thigh_l" if left2 else "thigh_r")
		var thigh_cap := _capsule(thigh, "FestivalPantsThighLeft" if left2 else "FestivalPantsThighRight", 0.095, 0.44, Vector3(-side * 0.13, 0.711, 0.025), indigo_dark, Vector3(0, 0, 0.10 if left2 else -0.10))
		thigh_cap.scale = Vector3(0.8, 1.0, 1.3)
		var calf := _attach(skeleton, "calf_l" if left2 else "calf_r")
		_capsule(calf, "FestivalPantsShinLeft" if left2 else "FestivalPantsShinRight", 0.07, 0.42, Vector3(-side * 0.175, 0.288, 0.01), indigo_dark, Vector3(0, 0, 0.108 if left2 else -0.108))
		# Knee sphere, stretched in Z: the kneecap's outer-front corner
		# pokes past a plain sphere when the knee bends.
		_sphere(calf, "FestivalPantsKneeLeft" if left2 else "FestivalPantsKneeRight", 0.09, Vector3(-side * 0.151, 0.504, 0.027), indigo_dark, Vector3(1.0, 1.0, 1.2))
		var foot := _attach(skeleton, "foot_l" if left2 else "foot_r")
		_geta(foot, "Left" if left2 else "Right", -side * 0.198, 0.015, 0.11, 0.27, wood, ivory)
	# Seat: fills the crotch / inner-thigh gap between the two thigh
	# tubes below the robe hem (neither tube covers x near 0). Rides
	# spine_01 with the rest of the lower robe (was spine_03 — the
	# inspect lean swung it back off the crotch, see the coat
	# comment above); same dark indigo, so a swinging thigh passing
	# in front of it shows no seam.
	_box(lower, "FestivalPantsSeat", Vector3(0.16, 0.28, 0.22), Vector3(0, 0.64, 0.02), indigo_dark)

# ------------------------------------------------------------------ female
# GLB rest heights (baked female 1.601 m, loader scales to 1.68):
# pelvis 0.826, spine_03 1.051, neck 1.346, head 1.451,
# upperarm 1.263, lowerarm 1.092, thigh 0.815, calf 0.446, foot 0.068.

static func _build_female_glb(skeleton: Skeleton3D, variant := {}) -> void:
	# Kimono variant (Phase 4): `variant` overrides the robe
	# palette and drops the hem — an empty variant is the festival
	# yukata exactly as before.
	var robe_color: Color = variant.get("robe", SAKURA)
	var robe_deep_color: Color = variant.get("robe_deep", SAKURA_DEEP)
	var accent_color: Color = variant.get("accent", SAKURA_DEEP)
	var hem_drop := float(variant.get("hem_drop", 0.0))
	var hem_bottom := 0.52 - hem_drop
	var sakura := _mat(robe_color)
	var sakura_deep := _mat(robe_deep_color)
	var accent := _mat(accent_color)
	var indigo := _mat(INDIGO)
	var ivory := _mat(IVORY)
	var gold := _mat(GOLD, 0.5)
	var wood := _mat(WOOD)
	# Yukata robe: FOUR tapered segments that follow the body in
	# WIDTH and in DEPTH — a bodice (shoulders -> waist), a waist
	# that PINCHES, and a skirt that FLARES below the waist to the
	# knee — not one straight cone. The Body's belly front sits at
	# z 0.158 (measured), so the waist front cannot shrink — the
	# depth taper comes from the back pulling in plus a forward
	# shift (cz) at the waist: chest depth 0.374 -> waist 0.258
	# (0.69x) -> hem flare 0.456. Per-segment scale.z steps down
	# gradually (0.85 / 0.76 / 0.68); the skirt is 0.80, flaring
	# in depth as well as width so the strafe thigh swing clears
	# it (see the skirt comment below).
	var robe_parent := _attach(skeleton, "spine_03")
	# Garment fix (2026-11-28): the waist, skirt, hem and skirt
	# blossoms ride spine_01 (the hips), NOT spine_03. The inspect
	# emote rotates spine_03 +0.18, so every point BELOW its pivot
	# used to swing BACKWARD away from the pelvis, opening the
	# whole skirt front to bare thighs while the obi (spine_01)
	# stayed put (probe: skirt front +0.20 m back vs thighs).
	# On spine_01 nothing in the inspect moves them relative to
	# the pelvis, so the gap cannot open — same fix as the male
	# happi's lower segments.
	var hips := _attach(skeleton, "spine_01")
	var robe := _cylinder(robe_parent, "FestivalYukata", 0.22, 0.21, 0.12, Vector3(0, 1.32, 0.0), sakura)
	robe.scale.z = 0.85
	var mid := _cylinder(robe_parent, "FestivalYukataMid", 0.21, 0.195, 0.18, Vector3(0, 1.17, 0.015), sakura)
	mid.scale.z = 0.76
	var waist := _cylinder(hips, "FestivalYukataWaist", 0.195, 0.19, 0.16, Vector3(0, 1.00, 0.03), sakura)
	waist.scale.z = 0.68
	# Skirt flare (garment fix 2026-11-28): the strafe_left stride
	# swings the forward thigh out past the old 0.24 m hem (probe:
	# at seek 0.25 the thigh surface sits ~0.03 m radially past
	# the skirt cone at y 0.55-0.65, two bare strips through the
	# pink front). Bottom radius 0.24 -> 0.28 and scale.z 0.72 ->
	# 0.80 push the cone's front out ~0.03 m at thigh height while
	# the waist pinch (top radius 0.19) is untouched. Walk and
	# run were already clear; the wider hem keeps them clear.
	var yukata_skirt := _cylinder(hips, "FestivalYukataSkirt", 0.19, 0.28, 0.40 + hem_drop, Vector3(0, 0.72 - hem_drop * 0.5, 0.02), sakura)
	yukata_skirt.scale.z = 0.80
	var hem := _cylinder(hips, "FestivalYukataHem", 0.28, 0.285, 0.03, Vector3(0, hem_bottom, 0.02), sakura_deep)
	hem.scale.z = 0.80
	# Ivory under-robe peeking above the bodice neckline, and a V
	# collar that WRAPS the neck: an ivory ring at the neck base
	# plus two diagonal bands meeting at the neck and spreading
	# down the chest. The bands tilt back to follow the robe taper
	# and sit just proud of the bodice front (front z 0.173 at
	# y 1.24, so the bands sit at 0.178). Garment fix (2026-11-28):
	# the under-robe sat high across the lower face/neck (top
	# 1.44) — lowered 0.02 so it peeks, not crowds, the chin.
	_cylinder(robe_parent, "FestivalYukataUnder", 0.19, 0.185, 0.10, Vector3(0, 1.37, 0.0), ivory).scale.z = 0.85
	_torus(robe_parent, "FestivalYukataCollarRing", 0.065, 0.095, Vector3(0, 1.36, 0.0), ivory)
	_box(robe_parent, "FestivalYukataCollarLeft", Vector3(0.045, 0.30, 0.02), Vector3(-0.04, 1.24, 0.178), ivory, Vector3(0.10, 0, -0.33))
	_box(robe_parent, "FestivalYukataCollarRight", Vector3(0.045, 0.30, 0.02), Vector3(0.04, 1.24, 0.178), ivory, Vector3(0.10, 0, 0.33))
	# Blossoms on the robe cone (front +Z, back -Z). The skirt now
	# spans y 0.92 -> hem_bottom (r 0.19 -> 0.28, z 0.80, centre +0.02).
	# The blossoms ride the spine_01 attach with the skirt, and
	# their radii / z squash track the widened flare — otherwise
	# the cone would swallow them.
	_robe_flower(hips, "FestivalYukataFlowerFront", 0.75, 0.0, 0.19, 0.28, 0.92, hem_bottom, 0.80, ivory, 0.02)
	_robe_flower(hips, "FestivalYukataFlowerLeft", 0.85, -0.7, 0.19, 0.28, 0.92, hem_bottom, 0.80, accent, 0.02)
	_robe_flower(hips, "FestivalYukataFlowerRight", 0.72, 0.7, 0.19, 0.28, 0.92, hem_bottom, 0.80, accent, 0.02)
	_robe_flower(hips, "FestivalYukataFlowerBack", 0.80, PI, 0.19, 0.28, 0.92, hem_bottom, 0.80, ivory, 0.02)
	# Indigo obi that CINCHES the waist: radius 0.205, narrower
	# than the bust (0.22) above it and the skirt flare (0.24)
	# below it, so the waist reads pinched, not banded on. Its
	# depth (0.287) is narrower than the bust depth (0.374) and
	# the hip flare (0.346); it sits just proud of the narrowed
	# waist robe (front 0.159-0.163) at 0.177. Gold trim top +
	# bottom, and a real 3D back bow — two angled loops, a knot,
	# and two hanging tails — not a flat band. The bow moved in
	# with the narrowed waist (loops at -0.13, was -0.20) so it
	# sits on the obi back instead of floating behind it.
	var obi := _attach(skeleton, "spine_01")
	var band_mesh := _cylinder(obi, "FestivalObi", 0.205, 0.205, 0.14, Vector3(0, 1.02, 0.033), indigo)
	band_mesh.scale.z = 0.70
	_cylinder(obi, "FestivalObiTrimTop", 0.208, 0.208, 0.015, Vector3(0, 1.09, 0.033), gold).scale.z = 0.70
	_cylinder(obi, "FestivalObiTrimBottom", 0.208, 0.208, 0.015, Vector3(0, 0.95, 0.033), gold).scale.z = 0.70
	_box(obi, "FestivalObiBowLeft", Vector3(0.14, 0.11, 0.06), Vector3(-0.08, 1.03, -0.13), gold, Vector3(0.2, 0, 0.5))
	_box(obi, "FestivalObiBowRight", Vector3(0.14, 0.11, 0.06), Vector3(0.08, 1.03, -0.13), gold, Vector3(0.2, 0, -0.5))
	_sphere(obi, "FestivalObiKnot", 0.045, Vector3(0, 1.02, -0.135), gold)
	_box(obi, "FestivalObiBowTailLeft", Vector3(0.06, 0.26, 0.02), Vector3(-0.035, 0.86, -0.13), gold, Vector3(0.1, 0, 0.08))
	_box(obi, "FestivalObiBowTailRight", Vector3(0.06, 0.26, 0.02), Vector3(0.035, 0.86, -0.13), gold, Vector3(0.1, 0, -0.08))
	# Long kimono sleeves: slim TAPERED cylinders HANGING down the
	# arm, not sticking out sideways. Measured at idle the arm
	# hangs almost vertically (shoulder (0.154, 1.260) -> elbow
	# (0.181, 1.030) -> wrist (0.200, 0.825), 6.7 deg off
	# vertical), so the old 0.74 rad tilt was a wing — and its
	# wide ivory cuff (r 0.14) faced the side camera as a giant
	# disc. The sleeve is SPLIT at the elbow because the elbow
	# bends 12.8 deg at idle (more in walk): the upper sleeve
	# rides the upperarm bone, the lower sleeve + cuff ride the
	# lowerarm bone, so the forearm never pierces the cloth. Both
	# have a real sleeve opening (cap_bottom off) so the hand
	# shows through the narrow cuff (r 0.060). GLB left is +X.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var sleeve := _attach(skeleton, "upperarm_l" if left else "upperarm_r")
		var rot_z := 0.117 if left else -0.117
		_cylinder(sleeve, "FestivalYukataSleeveLeft" if left else "FestivalYukataSleeveRight", 0.062, 0.070, 0.24, Vector3(-side * 0.167, 1.145, 0.021), sakura, Vector3(0, 0, rot_z), false)
		var lower := _attach(skeleton, "lowerarm_l" if left else "lowerarm_r")
		var low_rot := Vector3(-0.226, 0, rot_z)
		_cylinder(lower, "FestivalYukataSleeveLowLeft" if left else "FestivalYukataSleeveLowRight", 0.070, 0.058, 0.22, Vector3(-side * 0.190, 0.928, 0.046), sakura, low_rot, false)
		_cylinder(lower, "FestivalYukataCuffLeft" if left else "FestivalYukataCuffRight", 0.060, 0.060, 0.04, Vector3(-side * 0.200, 0.819, 0.071), ivory, low_rot)
	# Kanzashi: gold pin + pink blossom at the side of the head.
	var pin := _attach(skeleton, "head")
	_cylinder(pin, "FestivalKanzashiPin", 0.008, 0.008, 0.16, Vector3(0.10, 1.48, 0.02), gold, Vector3(PI / 2.0, 0, 0))
	for k in range(5):
		var a := TAU * float(k) / 5.0
		_sphere(pin, "FestivalKanzashiPetal%d" % (k + 1), 0.018, Vector3(0.105, 1.48 + 0.035 * sin(a), 0.02 + 0.035 * cos(a)), sakura, Vector3(1.0, 1.0, 0.5))
	_sphere(pin, "FestivalKanzashiCenter", 0.012, Vector3(0.105, 1.48, 0.02), gold)
	# Geta sandals on the feet (GLB left is +X, hence -side).
	for side in [-1.0, 1.0]:
		var left2: bool = side < 0.0
		var foot := _attach(skeleton, "foot_l" if left2 else "foot_r")
		_geta(foot, "Left" if left2 else "Right", -side * 0.165, 0.030, 0.10, 0.24, wood, ivory)
