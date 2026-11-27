extends Node3D
class_name MuseumManager
## Endless repeating wings with bounded residency and a rebased physical origin.
const Library = preload("res://scripts/museum/photo_library.gd")
const Builder = preload("res://scripts/museum/gallery_builder.gd")
const JapaneseTheme = preload("res://scripts/museum/japanese_theme.gd")
const CharacterModels = preload("res://scripts/player/character_models.gd")
const WalkCycle = preload("res://scripts/player/walk_cycle.gd")
const ShibaInu = preload("res://scripts/animals/shiba_inu.gd")
@export var player: Node3D
var world_seed := 1930
var spread_preparation := false
var last_load_ms := 0.0
var peak_load_ms := 0.0
var loaded_total := 0
var _last_player_chunk := Vector2i.ZERO
var _active_chunks: Dictionary = {}
var _chunks_to_load: Array[Vector2i] = []
var library: Node
var origin_wing := 0
var frames: Dictionary = {}
var photo_directory_override := ""
var initialized := false
var realization_times: Array[float] = []
# The other visitor, standing at the entrance. Spawned once per visit by
# application.gd; never moves (teleporting only moves the player).
var companion: Node3D = null
var _companion_walk := WalkCycle.new()
# Momo the Shiba Inu, living in the entrance area. Spawned once per
# visit by application.gd, next to the companion; a child of this
# manager (not of a wing), so it is never unloaded, and rebase shifts
# it with the wings so it stays at the entrance.
var dog: Node3D = null
var _dog_rest_mat: Node3D = null

func _ready() -> void:
	world_seed=GameSettings.active_seed()
	if not player: player=get_parent().get_node("Player")
	library=Library.new(); library.directory=photo_directory_override
	library.catalog_ready.connect(_catalog_ready)
	library.texture_ready.connect(_texture_ready)
	library.texture_failed.connect(_texture_failed)
	add_child(library)
	# A guaranteed floor is present even in direct source/developer launches.
	_last_player_chunk=world_to_chunk_coords(player.position)
	_load_chunk(_last_player_chunk)

func _catalog_ready() -> void:
	# Populate the initial geometry once the external catalog is available.
	for chunk in _active_chunks.values(): chunk.free()
	_active_chunks.clear(); frames.clear()
	_last_player_chunk=world_to_chunk_coords(player.position)
	_update_chunks(true)
	initialized=true
	print("MUSEUM CATALOG: %d photos, %d skipped; endless repeating wings; folder=%s"%[library.entries.size(),library.rejected.size(),library.directory])

func world_to_chunk_coords(pos: Vector3) -> Vector2i:
	return Vector2i(0,maxi(0,origin_wing+floori(pos.z/Builder.STRIDE)))

func current_wing() -> int:
	return world_to_chunk_coords(player.global_position).y

func wing_origin_z(wing_index: int) -> float:
	return (wing_index - origin_wing) * Builder.STRIDE + (Builder.STRIDE if wing_index % 2 == 1 else 0.0)

## The GalleryPlan of a wing: the loaded one when the wing is present,
## otherwise freshly generated from the same seed (plans are deterministic).
func wing_plan(wing_index: int) -> RefCounted:
	var chunks := active_chunks_snapshot()
	for coord in chunks:
		if coord.y == wing_index:
			return (chunks[coord] as Node3D).get_meta("plan")
	return Builder.Plan.new().create(wing_index, world_seed, GameSettings.value("layout.museum_annexes"))

## Move the player to a world position (used by the teleport map). Loads the
## wing around the target first, then drops the player onto the floor under
## the target point. Returns false when there is no player to move.
func teleport_player_to(target: Vector3) -> bool:
	if not is_instance_valid(player):
		return false
	var coord := world_to_chunk_coords(target)
	_last_player_chunk = coord
	_update_chunks(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(player):
		return false
	var query := PhysicsRayQueryParameters3D.create(target + Vector3.UP * 2.0, target - Vector3.UP * 3.0, 1, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	var at := target + Vector3.UP * 0.04
	if not hit.is_empty() and hit.collider.is_in_group("museum_floor"):
		at = hit.position + Vector3.UP * 0.04
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	return true

## Spawn the OTHER visitor standing at the museum entrance, facing the
## arriving player. Tries a few open spots in front of the entrance and
## falls back to the entrance itself; the spot must have museum floor under
## it and no wall between it and the entrance. The companion is a child of
## this manager (not of a wing), so it is never unloaded, and rebase shifts
## it with the wings so it stays at the entrance.
func spawn_companion(gender: String, entrance: Vector3, facing_yaw: float) -> void:
	if companion != null and is_instance_valid(companion):
		companion.queue_free()
	companion = null
	if not is_instance_valid(player):
		return
	var model := CharacterModels.build_avatar(gender)
	model.name = "Companion"
	var forward := Vector3(-sin(facing_yaw), 0, -cos(facing_yaw))
	var right := Vector3(-forward.z, 0, forward.x)
	var space := player.get_world_3d().direct_space_state
	var spots: Array[Vector3] = [
		entrance + forward * 2.5,
		entrance + forward * 1.8,
		entrance + forward * 1.2,
		entrance + right * 1.8,
		entrance - right * 1.8,
	]
	for spot in spots:
		var floor_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot - Vector3.UP * 3.0, 1, [player.get_rid()]))
		if floor_hit.is_empty() or not floor_hit.collider.is_in_group("museum_floor"):
			continue
		var wall_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(entrance + Vector3.UP * 1.0, spot + Vector3.UP * 1.0, 1, [player.get_rid()]))
		if not wall_hit.is_empty():
			continue
		companion = model
		companion.position = floor_hit.position + Vector3.UP * 0.02
		companion.rotation.y = facing_yaw + PI
		companion.set_meta("idle_base_y", companion.position.y)
		add_child(companion)
		return
	companion = model
	companion.position = entrance + Vector3.UP * 0.02
	companion.rotation.y = facing_yaw + PI
	companion.set_meta("idle_base_y", companion.position.y)
	add_child(companion)

## Swap the entrance companion to another character, keeping it standing
## in exactly the same spot (used when the player changes character
## mid-visit from the HUD CHARACTER button).
func swap_companion(gender: String) -> void:
	if companion == null or not is_instance_valid(companion):
		return
	var spot := companion.position
	var facing := companion.rotation.y
	companion.queue_free()
	companion = null
	var model := CharacterModels.build_avatar(gender)
	model.name = "Companion"
	companion = model
	companion.position = spot
	companion.rotation.y = facing
	companion.set_meta("idle_base_y", companion.position.y)
	add_child(companion)

## Spawn Momo the Shiba Inu at her resting mat in the arrival gallery.
## The mat sits off to the side of the entrance (never in the spawn
## path), on museum floor with no wall between it and the entrance.
## Falls back to the entrance itself if no open spot is found.
func spawn_dog(entrance: Vector3) -> void:
	if dog != null and is_instance_valid(dog):
		dog.queue_free()
		dog = null
	if _dog_rest_mat != null and is_instance_valid(_dog_rest_mat):
		_dog_rest_mat.queue_free()
		_dog_rest_mat = null
	if not is_instance_valid(player):
		return
	var forward := Vector3(0, 0, 1)
	var right := Vector3(1, 0, 0)
	var space := player.get_world_3d().direct_space_state
	var spots: Array[Vector3] = [
		entrance + forward * 1.5 + right * 4.5,
		entrance + forward * 1.5 - right * 4.5,
		entrance + forward * 3.0 + right * 4.0,
		entrance + forward * 3.0 - right * 4.0,
	]
	var rest := entrance
	for spot in spots:
		var floor_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot - Vector3.UP * 3.0, 1, [player.get_rid()]))
		if floor_hit.is_empty() or not floor_hit.collider.is_in_group("museum_floor"):
			continue
		var wall_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(entrance + Vector3.UP * 1.0, spot + Vector3.UP * 1.0, 1, [player.get_rid()]))
		if not wall_hit.is_empty():
			continue
		rest = floor_hit.position + Vector3.UP * 0.02
		break
	dog = ShibaInu.new()
	dog.name = "Momo"
	dog.rest_spot = rest
	dog.position = rest
	dog.rotation.y = PI * 0.75
	add_child(dog)
	_dog_rest_mat = ShibaInu.build_rest_mat()
	_dog_rest_mat.position = rest
	add_child(_dog_rest_mat)

func required_chunks_at(center: Vector2i) -> Dictionary:
	var result: Dictionary={}
	for index in range(maxi(0,center.y-1),center.y+2): result[Vector2i(0,index)]=true
	return result

func _update_chunks(immediate: bool) -> void:
	var required:=required_chunks_at(_last_player_chunk)
	_chunks_to_load.clear()
	var retiring: Array[Vector2i]=[]
	for coord in _active_chunks:
		if not required.has(coord): retiring.append(coord)
	_unload_chunks(retiring)
	for coord in required:
		if not _active_chunks.has(coord):
			if immediate: _load_chunk(coord)
			else: _chunks_to_load.append(coord)
	retain_photos()

func _load_chunk(coord: Vector2i) -> void:
	var started:=Time.get_ticks_usec()
	var builder:=Builder.new()
	var sun: DirectionalLight3D = get_parent().get_node("Sun")
	# Warmer ambient light across the museum while the Japanese theme
	# is on (a mild golden tint on the sun; idempotent, runs per chunk).
	if JapaneseTheme.ENABLED:
		sun.light_color = Color("ffe3c0")
	var wing: Node3D=builder.build(coord.y,world_seed,sun.basis.z)
	wing.position.z=(coord.y-origin_wing)*Builder.STRIDE+(Builder.STRIDE if coord.y%2==1 else 0.0)
	add_child(wing)
	_active_chunks[coord]=wing
	if library != null and library.scanned and not library.entries.is_empty():
		var capacity: int = wing.get_meta("photo_slots").size()
		var stored := Builder.STORAGE_PHOTOS.size() if wing.get_meta("plan").annex >= 0 else 0
		for position in capacity + stored:
			var storage_index := position - capacity
			var slot: int = Builder.STORAGE_PHOTOS[storage_index] if storage_index >= 0 else position
			var index: int=posmod(coord.y*capacity+slot,library.entries.size())
			var frame: Node3D=Builder.frame(wing,library.entries[index],slot,storage_index)
			frame.set_meta("photo_index",index)
			# The painting view shows the real catalog data (title from
			# the file name, folder, pixel size); the frame carries its
			# entry so the player never has to look the library up.
			frame.set_meta("photo_entry", library.entries[index])
			if library.textures.has(index):
				frame.get_node("Print").material_override.albedo_texture=library.textures[index]
				frame.get_node("Print").material_override.albedo_color=Color.WHITE
	last_load_ms=(Time.get_ticks_usec()-started)/1000.0
	realization_times.append(last_load_ms)
	if realization_times.size()>64: realization_times.pop_front()
	peak_load_ms=maxf(peak_load_ms,last_load_ms); loaded_total+=1
	retain_photos()

func retain_photos() -> void:
	if library==null or not library.scanned: return
	frames.clear()
	for wing in _active_chunks.values():
		for frame in wing.get_children():
			if not frame.has_meta("photo_index"): continue
			var index: int=frame.get_meta("photo_index")
			if not frames.has(index): frames[index]=[]
			frames[index].append(frame.get_node("Print"))
	var retained: Array[int]=[]
	for index in frames: retained.append(index)
	library.retain(retained)

func _texture_ready(index: int, texture: Texture2D) -> void:
	for frame in frames.get(index,[]):
		if not is_instance_valid(frame): continue
		var mat: StandardMaterial3D=frame.material_override
		mat.albedo_texture=texture; mat.albedo_color=Color.WHITE

func _texture_failed(index: int) -> void:
	for frame in frames.get(index,[]):
		if not is_instance_valid(frame): continue
		for node in frame.get_parent().get_children():
			if node is Label3D: node.text += "\nImage unavailable — replace the file and restart"

func rebase_if_needed() -> void:
	if absf(player.position.z)<Builder.STRIDE*4: return
	var shift_wings:=maxi(-origin_wing,floori(player.position.z/Builder.STRIDE))
	if shift_wings==0: return
	var offset:=Vector3(0,0,shift_wings*Builder.STRIDE)
	origin_wing+=shift_wings
	player.position-=offset
	# The tracked origin is top-level and therefore does not follow its parent.
	if player.vr != null:
		player.vr.global_position-=offset
		player.vr.reset_physics_interpolation()
	for wing in _active_chunks.values():
		wing.position-=offset
		wing.reset_physics_interpolation()
	# The companion stands at the entrance, so it moves with the wings.
	if companion != null and is_instance_valid(companion):
		companion.position-=offset
	# Momo lives at the entrance too, with her resting mat.
	if dog != null and is_instance_valid(dog):
		dog.shift_origin(offset)
	if _dog_rest_mat != null and is_instance_valid(_dog_rest_mat):
		_dog_rest_mat.position-=offset
	player.reset_physics_interpolation()

func _process(_delta: float) -> void:
	if not initialized or not is_instance_valid(player): return
	rebase_if_needed()
	# The entrance companion stands still, with a subtle idle breathing
	# sway (it never walks, so it has no walk cycle).
	if companion != null and is_instance_valid(companion):
		_companion_walk.idle(companion, _delta)
	var current:=world_to_chunk_coords(player.global_position)
	if current!=_last_player_chunk:
		_last_player_chunk=current; _update_chunks(false)
	if not _chunks_to_load.is_empty(): _load_chunk(_chunks_to_load.pop_front())

func finish_preparation() -> void:
	while not initialized: await get_tree().process_frame
	while not _chunks_to_load.is_empty():
		_load_chunk(_chunks_to_load.pop_front())
		await get_tree().process_frame

func museum_room_at(point: Vector3) -> String:
	var coord:=world_to_chunk_coords(point)
	var wing: Node3D=_active_chunks.get(coord)
	if wing==null: return "Gallery"
	return wing.get_meta("plan").room_at(wing.to_local(point))

func outdoor_garden_at(point: Vector3) -> Node3D:
	var wing: Node3D = _active_chunks.get(world_to_chunk_coords(point))
	if wing == null or wing.get_meta("plan").outdoor_room_at(wing.to_local(point)).is_empty(): return null
	return wing.get_node("OutdoorGarden")

func museum_spawn(actor: CharacterBody3D, desired: Vector3, validator: RefCounted) -> Dictionary:
	await finish_preparation()
	var candidates: Array[Vector3]=[desired,Vector3(0,.04,5)]
	for point in candidates:
		if validator.cancelled: return {}
		_last_player_chunk=world_to_chunk_coords(point)
		_update_chunks(true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var garden := outdoor_garden_at(point)
		if garden != null:
			var local := garden.to_local(point)
			var basin: Rect2 = preload("res://scripts/museum/outdoor_plan.gd").POOL
			if basin.grow(.30).has_point(Vector2(local.x,local.z)):
				# Older visits could save from the basin or its coping.
				local.z = basin.position.y - .95
				local.y = .04
				point = garden.to_global(local)
		validator.space=actor.get_world_3d().direct_space_state
		validator.player=actor; validator.shape.radius=.38; validator.shape.height=1.8
		var query:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*2,point-Vector3.UP*3,1,[actor.get_rid()])
		var hit: Dictionary=validator.space.intersect_ray(query)
		if hit.is_empty() or not hit.collider.is_in_group("museum_floor") or hit.normal.y<.94: continue
		if hit.collider.is_in_group("woodland_ground") and outdoor_garden_at(point) == null: continue
		var at: Vector3=hit.position+Vector3.UP*.04
		if not validator.clear(at): continue
		# Authored public circulation is separately tested with capsule sweeps.
		validator.details={"position":[at.x,at.y,at.z],"relocated":at.distance_to(desired)>.2,"museum":true}
		return {"position":at}
	return {}

func active_chunks_snapshot() -> Dictionary:
	var result := _active_chunks.duplicate()
	result.make_read_only()
	return result

func _unload_chunks(coords: Array[Vector2i]) -> void:
	if coords.is_empty(): return
	for coord in coords:
		var wing: Node3D = _active_chunks[coord]
		_active_chunks.erase(coord)
		wing.queue_free()
