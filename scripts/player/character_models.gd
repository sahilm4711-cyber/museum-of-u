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
##   2. Otherwise a built-in stylized character assembled from primitives
##      (no binary assets needed, so this works in every build).
## Legs and arms hang from pivot nodes at the hip / shoulder, so the
## walk cycle (scripts/player/walk_cycle.gd) can swing them step by step.
## The right arm also carries a "HandAnchor" at the hand, where a taken
## photo frame is held. Mesh names are unchanged, so the first-person
## hide / show helpers keep working.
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

# Faces look towards -Z, the direction the player walks.
static func _face(parent: Node3D, head_y: float, head_radius: float, eye_y: float) -> void:
	var dark := _mat(Color(0.09, 0.07, 0.06), 0.4)
	var front := -head_radius * 0.92
	_sphere(parent, "EyeLeft", 0.014, Vector3(-0.042, eye_y, front), dark)
	_sphere(parent, "EyeRight", 0.014, Vector3(0.042, eye_y, front), dark)
	_box(parent, "BrowLeft", Vector3(0.05, 0.012, 0.012), Vector3(-0.042, eye_y + 0.035, front - 0.004), dark)
	_box(parent, "BrowRight", Vector3(0.05, 0.012, 0.012), Vector3(0.042, eye_y + 0.035, front - 0.004), dark)

# ------------------------------------------------------------------- male

static func _build_male(avatar: Node3D) -> void:
	var skin := _mat(Color(0.76, 0.55, 0.38))
	var hair_mat := _mat(Color(0.12, 0.09, 0.07), 0.9)
	var shirt := _mat(Color(0.09, 0.35, 0.38))
	var trousers := _mat(Color(0.13, 0.15, 0.22))
	var shoes := _mat(Color(0.08, 0.07, 0.07), 0.6)
	# Legs and shoes, hanging from hip pivots so they can step.
	var hip_l := _pivot(avatar, "LegLeftPivot", Vector3(-0.09, 0.85, 0))
	_capsule(hip_l, "LegLeft", 0.07, 0.78, Vector3(0, -0.39, 0), trousers)
	_box(hip_l, "ShoeLeft", Vector3(0.11, 0.07, 0.27), Vector3(0, -0.815, -0.03), shoes)
	var hip_r := _pivot(avatar, "LegRightPivot", Vector3(0.09, 0.85, 0))
	_capsule(hip_r, "LegRight", 0.07, 0.78, Vector3(0, -0.39, 0), trousers)
	_box(hip_r, "ShoeRight", Vector3(0.11, 0.07, 0.27), Vector3(0, -0.815, -0.03), shoes)
	# Hips and torso: broad shoulders.
	_box(avatar, "Hips", Vector3(0.36, 0.18, 0.21), Vector3(0, 0.9, 0), trousers)
	_capsule(avatar, "Torso", 0.165, 0.62, Vector3(0, 1.24, 0), shirt, 1.3)
	_box(avatar, "ShoulderLeft", Vector3(0.12, 0.1, 0.2), Vector3(-0.21, 1.48, 0), shirt)
	_box(avatar, "ShoulderRight", Vector3(0.12, 0.1, 0.2), Vector3(0.21, 1.48, 0), shirt)
	# Arms hanging at the sides from shoulder pivots, hands in skin tone.
	var arm_l := _pivot(avatar, "ArmLeftPivot", Vector3(-0.27, 1.44, 0), 0.1)
	_capsule(arm_l, "ArmLeft", 0.055, 0.58, Vector3(0, -0.28, 0), shirt)
	_sphere(arm_l, "HandLeft", 0.05, Vector3(-0.03, -0.60, 0), skin)
	var arm_r := _pivot(avatar, "ArmRightPivot", Vector3(0.27, 1.44, 0), -0.1)
	_capsule(arm_r, "ArmRight", 0.055, 0.58, Vector3(0, -0.28, 0), shirt)
	_sphere(arm_r, "HandRight", 0.05, Vector3(0.03, -0.60, 0), skin)
	# The right hand grips a taken photo frame (see player.gd).
	var anchor := Node3D.new()
	anchor.name = "HandAnchor"
	anchor.position = Vector3(0.03, -0.60, 0)
	arm_r.add_child(anchor)
	# Neck, head, short hair.
	_cylinder(avatar, "Neck", 0.05, 0.055, 0.09, Vector3(0, 1.52, 0), skin)
	_sphere(avatar, "Head", 0.115, Vector3(0, 1.64, 0), skin)
	var hair := _sphere(avatar, "Hair", 0.12, Vector3(0, 1.675, 0.012), hair_mat)
	hair.scale = Vector3(1.0, 0.72, 1.0)
	_face(avatar, 1.64, 0.115, 1.65)

# ----------------------------------------------------------------- female

static func _build_female(avatar: Node3D) -> void:
	var skin := _mat(Color(0.78, 0.58, 0.42))
	var hair_mat := _mat(Color(0.16, 0.10, 0.07), 0.9)
	var top := _mat(Color(0.92, 0.87, 0.78))
	var dress := _mat(Color(0.72, 0.23, 0.32))
	var shoes := _mat(Color(0.25, 0.12, 0.14), 0.6)
	# Legs below the dress and small shoes, hanging from hip pivots.
	var hip_l := _pivot(avatar, "LegLeftPivot", Vector3(-0.08, 0.67, 0))
	_capsule(hip_l, "LegLeft", 0.055, 0.62, Vector3(0, -0.31, 0), skin)
	_box(hip_l, "ShoeLeft", Vector3(0.09, 0.06, 0.24), Vector3(0, -0.64, -0.03), shoes)
	var hip_r := _pivot(avatar, "LegRightPivot", Vector3(0.08, 0.67, 0))
	_capsule(hip_r, "LegRight", 0.055, 0.62, Vector3(0, -0.31, 0), skin)
	_box(hip_r, "ShoeRight", Vector3(0.09, 0.06, 0.24), Vector3(0, -0.64, -0.03), shoes)
	# Dress flaring from the waist to just above the knee, cream top.
	_cylinder(avatar, "Dress", 0.17, 0.27, 0.56, Vector3(0, 0.78, 0), dress)
	_capsule(avatar, "Torso", 0.145, 0.5, Vector3(0, 1.22, 0), top, 1.05)
	# Slimmer arms, hanging from shoulder pivots.
	var arm_l := _pivot(avatar, "ArmLeftPivot", Vector3(-0.235, 1.39, 0), 0.1)
	_capsule(arm_l, "ArmLeft", 0.048, 0.54, Vector3(0, -0.27, 0), top)
	_sphere(arm_l, "HandLeft", 0.045, Vector3(-0.025, -0.57, 0), skin)
	var arm_r := _pivot(avatar, "ArmRightPivot", Vector3(0.235, 1.39, 0), -0.1)
	_capsule(arm_r, "ArmRight", 0.048, 0.54, Vector3(0, -0.27, 0), top)
	_sphere(arm_r, "HandRight", 0.045, Vector3(0.025, -0.57, 0), skin)
	# The right hand grips a taken photo frame (see player.gd).
	var anchor := Node3D.new()
	anchor.name = "HandAnchor"
	anchor.position = Vector3(0.025, -0.57, 0)
	arm_r.add_child(anchor)
	# Neck, head, long hair down the back.
	_cylinder(avatar, "Neck", 0.045, 0.05, 0.09, Vector3(0, 1.44, 0), skin)
	_sphere(avatar, "Head", 0.105, Vector3(0, 1.55, 0), skin)
	var hair := _sphere(avatar, "Hair", 0.11, Vector3(0, 1.585, 0.012), hair_mat)
	hair.scale = Vector3(1.0, 0.75, 1.0)
	_box(avatar, "HairBack", Vector3(0.2, 0.5, 0.07), Vector3(0, 1.3, 0.095), hair_mat)
	_box(avatar, "HairLeft", Vector3(0.05, 0.34, 0.06), Vector3(-0.11, 1.38, 0.02), hair_mat)
	_box(avatar, "HairRight", Vector3(0.05, 0.34, 0.06), Vector3(0.11, 1.38, 0.02), hair_mat)
	_face(avatar, 1.55, 0.105, 1.56)
