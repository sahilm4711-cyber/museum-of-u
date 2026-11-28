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
## Leg poke-through: the male happi ends at mid-thigh over dark
## indigo pants (same dark family as the coat, so any graze at the
## run stride's peak is invisible); the female yukata ends just
## above the knee (knee-length festival yukata, as worn for
## bon-odori dancing) with a wide 0.60 m flare — the measured thigh
## swing is 30 deg in walk / 52 deg in run, and the flare clears it
## in walk with only a few millimetres of graze at the run peak.
## Sleeves end just above the elbow (rolled-up festival style), so
## the bending forearm never pierces them.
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

# Original CharacterCreator garment meshes, by gender. Hidden when
# the festival clothes go on (the Body / hair / face meshes stay).
const MALE_CLOTH := ["Cloth_jacket", "Cloth_tshirt", "Cloth_jeans", "Cloth_shoes", "Cloth_briefs"]
const FEMALE_CLOTH := ["Cloth_dress", "Cloth_shoes", "Cloth_bra", "Cloth_panties"]

## Dress a GLB avatar in festival wear. Call once, after the loader
## has normalised the model and started "idle" (the bone rest poses
## are what the offsets are computed from). Sets the
## "festival_clothes" meta on the wrapper, which show_all_parts uses
## to keep the original garments hidden.
static func apply_to_glb_avatar(wrapper: Node3D, model: Node3D, gender: String) -> void:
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
	if gender == "female":
		_build_female_glb(skeleton)
	else:
		_build_male_glb(skeleton)
	wrapper.set_meta("festival_clothes", true)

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

static func _cylinder(parent: Node3D, node_name: String, top_radius: float, bottom_radius: float, height: float, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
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
static func _robe_flower(parent: Node3D, node_name: String, y: float, angle: float, r_top: float, r_bottom: float, y_top: float, y_bottom: float, z_scale: float, material: Material) -> void:
	var t := clampf((y_top - y) / maxf(y_top - y_bottom, 0.001), 0.0, 1.0)
	var r := lerpf(r_top, r_bottom, t) * 1.0
	var pos := Vector3(r * sin(angle), y, r * cos(angle) * z_scale)
	_sphere(parent, node_name, 0.02, pos, material, Vector3(1.0, 1.0, 0.45))

## A wooden geta sandal under one foot (GLB skeleton space, front is
## +Z): flat sole at floor level, two ivory thong straps rising to
## the instep. `foot_x` is the foot bone's X, `foot_z` its Z.
static func _geta(parent: Node3D, side_name: String, foot_x: float, foot_z: float, sole_w: float, sole_len: float, wood: Material, ivory: Material) -> void:
	_box(parent, "FestivalGeta%s" % side_name, Vector3(sole_w, 0.03, sole_len), Vector3(foot_x, 0.018, foot_z + 0.06), wood)
	for side in [-1.0, 1.0]:
		_box(parent, "FestivalGeta%sStrap%s" % [side_name, "Left" if side < 0.0 else "Right"], Vector3(0.014, 0.008, 0.13), Vector3(foot_x + side * 0.025, 0.05, foot_z + 0.09), ivory, Vector3(-0.5, 0, 0))

# -------------------------------------------------------------------- male
# GLB rest heights (baked male 1.753 m, loader scales to 1.78):
# pelvis 0.923, spine_03 1.140, neck 1.482, head 1.579,
# upperarm 1.379, lowerarm 1.189, thigh 0.918, calf 0.504, foot 0.071.

static func _build_male_glb(skeleton: Skeleton3D) -> void:
	var indigo := _mat(INDIGO)
	var indigo_dark := _mat(INDIGO_DARK)
	var indigo_deep := _mat(INDIGO_DEEP)
	var ivory := _mat(IVORY)
	var gold := _mat(GOLD, 0.5)
	var wood := _mat(WOOD)
	# Happi coat: tapered, mid-thigh length, on the chest bone. Top
	# radius 0.26: the Body chest front reaches z 0.146 (measured),
	# and the robe curves back at off-centre X, so the front must
	# clear it across the whole chest, not just on the centre line.
	# The hem sits at 0.62 so the robe covers the crotch and inner
	# thighs, which the separate thigh tubes cannot cover.
	var coat := _attach(skeleton, "spine_03")
	var robe := _cylinder(coat, "FestivalHappi", 0.26, 0.27, 0.85, Vector3(0, 1.045, -0.01), indigo)
	robe.scale.z = 0.62
	_cylinder(coat, "FestivalHappiHem", 0.28, 0.28, 0.035, Vector3(0, 0.64, -0.01), gold).scale.z = 0.62
	# Left-over-right front wrap + ivory V collar + white crest discs.
	# All sit just proud of the robe front (r(y) * 0.62 at their height).
	_box(coat, "FestivalHappiWrap", Vector3(0.14, 0.42, 0.015), Vector3(-0.02, 1.20, 0.166), indigo_deep, Vector3(0, 0, 0.12))
	_box(coat, "FestivalHappiCollarLeft", Vector3(0.05, 0.22, 0.015), Vector3(-0.05, 1.38, 0.165), ivory, Vector3(0, 0, 0.35))
	_box(coat, "FestivalHappiCollarRight", Vector3(0.05, 0.22, 0.015), Vector3(0.05, 1.38, 0.165), ivory, Vector3(0, 0, -0.35))
	_cylinder(coat, "FestivalHappiCrestLeft", 0.028, 0.028, 0.012, Vector3(-0.10, 1.30, 0.153), ivory, Vector3(PI / 2.0, 0, 0))
	_cylinder(coat, "FestivalHappiCrestRight", 0.028, 0.028, 0.012, Vector3(0.10, 1.30, 0.153), ivory, Vector3(PI / 2.0, 0, 0))
	_cylinder(coat, "FestivalHappiCrestBack", 0.028, 0.028, 0.012, Vector3(0, 1.30, -0.166), ivory, Vector3(PI / 2.0, 0, 0))
	# Wide short happi sleeves on the upper arms (GLB space: the
	# character faces +Z, so the LEFT arm is at +X — hence -side).
	# The arm hangs down-outward: rotation.z +0.72 left, -0.72 right.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var sleeve := _attach(skeleton, "upperarm_l" if left else "upperarm_r")
		var cx: float = -side * 0.21
		var rot_z := 0.72 if left else -0.72
		_cylinder(sleeve, "FestivalHappiSleeveLeft" if left else "FestivalHappiSleeveRight", 0.085, 0.115, 0.26, Vector3(cx, 1.35, 0.018), indigo, Vector3(0, 0, rot_z))
		_cylinder(sleeve, "FestivalHappiCuffLeft" if left else "FestivalHappiCuffRight", 0.118, 0.118, 0.03, Vector3(cx - side * 0.086, 1.252, 0.018), ivory, Vector3(0, 0, rot_z))
	# Hachimaki: ivory band around the forehead + gold knot and tails
	# at the back (-Z), on the head bone.
	var band := _attach(skeleton, "head")
	_torus(band, "FestivalHachimaki", 0.088, 0.118, Vector3(0, 1.605, 0.03), ivory)
	_box(band, "FestivalHachimakiKnot", Vector3(0.05, 0.04, 0.03), Vector3(0, 1.60, -0.085), gold)
	_box(band, "FestivalHachimakiTailLeft", Vector3(0.025, 0.16, 0.01), Vector3(-0.02, 1.51, -0.095), ivory, Vector3(0.08, 0, 0.1))
	_box(band, "FestivalHachimakiTailRight", Vector3(0.025, 0.16, 0.01), Vector3(0.02, 1.51, -0.095), ivory, Vector3(0.08, 0, -0.1))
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
	# the chest bone with the robe; same dark indigo, so a swinging
	# thigh passing in front of it shows no seam.
	_box(_attach(skeleton, "spine_03"), "FestivalPantsSeat", Vector3(0.16, 0.28, 0.22), Vector3(0, 0.64, 0.02), indigo_dark)

# ------------------------------------------------------------------ female
# GLB rest heights (baked female 1.601 m, loader scales to 1.68):
# pelvis 0.826, spine_03 1.051, neck 1.346, head 1.451,
# upperarm 1.263, lowerarm 1.092, thigh 0.815, calf 0.446, foot 0.068.

static func _build_female_glb(skeleton: Skeleton3D) -> void:
	var sakura := _mat(SAKURA)
	var sakura_deep := _mat(SAKURA_DEEP)
	var indigo := _mat(INDIGO)
	var ivory := _mat(IVORY)
	var gold := _mat(GOLD, 0.5)
	var wood := _mat(WOOD)
	# Yukata robe: tapered, knee-length, wide flare, on the chest bone.
	# Top radius 0.21: the Body bust front reaches z 0.158 (measured),
	# so the robe front (0.21 * 0.8 = 0.168 at the top) must clear it.
	var robe_parent := _attach(skeleton, "spine_03")
	var robe := _cylinder(robe_parent, "FestivalYukata", 0.21, 0.30, 0.78, Vector3(0, 0.99, 0.0), sakura)
	robe.scale.z = 0.8
	# Ivory V collar over a deep-pink under-layer at the front (+Z),
	# both just proud of the robe front (r(y) * 0.8 at their height).
	_box(robe_parent, "FestivalYukataUnder", Vector3(0.10, 0.20, 0.012), Vector3(0, 1.30, 0.176), sakura_deep)
	_box(robe_parent, "FestivalYukataCollarLeft", Vector3(0.045, 0.24, 0.015), Vector3(-0.045, 1.28, 0.176), ivory, Vector3(0, 0, 0.35))
	_box(robe_parent, "FestivalYukataCollarRight", Vector3(0.045, 0.24, 0.015), Vector3(0.045, 1.28, 0.176), ivory, Vector3(0, 0, -0.35))
	# Blossoms on the robe cone (front +Z, back -Z).
	_robe_flower(robe_parent, "FestivalYukataFlowerFront", 0.75, 0.0, 0.21, 0.30, 1.38, 0.60, 0.8, ivory)
	_robe_flower(robe_parent, "FestivalYukataFlowerLeft", 0.85, -0.7, 0.21, 0.30, 1.38, 0.60, 0.8, sakura_deep)
	_robe_flower(robe_parent, "FestivalYukataFlowerRight", 0.72, 0.7, 0.21, 0.30, 1.38, 0.60, 0.8, sakura_deep)
	_robe_flower(robe_parent, "FestivalYukataFlowerBack", 0.80, PI, 0.21, 0.30, 1.38, 0.60, 0.8, ivory)
	# Indigo obi with gold trim + big back bow, on the waist bone.
	# It must be WIDER than the robe at the waist (robe r 0.254 at
	# y 1.00), or it hides inside the robe. Bow + knot sit outside
	# the obi band's back face.
	var obi := _attach(skeleton, "spine_01")
	var band_mesh := _cylinder(obi, "FestivalObi", 0.27, 0.27, 0.13, Vector3(0, 1.00, 0.0), indigo)
	band_mesh.scale.z = 0.78
	_cylinder(obi, "FestivalObiTrimTop", 0.273, 0.273, 0.02, Vector3(0, 1.065, 0.0), gold).scale.z = 0.78
	_cylinder(obi, "FestivalObiTrimBottom", 0.273, 0.273, 0.02, Vector3(0, 0.935, 0.0), gold).scale.z = 0.78
	_box(obi, "FestivalObiBowLeft", Vector3(0.09, 0.07, 0.03), Vector3(-0.06, 1.00, -0.225), gold, Vector3(0, 0, 0.5))
	_box(obi, "FestivalObiBowRight", Vector3(0.09, 0.07, 0.03), Vector3(0.06, 1.00, -0.225), gold, Vector3(0, 0, -0.5))
	_sphere(obi, "FestivalObiKnot", 0.03, Vector3(0, 1.00, -0.23), gold)
	# Wide kimono sleeves on the upper arms, ending above the elbow
	# (GLB left is +X, hence -side for the positions).
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var sleeve := _attach(skeleton, "upperarm_l" if left else "upperarm_r")
		var rot_z := 0.74 if left else -0.74
		_cylinder(sleeve, "FestivalYukataSleeveLeft" if left else "FestivalYukataSleeveRight", 0.085, 0.13, 0.30, Vector3(-side * 0.235, 1.175, 0.021), sakura, Vector3(0, 0, rot_z))
		_cylinder(sleeve, "FestivalYukataCuffLeft" if left else "FestivalYukataCuffRight", 0.132, 0.132, 0.03, Vector3(-side * 0.337, 1.065, 0.021), ivory, Vector3(0, 0, rot_z))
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
