extends Node3D
## TrafficManager — NPC mashinalarni procedural spawn/despawn qiladi,
## oddiy yo'l tugunlari (waypoint) bo'ylab yuradi.
## 3D model (.glb) hali yuklanmagan bo'lsa ham, BoxMesh placeholder bilan ishlaydi.

@export var max_npc_cars: int = 12
@export var spawn_radius: float = 60.0
@export var despawn_radius: float = 90.0
@export var npc_speed_min: float = 4.0
@export var npc_speed_max: float = 9.0

const NPC_ARRIVAL_THRESHOLD := 4.0

var _npc_cars: Array[Node3D] = []
var _waypoints: Array[Vector3] = []
var player_ref: Node3D = null

const NPC_CAR_SCRIPT := preload("res://scripts/vehicles/CarController3D.gd")

func _ready() -> void:
	set_process(true)
	_generate_default_waypoints()

func set_player_reference(player: Node3D) -> void:
	player_ref = player

func _generate_default_waypoints() -> void:
	# Agar WorldBuilder orqali haqiqiy yo'l tugunlari berilmasa,
	# shahar ko'rinishini simulyatsiya qiluvchi grid-waypoint yaratamiz.
	_waypoints.clear()
	var grid_size := 6
	var spacing := 20.0
	for x in range(-grid_size, grid_size + 1):
		for z in range(-grid_size, grid_size + 1):
			_waypoints.append(Vector3(x * spacing, 0.0, z * spacing))

func set_waypoints(points: Array[Vector3]) -> void:
	if points.size() > 0:
		_waypoints = points

func _process(_delta: float) -> void:
	if player_ref == null:
		return
	_maybe_spawn_npc()
	_despawn_far_npcs()
	_reassign_arrived_npc_targets()

func _maybe_spawn_npc() -> void:
	if _npc_cars.size() >= max_npc_cars:
		return
	if _waypoints.is_empty():
		return

	var spawn_point := _waypoints[randi() % _waypoints.size()]
	var dist_to_player := spawn_point.distance_to(player_ref.global_position)
	if dist_to_player < 15.0 or dist_to_player > spawn_radius:
		return

	_spawn_npc_car(spawn_point)

func _spawn_npc_car(at_position: Vector3) -> void:
	var npc := _create_placeholder_car()
	npc.position = at_position
	npc.set("is_npc", true)
	npc.set("npc_speed", randf_range(npc_speed_min, npc_speed_max))
	npc.set("npc_target", _waypoints[randi() % _waypoints.size()])
	add_child(npc)
	_npc_cars.append(npc)

func _create_placeholder_car() -> Node3D:
	## Haqiqiy .glb model topilsa undan foydalanadi, topilmasa BoxMesh generatsiya qiladi.
	var car := CharacterBody3D.new()
	car.set_script(NPC_CAR_SCRIPT)

	var mesh_instance := MeshInstance3D.new()
	var glb_path := "res://assets/models/npc_car.glb"
	if ResourceLoader.exists(glb_path):
		var packed_scene: PackedScene = load(glb_path)
		var instanced := packed_scene.instantiate()
		car.add_child(instanced)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(1.8, 1.2, 4.0)
		mesh_instance.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(randf(), randf(), randf())
		mesh_instance.material_override = mat
		mesh_instance.position.y = 0.6
		car.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 1.2, 4.0)
	collision.shape = shape
	collision.position.y = 0.6
	car.add_child(collision)

	return car

func _despawn_far_npcs() -> void:
	var to_remove: Array[Node3D] = []
	for npc in _npc_cars:
		if not is_instance_valid(npc):
			to_remove.append(npc)
			continue
		if npc.global_position.distance_to(player_ref.global_position) > despawn_radius:
			to_remove.append(npc)

	for npc in to_remove:
		_npc_cars.erase(npc)
		if is_instance_valid(npc):
			npc.queue_free()

func _reassign_arrived_npc_targets() -> void:
	## TUZATISH: NPC o'z maqsadiga (npc_target) yetganda yangi tasodifiy
	## waypoint berilmasa, u abadiy sekin sudralib yuraveradi. Har freymda
	## tekshirib, yetib kelganlarga yangi maqsad tayinlaymiz.
	if _waypoints.is_empty():
		return
	for npc in _npc_cars:
		if not is_instance_valid(npc):
			continue
		var target: Vector3 = npc.get("npc_target")
		if npc.global_position.distance_to(target) <= NPC_ARRIVAL_THRESHOLD:
			npc.set("npc_target", _waypoints[randi() % _waypoints.size()])

func get_active_npc_count() -> int:
	return _npc_cars.size()
