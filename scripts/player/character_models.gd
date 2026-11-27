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
##      Drop a makehuman-js export there before exporting the game and it is
##      used instead of the built-in model. See docs/CHARACTER_AND_MAP.md.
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
## hands with four fingers and a thumb, shoes with a toe cap, a neck,
## and a tapered torso with outfit details (male: jacket with collar,
## lapels, shirt, buttons and belt; female: fitted bodice, flared skirt
## with hem layer, sash with bow, cap sleeves). All face parts are named
## "Head..." and all hair parts "Hair...", so hide_first_person_parts
## still hides exactly the head and hair in first-person view.
const MALE_HEIGHT := 1.78
const FEMALE_HEIGHT := 1.68
const MODEL_DIRS := ["res://assets/models/characters/"]

static func build_avatar(gender: String) -> Node3D:
	var imported := _load_exported(gender)
	if imported != null:
		return imported
	var avatar := Node3D.new()
	avatar.name = "Avatar"
	if gender == "female":
		_build_female(avatar)
	else:
		_build_male(avatar)
	return avatar

## Hide the parts that would sit inside the first-person camera (head and
## hair) while keeping the body visible when the player looks down.
static func hide_first_person_parts(avatar: Node3D) -> void:
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		var lowered := node.name.to_lower()
		if "head" in lowered or "hair" in lowered:
			node.visible = false

## Show every part again (third-person view: the whole character is visible).
static func show_all_parts(avatar: Node3D) -> void:
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		node.visible = true

## Turn shadow casting on or off for every mesh of an avatar. Off in
## third-person, so the head — which sits where the flashlight is — cannot
## block the flashlight beam.
static func set_cast_shadows(avatar: Node3D, enabled: bool) -> void:
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _load_exported(gender: String) -> Node3D:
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
			return wrapper
	return null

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
		var mesh := (node as MeshInstance3D).mesh
		if mesh != null:
			result = local_xform * mesh.get_aabb()
			have = true
	for child in node.get_children():
		if child is Node3D:
			var child_box := _aabb_walk(child, local_xform)
			if child_box.size.length_squared() > 0.0:
				result = child_box if not have else result.merge(child_box)
				have = true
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

## A thin cloth-fold strip lying on a tapered (cylinder) body part: it is
## placed on the surface at `angle` radians from the front (-Z) and
## rotated to face outwards, so it reads as a fold instead of floating.
static func _strip(parent: Node3D, node_name: String, size: Vector3, radius: float, y: float, angle: float, material: Material) -> MeshInstance3D:
	var part := _box(parent, node_name, size, Vector3(radius * sin(angle), y, -radius * cos(angle)), material)
	part.rotation.y = PI - angle
	return part

# ---------------------------------------------------------------------- face

## Z of the head-sphere surface at horizontal offset `x` and vertical
## offset `dy` from the head centre. Faces look towards -Z.
static func _front_z(head_r: float, x: float, dy: float) -> float:
	var v := head_r * head_r - x * x - dy * dy
	if v < 0.0001:
		v = 0.0001
	return -sqrt(v)

## A full face: eyes (white + iris + pupil), eyebrows, nose with tip,
## ears, and lips. Every part is named "Head..." so the first-person
## hide logic (name contains "head") hides the whole face with the head.
static func _face_detailed(parent: Node3D, head_y: float, head_r: float, eye_dx: float, skin: Material, iris_color: Color, lip_color: Color, brow_h: float) -> void:
	var eye_y := head_y + 0.01
	var z_eye := _front_z(head_r, eye_dx, 0.01)
	var z_brow := _front_z(head_r, eye_dx, 0.044)
	var z_nose := _front_z(head_r, 0.0, -0.018)
	var z_lip := _front_z(head_r, 0.0, -0.058)
	var white := _mat(Color(0.96, 0.96, 0.94), 0.35)
	var iris := _mat(iris_color, 0.35)
	var dark := _mat(Color(0.05, 0.04, 0.03), 0.4)
	var lips := _mat(lip_color, 0.55)
	for side in [-1.0, 1.0]:
		var x: float = side * eye_dx
		var left: bool = side < 0.0
		_sphere(parent, "HeadEyeWhiteLeft" if left else "HeadEyeWhiteRight", 0.014, Vector3(x, eye_y, z_eye + 0.008), white)
		_sphere(parent, "HeadEyeIrisLeft" if left else "HeadEyeIrisRight", 0.009, Vector3(x, eye_y, z_eye - 0.002), iris)
		_sphere(parent, "HeadEyePupilLeft" if left else "HeadEyePupilRight", 0.0045, Vector3(x, eye_y, z_eye - 0.008), dark)
		var brow := _box(parent, "HeadBrowLeft" if left else "HeadBrowRight", Vector3(0.05, brow_h, 0.012), Vector3(x, eye_y + 0.034, z_brow + 0.002), dark)
		brow.rotation.z = 0.12 * side
		_sphere_scaled(parent, "HeadEarLeft" if left else "HeadEarRight", 0.028, Vector3(side * head_r * 0.98, head_y, 0), skin, Vector3(0.4, 1.0, 0.7))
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
	var skin := _mat(Color(0.76, 0.55, 0.38))
	var hair_mat := _mat(Color(0.12, 0.09, 0.07), 0.9)
	var jacket := _mat(Color(0.16, 0.18, 0.25))
	var jacket_dark := _mat(Color(0.11, 0.13, 0.19))
	var shirt := _mat(Color(0.93, 0.90, 0.84))
	var trousers := _mat(Color(0.13, 0.15, 0.22))
	var trousers_dark := _mat(Color(0.10, 0.12, 0.18))
	var belt_mat := _mat(Color(0.08, 0.07, 0.07), 0.6)
	var buckle := _mat(Color(0.75, 0.62, 0.25), 0.4)
	var shoes := _mat(Color(0.08, 0.07, 0.07), 0.6)
	# Segmented legs (thigh + knee + shin) hanging from hip pivots so
	# they can step; shoes with a toe cap. Pivot positions unchanged.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var hip := _pivot(avatar, "LegLeftPivot" if left else "LegRightPivot", Vector3(side * 0.09, 0.85, 0))
		_capsule(hip, "LegLeftThigh" if left else "LegRightThigh", 0.07, 0.42, Vector3(0, -0.21, 0), trousers)
		_sphere(hip, "LegLeftKnee" if left else "LegRightKnee", 0.062, Vector3(0, -0.44, 0), trousers)
		_capsule(hip, "LegLeftShin" if left else "LegRightShin", 0.055, 0.36, Vector3(0, -0.62, 0), trousers_dark)
		_box(hip, "ShoeLeft" if left else "ShoeRight", Vector3(0.11, 0.07, 0.27), Vector3(0, -0.815, -0.03), shoes)
		_box(hip, "ShoeLeftToe" if left else "ShoeRightToe", Vector3(0.11, 0.05, 0.09), Vector3(0, -0.825, -0.165), shoes)
	# Hips, belt with buckle, and a tapered jacket torso.
	_box(avatar, "Hips", Vector3(0.36, 0.18, 0.21), Vector3(0, 0.9, 0), trousers)
	_box(avatar, "Belt", Vector3(0.37, 0.045, 0.22), Vector3(0, 1.0, 0), belt_mat)
	_box(avatar, "BeltBuckle", Vector3(0.06, 0.035, 0.015), Vector3(0, 1.0, -0.115), buckle)
	_cylinder(avatar, "Torso", 0.205, 0.18, 0.42, Vector3(0, 1.28, 0), jacket)
	# Shirt V, lapels, collar, buttons and cloth-fold hints.
	_box(avatar, "ShirtFront", Vector3(0.11, 0.24, 0.02), Vector3(0, 1.37, -0.195), shirt)
	_box_rot(avatar, "LapelLeft", Vector3(0.05, 0.16, 0.015), Vector3(-0.075, 1.38, -0.20), jacket_dark, Vector3(0, 0, 0.35))
	_box_rot(avatar, "LapelRight", Vector3(0.05, 0.16, 0.015), Vector3(0.075, 1.38, -0.20), jacket_dark, Vector3(0, 0, -0.35))
	_box_rot(avatar, "CollarLeft", Vector3(0.07, 0.03, 0.05), Vector3(-0.055, 1.51, -0.05), shirt, Vector3(0, 0, 0.2))
	_box_rot(avatar, "CollarRight", Vector3(0.07, 0.03, 0.05), Vector3(0.055, 1.51, -0.05), shirt, Vector3(0, 0, -0.2))
	_box(avatar, "CollarBack", Vector3(0.14, 0.03, 0.04), Vector3(0, 1.51, 0.06), shirt)
	_sphere(avatar, "ButtonTop", 0.011, Vector3(0, 1.18, -0.19), belt_mat)
	_sphere(avatar, "ButtonBottom", 0.011, Vector3(0, 1.09, -0.185), belt_mat)
	_strip(avatar, "FoldLeft", Vector3(0.016, 0.26, 0.012), 0.19, 1.24, -0.6, jacket_dark)
	_strip(avatar, "FoldRight", Vector3(0.016, 0.26, 0.012), 0.19, 1.24, 0.6, jacket_dark)
	_box(avatar, "ShoulderLeft", Vector3(0.13, 0.1, 0.21), Vector3(-0.215, 1.48, 0), jacket)
	_box(avatar, "ShoulderRight", Vector3(0.13, 0.1, 0.21), Vector3(0.215, 1.48, 0), jacket)
	# Segmented arms (upper arm + elbow + forearm + shirt cuff) hanging
	# from shoulder pivots; hands with fingers and thumb.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var arm := _pivot(avatar, "ArmLeftPivot" if left else "ArmRightPivot", Vector3(side * 0.27, 1.44, 0), 0.1 if left else -0.1)
		_capsule(arm, "ArmLeft" if left else "ArmRight", 0.055, 0.30, Vector3(0, -0.15, 0), jacket)
		_sphere(arm, "ArmLeftElbow" if left else "ArmRightElbow", 0.05, Vector3(0, -0.31, 0), jacket)
		_capsule(arm, "ArmLeftForearm" if left else "ArmRightForearm", 0.048, 0.28, Vector3(0, -0.45, 0), jacket)
		_cylinder(arm, "ArmLeftCuff" if left else "ArmRightCuff", 0.052, 0.052, 0.04, Vector3(0, -0.565, 0), shirt)
		_hand(arm, side, Vector3(side * 0.03, -0.60, 0), Vector3(0.07, 0.09, 0.04), skin, "HandLeft" if left else "HandRight")
	# The right hand grips a taken photo frame (see player.gd).
	var anchor := Node3D.new()
	anchor.name = "HandAnchor"
	anchor.position = Vector3(0.03, -0.60, 0)
	avatar.get_node("ArmRightPivot").add_child(anchor)
	# Neck, head, styled hair with a fringe, and the detailed face.
	_cylinder(avatar, "Neck", 0.05, 0.055, 0.09, Vector3(0, 1.52, 0), skin)
	_sphere(avatar, "Head", 0.115, Vector3(0, 1.64, 0), skin)
	var hair := _sphere(avatar, "Hair", 0.12, Vector3(0, 1.675, 0.012), hair_mat)
	hair.scale = Vector3(1.0, 0.72, 1.0)
	_box(avatar, "HairFringeLeft", Vector3(0.055, 0.05, 0.03), Vector3(-0.05, 1.705, -0.095), hair_mat)
	_box(avatar, "HairFringeCenter", Vector3(0.055, 0.055, 0.03), Vector3(0, 1.71, -0.098), hair_mat)
	_box(avatar, "HairFringeRight", Vector3(0.055, 0.05, 0.03), Vector3(0.05, 1.705, -0.095), hair_mat)
	_sphere_scaled(avatar, "HairSideLeft", 0.05, Vector3(-0.105, 1.66, 0.01), hair_mat, Vector3(0.6, 1.0, 0.9))
	_sphere_scaled(avatar, "HairSideRight", 0.05, Vector3(0.105, 1.66, 0.01), hair_mat, Vector3(0.6, 1.0, 0.9))
	_box(avatar, "HairBack", Vector3(0.2, 0.12, 0.05), Vector3(0, 1.63, 0.09), hair_mat)
	_sphere_scaled(avatar, "HairTuft", 0.035, Vector3(0.04, 1.755, -0.01), hair_mat, Vector3(1.0, 0.5, 1.0))
	_face_detailed(avatar, 1.64, 0.115, 0.042, skin, Color(0.25, 0.15, 0.08), Color(0.55, 0.25, 0.22), 0.011)

# ----------------------------------------------------------------- female

static func _build_female(avatar: Node3D) -> void:
	var skin := _mat(Color(0.78, 0.58, 0.42))
	var hair_mat := _mat(Color(0.16, 0.10, 0.07), 0.9)
	var top := _mat(Color(0.92, 0.87, 0.78))
	var dress := _mat(Color(0.72, 0.23, 0.32))
	var dress_dark := _mat(Color(0.58, 0.17, 0.25))
	var sash_mat := _mat(Color(0.85, 0.70, 0.35), 0.5)
	var shoes := _mat(Color(0.25, 0.12, 0.14), 0.6)
	# Segmented legs (thigh + knee + shin) below the dress, hanging from
	# hip pivots; small shoes with a toe cap. Pivot positions unchanged.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var hip := _pivot(avatar, "LegLeftPivot" if left else "LegRightPivot", Vector3(side * 0.08, 0.67, 0))
		_capsule(hip, "LegLeftThigh" if left else "LegRightThigh", 0.055, 0.32, Vector3(0, -0.16, 0), skin)
		_sphere(hip, "LegLeftKnee" if left else "LegRightKnee", 0.05, Vector3(0, -0.33, 0), skin)
		_capsule(hip, "LegLeftShin" if left else "LegRightShin", 0.045, 0.30, Vector3(0, -0.48, 0), skin)
		_box(hip, "ShoeLeft" if left else "ShoeRight", Vector3(0.09, 0.06, 0.24), Vector3(0, -0.64, -0.03), shoes)
		_box(hip, "ShoeLeftToe" if left else "ShoeRightToe", Vector3(0.09, 0.045, 0.07), Vector3(0, -0.645, -0.145), shoes)
		_box(hip, "ShoeLeftHeel" if left else "ShoeRightHeel", Vector3(0.08, 0.03, 0.05), Vector3(0, -0.655, 0.08), shoes)
	# Flared dress with a darker hem layer, fitted bodice with a waist
	# taper, gold sash with a bow, and cloth-fold hints on the skirt.
	_cylinder(avatar, "Dress", 0.15, 0.27, 0.56, Vector3(0, 0.78, 0), dress)
	_cylinder(avatar, "DressHem", 0.24, 0.295, 0.12, Vector3(0, 0.55, 0), dress_dark)
	_cylinder(avatar, "Torso", 0.16, 0.15, 0.32, Vector3(0, 1.26, 0), top)
	_cylinder(avatar, "Sash", 0.165, 0.165, 0.05, Vector3(0, 1.10, 0), sash_mat)
	_sphere_scaled(avatar, "SashBowLeft", 0.035, Vector3(-0.05, 1.10, -0.16), sash_mat, Vector3(1.0, 0.7, 0.5))
	_sphere_scaled(avatar, "SashBowRight", 0.035, Vector3(0.05, 1.10, -0.16), sash_mat, Vector3(1.0, 0.7, 0.5))
	_sphere(avatar, "SashKnot", 0.025, Vector3(0, 1.10, -0.165), sash_mat)
	_box(avatar, "Neckline", Vector3(0.09, 0.02, 0.015), Vector3(0, 1.40, -0.152), dress)
	_strip(avatar, "FoldLeft", Vector3(0.015, 0.30, 0.012), 0.21, 0.78, -0.5, dress_dark)
	_strip(avatar, "FoldCenter", Vector3(0.015, 0.30, 0.012), 0.21, 0.78, 0.0, dress_dark)
	_strip(avatar, "FoldRight", Vector3(0.015, 0.30, 0.012), 0.21, 0.78, 0.5, dress_dark)
	# Cap sleeves on the shoulders.
	_sphere_scaled(avatar, "SleeveLeft", 0.07, Vector3(-0.235, 1.42, 0), top, Vector3(1.0, 0.7, 1.0))
	_sphere_scaled(avatar, "SleeveRight", 0.07, Vector3(0.235, 1.42, 0), top, Vector3(1.0, 0.7, 1.0))
	# Slimmer segmented arms (upper arm + elbow + bare forearm with a
	# cuff band) hanging from shoulder pivots; hands with fingers.
	for side in [-1.0, 1.0]:
		var left: bool = side < 0.0
		var arm := _pivot(avatar, "ArmLeftPivot" if left else "ArmRightPivot", Vector3(side * 0.235, 1.39, 0), 0.1 if left else -0.1)
		_capsule(arm, "ArmLeft" if left else "ArmRight", 0.048, 0.26, Vector3(0, -0.13, 0), top)
		_sphere(arm, "ArmLeftElbow" if left else "ArmRightElbow", 0.042, Vector3(0, -0.27, 0), top)
		_capsule(arm, "ArmLeftForearm" if left else "ArmRightForearm", 0.04, 0.26, Vector3(0, -0.40, 0), skin)
		_cylinder(arm, "ArmLeftCuff" if left else "ArmRightCuff", 0.045, 0.045, 0.03, Vector3(0, -0.28, 0), top)
		_hand(arm, side, Vector3(side * 0.025, -0.57, 0), Vector3(0.06, 0.08, 0.035), skin, "HandLeft" if left else "HandRight")
	# The right hand grips a taken photo frame (see player.gd).
	var anchor := Node3D.new()
	anchor.name = "HandAnchor"
	anchor.position = Vector3(0.025, -0.57, 0)
	avatar.get_node("ArmRightPivot").add_child(anchor)
	# Neck, head, long hair with fringe, side locks, a hair tie and a
	# clip, and the detailed face.
	_cylinder(avatar, "Neck", 0.045, 0.05, 0.09, Vector3(0, 1.44, 0), skin)
	_sphere(avatar, "Head", 0.105, Vector3(0, 1.55, 0), skin)
	var hair := _sphere(avatar, "Hair", 0.11, Vector3(0, 1.585, 0.012), hair_mat)
	hair.scale = Vector3(1.0, 0.75, 1.0)
	_box(avatar, "HairFringe", Vector3(0.16, 0.045, 0.03), Vector3(0, 1.615, -0.088), hair_mat)
	_box(avatar, "HairBack", Vector3(0.2, 0.55, 0.07), Vector3(0, 1.28, 0.10), hair_mat)
	_box(avatar, "HairBackTip", Vector3(0.16, 0.10, 0.06), Vector3(0, 0.98, 0.10), hair_mat)
	_box(avatar, "HairLeft", Vector3(0.05, 0.34, 0.06), Vector3(-0.11, 1.38, 0.02), hair_mat)
	_box(avatar, "HairRight", Vector3(0.05, 0.34, 0.06), Vector3(0.11, 1.38, 0.02), hair_mat)
	_box(avatar, "HairTie", Vector3(0.22, 0.035, 0.09), Vector3(0, 1.44, 0.10), sash_mat)
	_sphere_scaled(avatar, "HairClip", 0.02, Vector3(0.065, 1.62, -0.055), sash_mat, Vector3(1.0, 0.6, 0.5))
	_face_detailed(avatar, 1.55, 0.105, 0.038, skin, Color(0.25, 0.15, 0.08), Color(0.62, 0.28, 0.30), 0.009)
