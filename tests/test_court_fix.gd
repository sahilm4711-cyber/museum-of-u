extends SceneTree
## Court-fix regression test (2026-11-28).
##
## Root cause (proven by elimination renders + standalone animal
## renders): the Kingfisher / Glass Frog / Hare Gobkit GLBs have a
## skeleton/mesh scale mismatch — their meshes are 0.03-0.06 units
## but their skeletons' bones sit ~1.0-1.26 units out — so when
## skinned, the mesh vertices are displaced to the bone positions
## and the node's 4.0x / 8.0x scale blows each animal up to a 4-8 m
## coloured blob (brown boar = the giant brown mass, green frog =
## the pale-green boxes, dark kingfisher = the dark mass). The
## raycast / AABB probes could not see it: they read the static
## mesh vertices, not the skinned render. The Duck GLB does not
## have this fault (skeleton and mesh both in millimetres) and
## stays a GLB; the other three are GDScript-built primitives.
##
## Checks (per wing, GardenAnimals node):
##  (a) the Kingfisher / Frog / Hare are GDScript-built: every one
##      of their meshes is a primitive (Box/Sphere/Cylinder), never
##      an ArrayMesh from a GLB — so the broken GLBs cannot come back
##      silently;
##  (b) the Duck is the only GLB animal (its mesh is an ArrayMesh)
##      and it renders at the right size (subtree AABB < 1.5 m);
##  (c) SKINNING CONSISTENCY: for any animal that still has a
##      Skeleton3D, every bone's rest position must lie within ~3x
##      of the animal's mesh bounds (the broken GLBs had bones
##      ~20x outside their mesh bounds) — this catches the exact
##      bug class if a GLB animal is ever reintroduced;
##  (d) every garden animal's subtree AABB is < 1.5 m in every
##      dimension (no giant animal in the court).
## Run: godot --headless --path . -s res://tests/test_court_fix.gd

var failures: Array[String] = []
var passes := 0

func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("PASS " + label)
	else:
		print("FAIL " + label)
		failures.append(label)

func _subtree_aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		box = (n as MeshInstance3D).get_global_transform() * (n as MeshInstance3D).get_aabb()
		first = false
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not (mi is MeshInstance3D) or (mi as MeshInstance3D).mesh == null:
			continue
		var wa: AABB = (mi as MeshInstance3D).get_global_transform() * (mi as MeshInstance3D).get_aabb()
		if first:
			box = wa
			first = false
		else:
			box = box.merge(wa)
	return box

func _is_primitive(mesh: Mesh) -> bool:
	return mesh is BoxMesh or mesh is SphereMesh or mesh is CylinderMesh or mesh is CapsuleMesh or mesh is PlaneMesh or mesh is QuadMesh or mesh is PrismMesh or mesh is TorusMesh

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/museum/museum.tscn")
	var world: Node = packed.instantiate()
	root.add_child(world)
	var manager: Node = world.get_node_or_null("ChunkManager")
	if manager == null:
		print("COURT_FIX: no ChunkManager")
		quit(1)
		return
	var t := 0
	while not manager.initialized and t < 600:
		await process_frame
		t += 1
	print("COURT_FIX: initialized after %d frames" % t)
	var gardens := world.find_children("GardenAnimals", "", true, false)
	check(not gardens.is_empty(), "court fix: at least one GardenAnimals node exists (found %d)" % gardens.size())
	for garden in gardens:
		var g := garden as Node3D
		var wing_name := "?"
		var p := g.get_parent()
		if p != null:
			wing_name = String(p.name)
		for animal in g.get_children():
			if not (animal is Node3D):
				continue
			var species := String(animal.name)
			var box := _subtree_aabb(animal as Node3D)
			var max_dim := maxf(maxf(box.size.x, box.size.y), box.size.z)
			# (d) no giant animal.
			check(max_dim < 1.5, "%s %s: subtree AABB max dimension %.2f m < 1.5 m" % [wing_name, species, max_dim])
			# (a)/(b) primitive vs GLB.
			var has_array_mesh := false
			var has_primitive := false
			var mesh_count := 0
			for mi in (animal as Node3D).find_children("*", "MeshInstance3D", true, false):
				if not (mi is MeshInstance3D) or (mi as MeshInstance3D).mesh == null:
					continue
				mesh_count += 1
				if (mi as MeshInstance3D).mesh is ArrayMesh:
					has_array_mesh = true
				elif _is_primitive((mi as MeshInstance3D).mesh):
					has_primitive = true
			check(mesh_count > 0, "%s %s: has meshes (%d)" % [wing_name, species, mesh_count])
			if species == "Duck":
				check(has_array_mesh, "%s %s: Duck stays a GLB (ArrayMesh present)" % [wing_name, species])
			else:
				check(not has_array_mesh and has_primitive, "%s %s: GDScript-built (primitives only, no GLB ArrayMesh)" % [wing_name, species])
			# (c) skinning consistency for any Skeleton3D animal.
			var skel := (animal as Node3D).find_child("Skeleton3D", true, false) as Skeleton3D
			if skel != null:
				var bone_extent := 0.0
				for bi in skel.get_bone_count():
					var rest: Transform3D = skel.get_bone_rest(bi)
					bone_extent = maxf(bone_extent, rest.origin.length())
				# Bone extent is in the skeleton's local units; scale
				# it by the animal node's scale to compare with the
				# (world) mesh bounds.
				var s: float = (animal as Node3D).scale.x
				var bone_world := bone_extent * s
				var mesh_size := max_dim
				check(bone_world <= mesh_size * 3.0 + 0.5, "%s %s: skeleton bone extent %.2f m within 3x of mesh size %.2f m (no skinning blow-up)" % [wing_name, species, bone_world, mesh_size])
			else:
				check(true, "%s %s: no Skeleton3D (GDScript-built, nothing to skin)" % [wing_name, species])
	if failures.is_empty():
		print("TEST_COURT_FIX_RESULT: ALL PASS (%d checks)" % passes)
	else:
		print("TEST_COURT_FIX_RESULT: %d FAILURES (%d passed): %s" % [failures.size(), passes, ", ".join(failures)])
		quit(1)
		return
	print("TEST_COURT_FIX_DONE")
	quit(0)
