extends RefCounted
## Builds the visible visitor avatar for the player.
##
## The museum is third-person by default (PUBG-style), so the avatar is the
## character you see and control from behind; press V for the first-person
## view, where the avatar is the body you see when you look down.
## The same builder makes the companion: the visitor you did NOT pick,
## standing at the entrance.
##
## Two sources, in order:
##   1. A real exported model, if one is present in the project at
##      res://assets/models/characters/<gender>.glb (or .gltf / .obj).
##      The CharacterCreator CC0 rigs (male.glb / female.glb) live there:
##      53-bone skeletons with idle/walk/run clips, so the GLB driver
##      (scripts/player/glb_character.gd) animates them. Drop a model
##      there before exporting the game and it is used instead of the
##      built-in model. See docs/CHARACTER_AND_MAP.md and
##      docs/GLB_CHARACTERS.md.
##   2. Otherwise a built-in detailed character assembled from primitives
##      (no binary assets needed, so this works in every build).
## Legs and arms hang from pivot nodes at the hip / shoulder, so the
## walk cycle (scripts/player/walk_cycle.gd) can swing them step by step.
## The right arm also carries a "HandAnchor" at the hand, where a taken
## photo frame is held. Mesh names are unchanged, so the first-person
## hide / show helpers keep working.
##
## Detail level (v5): both characters have a real face (eyes with white,
## iris and pupil, eyebrows, nose with tip, ears, lips), styled hair,
## segmented limbs (thigh + knee + shin, upper arm + elbow + forearm),
## hands with four fingers and a thumb, wooden geta sandals, a neck,
## and a tapered torso with outfit details (male: indigo happi coat
## with ivory V collar, white crest discs, gold hem and hachimaki;
## female: sakura yukata with floral blossoms, indigo obi with a gold
## back bow, wide kimono sleeves and a kanzashi hair pin — festival
## wear, see festival_clothes.gd; both wear wooden geta). All face
## parts are named "Head..." and all hair parts "Hair...", so
## hide_first_person_parts still hides exactly the head and hair in
## first-person view.
##
## Proportions (v6): rebuilt to a realistic 7.5-head human canon
## (PUBG-like silhouette). Heads are ovals, not balls (width ~0.75x
## height); torsos are elliptical (depth ~0.6x width) with separate
## chest / waist / hip segments; hip joints sit at 50% of height with
## knees at mid-leg; shoulder joints are ~2 head-heights apart; arms
## reach mid-thigh. Heights are unchanged (male 1.78 m, female 1.68 m)
## and every pivot / node name the player, walk cycle and emotes use is
## kept, so movement, emotes and the K take-frame keep working.
const MALE_HEIGHT := 1.78
const FEMALE_HEIGHT := 1.68
const MODEL_DIRS := ["res://assets/models/characters/"]
const FestivalClothes = preload("res://scripts/player/festival_clothes.gd")

## `outfit` is "" (read Settings "character.outfit": "modern" /
## "festival" / "kimono", default "festival") or one of those three
## values explicitly — the tests pass it explicitly so they do not
## depend on the settings autoload. GLB avatars are dressed per the
## outfit; the GDScript fallback characters ALWAYS wear festival
## wear (their happi / yukata are built into _build_male /
## _build_female and there is no second fallback outfit — see
## _setup_glb_avatar).
static func build_avatar(gender: String, outfit := "") -> Node3D:
	var want_outfit := outfit if outfit != "" else _outfit_setting()
	var imported := _load_exported(gender, want_outfit)
	if imported != null:
		return imported
	var avatar := Node3D.new()
	avatar.name = "Avatar"
	if gender == "female":
		_build_female(avatar)
	else:
		_build_male(avatar)
	return avatar

## The outfit from Settings, sanitised to a known value. The
## GameSettings static defaults carry the schema default
## ("festival") even before the autoload's _ready runs, so this is
## safe from bare SceneTree tests too.
static func _outfit_setting() -> String:
	var v := str(GameSettings.value("character.outfit"))
	return v if v in ["modern", "festival", "kimono"] else "festival"

## Hide the parts that would sit inside the first-person camera (head and
## hair) while keeping the body visible when the player looks down.
## GLB characters also hide their separate face parts (eyes, brows,
## lashes, teeth, tongue); the Body mesh's head is collapsed by the GLB
## driver, which reads the "fpp_head_hidden" meta set here.
static func hide_first_person_parts(avatar: Node3D) -> void:
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		var lowered := node.name.to_lower()
		if "head" in lowered or "hair" in lowered or "eye" in lowered or "brow" in lowered or "lash" in lowered or "teeth" in lowered or "tongue" in lowered:
			node.visible = false
	avatar.set_meta("fpp_head_hidden", true)

## Show every part again (third-person view: the whole character is visible).
## Festival avatars keep their original Cloth_* garments hidden —
## otherwise the jacket / jeans / dress would come back over the
## happi / yukata.
static func show_all_parts(avatar: Node3D) -> void:
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		node.visible = true
	if avatar.has_meta("fpp_head_hidden"):
		avatar.remove_meta("fpp_head_hidden")
	if FestivalClothes.is_festival_avatar(avatar):
		for node in avatar.find_children("*", "MeshInstance3D", true, false):
			if String(node.name).begins_with("Cloth_"):
				node.visible = false

## Turn shadow casting on or off for every mesh of an avatar. Off in
## third-person, so the head — which sits where the flashlight is — cannot
## block the flashlight beam.
static func set_cast_shadows(avatar: Node3D, enabled: bool) -> void:
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _load_exported(gender: String, outfit := "festival") -> Node3D:
	for directory in MODEL_DIRS:
		for extension in ["glb", "gltf", "obj"]:
			var path := "%s%s.%s" % [directory, gender, extension]
			if not ResourceLoader.exists(path):
				continue
			var packed := load(path)
			if not (packed is PackedScene):
				continue
			var model := (packed as PackedScene).instantiate() as Node3D
			if model == null:
				continue
			var wrapper := Node3D.new()
			wrapper.name = "Avatar"
			var inner := Node3D.new()
			inner.name = "Model"
			wrapper.add_child(inner)
			inner.add_child(model)
			_normalize_imported(inner, model, MALE_HEIGHT if gender == "male" else FEMALE_HEIGHT)
			_setup_glb_avatar(wrapper, inner, model, gender, outfit)
			return wrapper
	return null

## GLB-only setup, run once when an imported model is loaded. Built
## characters never reach this (they have no Skeleton3D).
##   - CharacterCreator / MakeHuman rigs face +Z; the game expects -Z
##     forward, so the model is turned around (detected by a "pelvis"
##     bone — the CC rig signature).
##   - The looping clips are set to LOOP_LINEAR (the GLB stores them as
##     LOOP_NONE) and "idle" starts, so the character-select preview and
##     the companion are alive from the first frame.
##   - A plain Node3D "HandAnchor" is added to the avatar; the GLB
##     driver positions it every physics frame from the hand bone's
##     global position and the skeleton's global basis, so a taken
##     frame hangs straight below the hand and, with the usual
##     (0, PI, 0) frame rotation, faces the player — the same placement
##     the built characters use. (A BoneAttachment3D was tried first and
##     rejected: its own transform is ignored in this Godot build, so
##     the frame ended up above and behind the hand.)
##   - Outfit (Phase 4, Settings "character.outfit"): "modern"
##     skips the festival dressing entirely, so the original
##     CharacterCreator garments show; "festival" applies
##     FestivalClothes as before; "kimono" applies the kimono
##     variant (longer hem, different palette). The outfit applies
##     when the avatar is (re)built — changing the setting live
##     does NOT re-dress the current avatar; re-pick the character
##     (HUD CHARACTER button -> player.switch_character) to apply
##     it. The fallback (pivot) characters are NOT re-dressed:
##     they always wear festival wear.
static func _setup_glb_avatar(wrapper: Node3D, inner: Node3D, model: Node3D, gender: String, outfit := "festival") -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if skeleton.find_bone("pelvis") >= 0 and skeleton.find_bone("Root") >= 0:
		inner.rotation.y = PI
	if player != null:
		for clip_name in ["idle", "idle_breathe", "idle_fidget", "idle_look", "walk", "walk_back", "run", "strafe_left", "strafe_right"]:
			var anim := player.get_animation(clip_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
		if player.has_animation("idle"):
			player.play("idle")
	# Festival (matsuri) clothes: the original Cloth_* meshes are
	# hidden and GDScript-built happi / yukata pieces are attached to
	# the skeleton bones (see festival_clothes.gd).
	match outfit:
		"modern":
			# Original GLB garments stay visible: nothing hidden,
			# no Festival pieces, no "festival_clothes" meta (so
			# show_all_parts leaves the garments alone).
			wrapper.set_meta("character_outfit", "modern")
		"kimono":
			FestivalClothes.apply_to_glb_avatar(wrapper, model, gender, "kimono")
		_:
			FestivalClothes.apply_to_glb_avatar(wrapper, model, gender, "festival")
	# A HandAnchor (plain Node3D) where a taken photo frame is held.
	# It is NOT a BoneAttachment3D: in this Godot build the attachment's
	# own transform is ignored — its global basis is always the hand
	# bone's current pose, so a frame placed at (0, -0.22, 0) ends up
	# above and behind the hand instead of below it (verified by probe).
	# The GLB driver (glb_character.gd) positions this anchor every
	# physics frame from the hand bone's global position and the
	# skeleton's global basis, so the frame hangs straight below the
	# hand and faces the player — the same placement the built
	# characters use. The driver only runs for the player's avatar;
	# the companion and the preview never hold a frame, so their
	# anchors staying at the avatar origin is fine.
	var anchor := Node3D.new()
	anchor.name = "HandAnchor"
	wrapper.add_child(anchor)

## Scale an imported model to the right height and put its feet on y = 0,
## centred on the player, whatever origin/scale the export used.
static func _normalize_imported(inner: Node3D, model: Node3D, target_height: float) -> void:
	var box := _aabb_walk(model, Transform3D.IDENTITY)
	if box.size.y < 0.01:
		return
	var scale := target_height / box.size.y
	inner.scale = Vector3.ONE * scale
	inner.position = Vector3(
		-(box.position.x + box.size.x * 0.5) * scale,
		-box.position.y * scale,
		-(box.position.z + box.size.z * 0.5) * scale)

static func _aabb_walk(node: Node3D, parent_xform: Transform3D) -> AABB:
	var result := AABB()
	var have := false
	var local_xform := parent_xform * node.transform
	if node is MeshInstance3D:
		var box := _vertex_aabb(node as MeshInstance3D)
		if box.size.length_squared() > 0.0:
			result = local_xform * box
			have = true
	for child in node.get_children():
		if child is Node3D:
			var child_box := _aabb_walk(child, local_xform)
			if child_box.size.length_squared() > 0.0:
				result = child_box if not have else result.merge(child_box)
				have = true
	return result

## The true vertex AABB of a mesh, in the mesh's local space.
## mesh.get_aabb() is NOT used: for a mesh with blend shapes (morph
## targets) it includes the blend-shape extremes, so a 1.66 m body
## measured 2.37 m tall and would have been scaled far too small.
## Reading the vertex arrays gives the baked shape's real extent.
static func _vertex_aabb(instance: MeshInstance3D) -> AABB:
	var mesh := instance.mesh
	if mesh == null:
		return AABB()
	var result := AABB()
	var have := false
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		if arrays == null or arrays.size() <= Mesh.ARRAY_VERTEX:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts:
			if not have:
				result = AABB(v, Vector3.ZERO)
				have = true
			else:
				result = result.expand(v)
	return result

# ---------------------------------------------------------------- primitives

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

static func _box_rot(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, material: Material, rot: Vector3) -> MeshInstance3D:
	var part := _box(parent, node_name, size, pos, material)
	part.rotation = rot
	return part

static func _capsule(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, material: Material, scale_x := 1.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	part.scale.x = scale_x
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

static func _sphere_scaled(parent: Node3D, node_name: String, radius: float, pos: Vector3, material: Material, scl: Vector3) -> MeshInstance3D:
	var part := _sphere(parent, node_name, radius, pos, material)
	part.scale = scl
	return part

static func _cylinder(parent: Node3D, node_name: String, top_radius: float, bottom_radius: float, height: float, pos: Vector3, material: Material, cap_bottom := true) -> MeshInstance3D:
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

## A joint pivot (hip or shoulder). Children are positioned relative to
## it; rotating the pivot swings the whole limb. `tilt_z` is the resting
## outward tilt of the limb. The base height is stored for the walk
## cycle's foot lift.
static func _pivot(parent: Node3D, node_name: String, pos: Vector3, tilt_z := 0.0) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	pivot.rotation.z = tilt_z
	pivot.set_meta("base_y", pos.y)
	parent.add_child(pivot)
	return pivot

## A thin cloth-fold strip lying on a tapered elliptical body part: it
## is placed on the surface at `angle` radians from the front (-Z) and
## rotated to face outwards, so it reads as a fold instead of floating.
## `rx` / `rz` are the body's half-width / half-depth at that height.
static func _strip(parent: Node3D, node_name: String, size: Vector3, rx: float, rz: float, y: float, angle: float, material: Material) -> MeshInstance3D:
	var part := _box(parent, node_name, size, Vector3(rx * sin(angle), y, -rz * cos(angle)), material)
	part.rotation.y = PI - angle
	return part

# ---------------------------------------------------------------------- face

## Z of the head surface at horizontal offset `x` and vertical offset
## `dy` from the head centre, for an ellipsoidal head with half-axes
## `rx` / `ry` / `rz`. Faces look towards -Z.
static func _front_z(rx: float, ry: float, rz: float, x: float, dy: float) -> float:
	var v := 1.0 - (x / rx) * (x / rx) - (dy / ry) * (dy / ry)
	if v < 0.0001:
		v = 0.0001
	return -rz * sqrt(v)

## A full face: eyes (white + iris + pupil), eyebrows, nose with tip,
## ears, and lips. Every part is named "Head..." so the first-person
## hide logic (name contains "head") hides the whole face with the head.
static func _face_detailed(parent: Node3D, head_y: float, head_rx: float, head_ry: float, head_rz: float, eye_dx: float, skin: Material, iris_color: Color, lip_color: Color, brow_h: float) -> void:
	var eye_y := head_y + 0.01
	var z_eye := _front_z(head_rx, head_ry, head_rz, eye_dx, 0.01)
	var z_brow := _front_z(head_rx, head_ry, head_rz, eye_dx, 0.044)
	var z_nose := _front_z(head_rx, head_ry, head_rz, 0.0, -0.018)
	var z_lip := _front_z(head_rx, head_ry, head_rz, 0.0, -0.058)
	var white := _mat(Color(0.96, 0.96, 0.94), 0.35)
	var iris := _mat(iris_color, 0.35)
	var dark := _mat(Color(0.05, 0.04, 0.03), 0.4)
	var lips := _mat(lip_color, 0.55)
	var brow_w := eye_dx * 1.15
	for side in [-1.0, 1.0]:
		var x: float = side * eye_dx
		var left: bool = side < 0.0
		_sphere(parent, "HeadEyeWhiteLeft" if left else "HeadEyeWhiteRight", 0.014, Vector3(x, eye_y, z_eye + 0.008), white)
		_sphere(parent, "HeadEyeIrisLeft" if left else "HeadEyeIrisRight", 0.009, Vector3(x, eye_y, z_eye - 0.002), iris)
		_sphere(parent, "HeadEyePupilLeft" if left else "HeadEyePupilRight", 0.0045, Vector3(x, eye_y, z_eye - 0.008), dark)
		var brow := _box(parent, "HeadBrowLeft" if left else "HeadBrowRight", Vector3(brow_w, brow_h, 0.012), Vector3(x, eye_y + 0.034, z_brow + 0.002), dark)
		brow.rotation.z = 0.12 * side
		_sphere_scaled(parent, "HeadEarLeft" if left else "HeadEarRight", 0.028, Vector3(side * head_rx * 0.97, head_y, 0), skin, Vector3(0.4, 1.0, 0.7))
	# Nose: bridge + tip.
	_box(parent, "HeadNose", Vector3(0.022, 0.035, 0.02), Vector3(0, head_y - 0.018, z_nose + 0.002), skin)
	_sphere(parent, "HeadNoseTip", 0.012, Vector3(0, head_y - 0.035, z_nose - 0.006), skin)
	# Lips: upper lip + lower lip.
	_box(parent, "HeadLips", Vector3(0.052, 0.012, 0.012), Vector3(0, head_y - 0.058, z_lip + 0.001), lips)
	_box(parent, "HeadLipLower", Vector3(0.04, 0.008, 0.01), Vector3(0, head_y - 0.07, z_lip + 0.004), lips)

# ---------------------------------------------------------------------- hands

## A hand with a palm, four separate fingers and a thumb. `side` is -1
## for the left hand, +1 for the right; the thumb sits on the outer side.
static func _hand(pivot: Node3D, side: float, palm_pos: Vector3, palm_size: Vector3, skin: Material, hand_name: String) -> void:
	_box(pivot, hand_name, palm_size, palm_pos, skin)
	var finger_w := 0.014 if palm_size.x > 0.065 else 0.012
	var finger_h := 0.055 if palm_size.x > 0.065 else 0.05
	var finger_y := palm_pos.y - palm_size.y * 0.5 - finger_h * 0.5 + 0.005
	for i in range(4):
		var fx := palm_pos.x + (float(i) - 1.5) * (palm_size.x * 0.26)
		_box(pivot, "%sFinger%d" % [hand_name, i + 1], Vector3(finger_w, finger_h, 0.016), Vector3(fx, finger_y, palm_pos.z), skin)
	var thumb := _box(pivot, "%sThumb" % hand_name, Vector3(0.014, 0.04, 0.016), Vector3(palm_pos.x + side * (palm_size.x * 0.5 + 0.012), palm_pos.y - 0.01, palm_pos.z - 0.005), skin)
	thumb.rotation.z = 0.45 * side

# ------------------------------------------------------------------- male

static func _build_male(avatar: Node3D) -> void:
	# Festival (matsuri) wear: indigo happi coat + ivory hachimaki +
	# dark indigo pants + wooden geta (see festival_clothes.gd).
	var skin := _mat(Color(0.76, 0.55, 0.38))
	var hair_mat := _mat(Color(0.12, 0.09, 0.07), 0.9)
	var indigo := _mat(FestivalClothes.INDIGO)
	var indigo_dark := _mat(FestivalClothes.INDIGO_DARK)
	var indigo_deep := _mat(FestivalClothes.INDIGO_DEEP)
	var ivory := _mat(FestivalClothes.IVORY)
	var gold := _mat(FestivalClothes.GOLD, 0.5)
	var wood := _mat(FestivalClothes.WOOD)
	# v6 proportions (1.78 m, 7.5-head canon): hip joints at 0.89 m
	# (legs = 50% of height), knees at mid-leg, shoulder joints at
	# 1.46 m and 0.45 m apart, arms reaching mid-thigh.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var hip := _pivot(avatar, "LegLeftPivot" if left else "LegRightPivot", Vector3(side * 0.088, 0.89, 0))
		_capsule(hip, "LegLeftThigh" if left else "LegRightThigh", 0.068, 0.44, Vector3(0, -0.22, 0), indigo_dark)
		_sphere(hip, "LegLeftKnee" if left else "LegRightKnee", 0.06, Vector3(0, -0.445, 0), indigo_dark)
		_capsule(hip, "LegLeftShin" if left else "LegRightShin", 0.052, 0.40, Vector3(0, -0.645, 0), indigo_dark)
		# Wooden geta: sole riding on two wooden teeth (ha) so it
		# reads as a sandal, not a flat slipper, + ivory thongs.
		# The sole sits 0.015 m up on the teeth; the teeth bottoms
		# are the lowest point (y 0), so the height is unchanged.
		_box(hip, "FestivalGetaLeft" if left else "FestivalGetaRight", Vector3(0.11, 0.03, 0.28), Vector3(0, -0.86, -0.035), wood)
		_box(hip, "FestivalGetaLeftToothFront" if left else "FestivalGetaRightToothFront", Vector3(0.05, 0.015, 0.05), Vector3(0, -0.8825, -0.125), wood)
		_box(hip, "FestivalGetaLeftToothBack" if left else "FestivalGetaRightToothBack", Vector3(0.05, 0.015, 0.05), Vector3(0, -0.8825, 0.055), wood)
		_box_rot(hip, "FestivalGetaLeftStrapLeft" if left else "FestivalGetaRightStrapLeft", Vector3(0.014, 0.008, 0.13), Vector3(-0.025, -0.83, -0.10), ivory, Vector3(-0.5, 0, 0))
		_box_rot(hip, "FestivalGetaLeftStrapRight" if left else "FestivalGetaRightStrapRight", Vector3(0.014, 0.008, 0.13), Vector3(0.025, -0.83, -0.10), ivory, Vector3(-0.5, 0, 0))
	# Hips under the happi, and the happi coat itself: FOUR tapered,
	# elliptical segments (chest -> waist -> flared hip hem) that
	# follow the body's real taper in WIDTH and in DEPTH, not one
	# straight tube. Chest depth 0.353 -> waist 0.256 (0.73x) ->
	# hem flare 0.310. Built characters face -Z, so the front is
	# -Z (collar / wrap / crests sit on the -Z side, the back
	# crest on +Z).
	_box(avatar, "Hips", Vector3(0.36, 0.16, 0.22), Vector3(0, 0.98, 0), indigo_dark)
	var happi := _cylinder(avatar, "FestivalHappi", 0.245, 0.235, 0.11, Vector3(0, 1.415, 0), indigo)
	happi.scale.z = 0.72
	var happi_mid := _cylinder(avatar, "FestivalHappiMid", 0.235, 0.215, 0.17, Vector3(0, 1.275, 0), indigo)
	happi_mid.scale.z = 0.68
	var happi_waist := _cylinder(avatar, "FestivalHappiWaist", 0.215, 0.20, 0.17, Vector3(0, 1.105, 0), indigo)
	happi_waist.scale.z = 0.64
	var happi_skirt := _cylinder(avatar, "FestivalHappiSkirt", 0.20, 0.235, 0.22, Vector3(0, 0.91, 0), indigo)
	happi_skirt.scale.z = 0.66
	var hem := _cylinder(avatar, "FestivalHappiHem", 0.235, 0.24, 0.04, Vector3(0, 0.80, 0), gold)
	hem.scale.z = 0.66
	_box_rot(avatar, "FestivalHappiWrap", Vector3(0.14, 0.42, 0.015), Vector3(-0.02, 1.20, -0.163), indigo_deep, Vector3(-0.08, 0, 0.12))
	_torus(avatar, "FestivalHappiCollarRing", 0.07, 0.105, Vector3(0, 1.465, 0), ivory)
	_box_rot(avatar, "FestivalHappiCollarLeft", Vector3(0.05, 0.30, 0.02), Vector3(-0.045, 1.33, -0.172), ivory, Vector3(-0.08, 0, -0.33))
	_box_rot(avatar, "FestivalHappiCollarRight", Vector3(0.05, 0.30, 0.02), Vector3(0.045, 1.33, -0.172), ivory, Vector3(-0.08, 0, 0.33))
	var crest_left := _cylinder(avatar, "FestivalHappiCrestLeft", 0.028, 0.028, 0.012, Vector3(-0.10, 1.32, -0.172), ivory)
	crest_left.rotation.x = -PI / 2.0
	var crest_right := _cylinder(avatar, "FestivalHappiCrestRight", 0.028, 0.028, 0.012, Vector3(0.10, 1.32, -0.172), ivory)
	crest_right.rotation.x = -PI / 2.0
	var crest_back := _cylinder(avatar, "FestivalHappiCrestBack", 0.028, 0.028, 0.012, Vector3(0, 1.32, 0.152), ivory)
	crest_back.rotation.x = PI / 2.0
	# Longer segmented arms (upper arm + elbow + bare forearm) hanging
	# from shoulder pivots; hands with fingers reach mid-thigh.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var arm := _pivot(avatar, "ArmLeftPivot" if left else "ArmRightPivot", Vector3(side * 0.225, 1.46, 0), -0.22 if left else 0.22)
		# Slim tapered happi sleeve (narrow at the shoulder, narrow
		# cuff at the elbow) hanging down the upper arm, ending
		# just above the elbow; forearm bare, so the elbow never
		# pierces cloth. The old wide cuff (r 0.14, 2.7x the arm)
		# read as a disc from the side; the new cuff (r 0.074,
		# ~1.4x the arm) reads as a cuff band.
		_capsule(arm, "ArmLeft" if left else "ArmRight", 0.052, 0.32, Vector3(0, -0.16, 0), indigo)
		_cylinder(arm, "FestivalHappiSleeveLeft" if left else "FestivalHappiSleeveRight", 0.065, 0.072, 0.30, Vector3(0, -0.15, 0), indigo)
		_cylinder(arm, "FestivalHappiCuffLeft" if left else "FestivalHappiCuffRight", 0.074, 0.074, 0.035, Vector3(0, -0.295, 0), ivory)
		_sphere(arm, "ArmLeftElbow" if left else "ArmRightElbow", 0.048, Vector3(0, -0.32, 0), skin)
		_capsule(arm, "ArmLeftForearm" if left else "ArmRightForearm", 0.045, 0.30, Vector3(0, -0.47, 0), skin)
		_hand(arm, side, Vector3(side * 0.03, -0.655, 0), Vector3(0.07, 0.085, 0.04), skin, "HandLeft" if left else "HandRight")
	# The right hand grips a taken photo frame (see player.gd).
	var anchor := Node3D.new()
	anchor.name = "HandAnchor"
	anchor.position = Vector3(0.03, -0.655, 0)
	avatar.get_node("ArmRightPivot").add_child(anchor)
	# Neck, head (oval: narrower than tall), styled hair with a fringe,
	# and the detailed face.
	_cylinder(avatar, "Neck", 0.05, 0.055, 0.09, Vector3(0, 1.51, 0), skin)
	var head := _sphere(avatar, "Head", 0.115, Vector3(0, 1.66, 0), skin)
	head.scale = Vector3(0.78, 1.03, 0.87)
	var hair := _sphere(avatar, "Hair", 0.12, Vector3(0, 1.69, 0.012), hair_mat)
	hair.scale = Vector3(0.82, 0.72, 0.92)
	_box(avatar, "HairFringeLeft", Vector3(0.055, 0.05, 0.03), Vector3(-0.05, 1.705, -0.095), hair_mat)
	_box(avatar, "HairFringeCenter", Vector3(0.055, 0.055, 0.03), Vector3(0, 1.71, -0.098), hair_mat)
	_box(avatar, "HairFringeRight", Vector3(0.055, 0.05, 0.03), Vector3(0.05, 1.705, -0.095), hair_mat)
	_sphere_scaled(avatar, "HairSideLeft", 0.05, Vector3(-0.095, 1.66, 0.01), hair_mat, Vector3(0.6, 1.0, 0.9))
	_sphere_scaled(avatar, "HairSideRight", 0.05, Vector3(0.095, 1.66, 0.01), hair_mat, Vector3(0.6, 1.0, 0.9))
	_box(avatar, "HairBack", Vector3(0.2, 0.12, 0.05), Vector3(0, 1.63, 0.09), hair_mat)
	_sphere_scaled(avatar, "HairTuft", 0.035, Vector3(0.04, 1.755, -0.01), hair_mat, Vector3(1.0, 0.5, 1.0))
	# Ivory hachimaki headband (forehead) with a gold knot and tails
	# at the back (+Z: built characters face -Z).
	_torus(avatar, "FestivalHachimaki", 0.09, 0.115, Vector3(0, 1.685, 0.01), ivory)
	_box(avatar, "FestivalHachimakiKnot", Vector3(0.05, 0.04, 0.03), Vector3(0, 1.68, 0.095), gold)
	_box(avatar, "FestivalHachimakiTailLeft", Vector3(0.025, 0.16, 0.01), Vector3(-0.02, 1.59, 0.10), ivory)
	_box(avatar, "FestivalHachimakiTailRight", Vector3(0.025, 0.16, 0.01), Vector3(0.02, 1.59, 0.10), ivory)
	_face_detailed(avatar, 1.66, 0.0897, 0.1185, 0.10, 0.038, skin, Color(0.25, 0.15, 0.08), Color(0.55, 0.25, 0.22), 0.011)

# ----------------------------------------------------------------- female

static func _build_female(avatar: Node3D) -> void:
	# Festival (matsuri) wear: sakura-pink yukata + indigo obi with a
	# gold-trimmed back bow + kanzashi hair pin + wooden geta
	# (see festival_clothes.gd).
	var skin := _mat(Color(0.78, 0.58, 0.42))
	var hair_mat := _mat(Color(0.16, 0.10, 0.07), 0.9)
	var sakura := _mat(FestivalClothes.SAKURA)
	var sakura_deep := _mat(FestivalClothes.SAKURA_DEEP)
	var indigo := _mat(FestivalClothes.INDIGO)
	var ivory := _mat(FestivalClothes.IVORY)
	var gold := _mat(FestivalClothes.GOLD, 0.5)
	var wood := _mat(FestivalClothes.WOOD)
	# v6 proportions (1.68 m, 7.5-head canon): hip joints at 0.84 m
	# (legs = 50% of height), knees at mid-leg, shoulder joints at
	# 1.375 m and 0.39 m apart, arms reaching mid-thigh.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var hip := _pivot(avatar, "LegLeftPivot" if left else "LegRightPivot", Vector3(side * 0.082, 0.84, 0))
		_capsule(hip, "LegLeftThigh" if left else "LegRightThigh", 0.052, 0.42, Vector3(0, -0.21, 0), skin)
		_sphere(hip, "LegLeftKnee" if left else "LegRightKnee", 0.048, Vector3(0, -0.42, 0), skin)
		_capsule(hip, "LegLeftShin" if left else "LegRightShin", 0.042, 0.38, Vector3(0, -0.61, 0), skin)
		# Wooden geta: sole riding on two wooden teeth (ha) so it
		# reads as a sandal, not a flat slipper, + ivory thongs.
		_box(hip, "FestivalGetaLeft" if left else "FestivalGetaRight", Vector3(0.09, 0.03, 0.25), Vector3(0, -0.81, -0.03), wood)
		_box(hip, "FestivalGetaLeftToothFront" if left else "FestivalGetaRightToothFront", Vector3(0.05, 0.015, 0.05), Vector3(0, -0.8325, -0.11), wood)
		_box(hip, "FestivalGetaLeftToothBack" if left else "FestivalGetaRightToothBack", Vector3(0.05, 0.015, 0.05), Vector3(0, -0.8325, 0.05), wood)
		_box_rot(hip, "FestivalGetaLeftStrapLeft" if left else "FestivalGetaRightStrapLeft", Vector3(0.014, 0.008, 0.12), Vector3(-0.022, -0.78, -0.09), ivory, Vector3(-0.5, 0, 0))
		_box_rot(hip, "FestivalGetaLeftStrapRight" if left else "FestivalGetaRightStrapRight", Vector3(0.014, 0.008, 0.12), Vector3(0.022, -0.78, -0.09), ivory, Vector3(-0.5, 0, 0))
	# Knee-length sakura yukata in FOUR tapered segments — a bodice
	# (shoulders -> waist), a waist that PINCHES, and a skirt that
	# FLARES below the waist to the knee — with a cinched indigo
	# obi, a wrapping V collar and blossoms on the skirt. Chest
	# depth 0.374 -> waist 0.258 (0.69x) -> hem flare 0.353.
	# Built characters face -Z, so the front is -Z (collar /
	# flowers on -Z, the bow on +Z).
	var yukata := _cylinder(avatar, "FestivalYukata", 0.22, 0.21, 0.12, Vector3(0, 1.32, 0), sakura)
	yukata.scale.z = 0.85
	var yukata_mid := _cylinder(avatar, "FestivalYukataMid", 0.21, 0.195, 0.18, Vector3(0, 1.17, 0), sakura)
	yukata_mid.scale.z = 0.76
	var yukata_waist := _cylinder(avatar, "FestivalYukataWaist", 0.195, 0.19, 0.16, Vector3(0, 1.00, 0), sakura)
	yukata_waist.scale.z = 0.68
	var yukata_skirt := _cylinder(avatar, "FestivalYukataSkirt", 0.19, 0.24, 0.40, Vector3(0, 0.72, 0), sakura)
	yukata_skirt.scale.z = 0.72
	var yukata_hem := _cylinder(avatar, "FestivalYukataHem", 0.24, 0.245, 0.03, Vector3(0, 0.52, 0), sakura_deep)
	yukata_hem.scale.z = 0.72
	var yukata_under := _cylinder(avatar, "FestivalYukataUnder", 0.19, 0.185, 0.10, Vector3(0, 1.39, 0), ivory)
	yukata_under.scale.z = 0.85
	_torus(avatar, "FestivalYukataCollarRing", 0.065, 0.095, Vector3(0, 1.36, 0), ivory)
	_box_rot(avatar, "FestivalYukataCollarLeft", Vector3(0.045, 0.30, 0.02), Vector3(-0.04, 1.24, -0.168), ivory, Vector3(-0.10, 0, -0.33))
	_box_rot(avatar, "FestivalYukataCollarRight", Vector3(0.045, 0.30, 0.02), Vector3(0.04, 1.24, -0.168), ivory, Vector3(-0.10, 0, 0.33))
	_sphere_scaled(avatar, "FestivalYukataFlowerFront", 0.02, Vector3(0, 0.75, -0.155), ivory, Vector3(1.0, 1.0, 0.45))
	_sphere_scaled(avatar, "FestivalYukataFlowerLeft", 0.02, Vector3(-0.128, 0.85, -0.113), sakura_deep, Vector3(1.0, 1.0, 0.45))
	_sphere_scaled(avatar, "FestivalYukataFlowerRight", 0.02, Vector3(0.138, 0.72, -0.121), sakura_deep, Vector3(1.0, 1.0, 0.45))
	_sphere_scaled(avatar, "FestivalYukataFlowerBack", 0.02, Vector3(0, 0.80, 0.151), ivory, Vector3(1.0, 1.0, 0.45))
	# Indigo obi that CINCHES the waist (0.205 — narrower than the
	# bust 0.22 above and the skirt flare 0.24 below), gold trim,
	# and a real 3D back bow: two angled loops, a knot, and two
	# hanging tails. Obi depth 0.271 (was 0.328) so the waist reads
	# pinched; the bow moved in with it (z 0.16, was 0.20).
	var obi := _cylinder(avatar, "FestivalObi", 0.205, 0.205, 0.14, Vector3(0, 1.02, 0), indigo)
	obi.scale.z = 0.66
	var obi_trim_top := _cylinder(avatar, "FestivalObiTrimTop", 0.208, 0.208, 0.015, Vector3(0, 1.09, 0), gold)
	obi_trim_top.scale.z = 0.66
	var obi_trim_bottom := _cylinder(avatar, "FestivalObiTrimBottom", 0.208, 0.208, 0.015, Vector3(0, 0.95, 0), gold)
	obi_trim_bottom.scale.z = 0.66
	_box_rot(avatar, "FestivalObiBowLeft", Vector3(0.14, 0.11, 0.06), Vector3(-0.08, 1.03, 0.16), gold, Vector3(0.2, 0, 0.5))
	_box_rot(avatar, "FestivalObiBowRight", Vector3(0.14, 0.11, 0.06), Vector3(0.08, 1.03, 0.16), gold, Vector3(0.2, 0, -0.5))
	_sphere(avatar, "FestivalObiKnot", 0.045, Vector3(0, 1.02, 0.17), gold)
	_box_rot(avatar, "FestivalObiBowTailLeft", Vector3(0.06, 0.26, 0.02), Vector3(-0.035, 0.86, 0.16), gold, Vector3(-0.1, 0, 0.08))
	_box_rot(avatar, "FestivalObiBowTailRight", Vector3(0.06, 0.26, 0.02), Vector3(0.035, 0.86, 0.16), gold, Vector3(-0.1, 0, -0.08))
	# Slimmer segmented arms (upper arm + elbow + bare forearm with a
	# cuff band) hanging from shoulder pivots; hands with fingers reach
	# mid-thigh.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var arm := _pivot(avatar, "ArmLeftPivot" if left else "ArmRightPivot", Vector3(side * 0.195, 1.375, 0), -0.22 if left else 0.22)
		# Long kimono sleeve: a slim TAPERED cylinder (narrow at the
		# shoulder, tapering to a narrow cuff at the wrist) hanging
		# from the shoulder pivot to the wrist, so the hand emerges
		# from the cuff. The old wide cuff (r 0.14, 2.7x the arm)
		# read as a disc from the side; the new cuff (r 0.058)
		# reads as a cuff band. The fallback arm is rigid (one
		# pivot, no elbow bend), so one sleeve piece is enough.
		_capsule(arm, "ArmLeft" if left else "ArmRight", 0.042, 0.30, Vector3(0, -0.15, 0), sakura)
		_cylinder(arm, "FestivalYukataSleeveLeft" if left else "FestivalYukataSleeveRight", 0.062, 0.055, 0.58, Vector3(0, -0.29, 0), sakura, false)
		_cylinder(arm, "FestivalYukataCuffLeft" if left else "FestivalYukataCuffRight", 0.058, 0.058, 0.04, Vector3(0, -0.565, 0), ivory)
		_sphere(arm, "ArmLeftElbow" if left else "ArmRightElbow", 0.038, Vector3(0, -0.30, 0), skin)
		_capsule(arm, "ArmLeftForearm" if left else "ArmRightForearm", 0.036, 0.28, Vector3(0, -0.44, 0), skin)
		_hand(arm, side, Vector3(side * 0.025, -0.62, 0), Vector3(0.06, 0.08, 0.035), skin, "HandLeft" if left else "HandRight")
	# The right hand grips a taken photo frame (see player.gd).
	var anchor := Node3D.new()
	anchor.name = "HandAnchor"
	anchor.position = Vector3(0.025, -0.62, 0)
	avatar.get_node("ArmRightPivot").add_child(anchor)
	# Neck, head (oval: narrower than tall), long hair with fringe,
	# side locks, a hair tie and a clip, and the detailed face.
	_cylinder(avatar, "Neck", 0.045, 0.05, 0.09, Vector3(0, 1.475, 0), skin)
	var head := _sphere(avatar, "Head", 0.105, Vector3(0, 1.57, 0), skin)
	head.scale = Vector3(0.80, 1.07, 0.90)
	var hair := _sphere(avatar, "Hair", 0.11, Vector3(0, 1.60, 0.012), hair_mat)
	hair.scale = Vector3(0.80, 0.72, 0.90)
	_box(avatar, "HairFringe", Vector3(0.16, 0.045, 0.03), Vector3(0, 1.625, -0.088), hair_mat)
	_box(avatar, "HairBack", Vector3(0.19, 0.52, 0.065), Vector3(0, 1.22, 0.095), hair_mat)
	_box(avatar, "HairBackTip", Vector3(0.16, 0.10, 0.06), Vector3(0, 0.93, 0.095), hair_mat)
	_box(avatar, "HairLeft", Vector3(0.05, 0.32, 0.055), Vector3(-0.095, 1.33, 0.02), hair_mat)
	_box(avatar, "HairRight", Vector3(0.05, 0.32, 0.055), Vector3(0.095, 1.33, 0.02), hair_mat)
	_box(avatar, "HairTie", Vector3(0.21, 0.035, 0.08), Vector3(0, 1.42, 0.10), gold)
	# Kanzashi: gold pin + pink blossom at the side of the head.
	var kanzashi_pin := _cylinder(avatar, "FestivalKanzashiPin", 0.008, 0.008, 0.16, Vector3(-0.09, 1.60, 0.0), gold)
	kanzashi_pin.rotation.x = PI / 2.0
	for k in range(5):
		var a := TAU * float(k) / 5.0
		_sphere_scaled(avatar, "FestivalKanzashiPetal%d" % (k + 1), 0.018, Vector3(-0.095, 1.60 + 0.035 * sin(a), 0.035 * cos(a)), sakura, Vector3(1.0, 1.0, 0.5))
	_sphere(avatar, "FestivalKanzashiCenter", 0.012, Vector3(-0.095, 1.60, 0.0), gold)
	_face_detailed(avatar, 1.57, 0.084, 0.112, 0.0945, 0.034, skin, Color(0.25, 0.15, 0.08), Color(0.62, 0.28, 0.30), 0.009)
