extends Node3D
## TrafficManager — NPC mashinalar oqimi, spawn/despawn va waypoint boshqaruvi.

@export var max_npc_cars: int = 8
@export var spawn_radius: float = 120.0
@export var despawn_radius: float = 220.0
@export var spawn_interval_sec: float = 1.5

var player_ref: Node3D = null
var waypoints: Array[Vector3] = []

var _npcs: Array[Node3D] = []
var _spawn_timer: Timer

func _ready() -> void:
_normalize_radii()
_spawn_timer = Timer.new()
_spawn_timer.wait_time = max(0.2, spawn_interval_sec)
_spawn_timer.autostart = true
_spawn_timer.timeout.connect(_maybe_spawn_npc)
add_child(_spawn_timer)
for i in range(max_npc_cars):
_maybe_spawn_npc()

func _normalize_radii() -> void:
spawn_radius = max(25.0, spawn_radius)
if despawn_radius <= spawn_radius:
despawn_radius = spawn_radius + 80.0
max_npc_cars = max(1, max_npc_cars)

func set_waypoints(points: Array[Vector3]) -> void:
waypoints.clear()
for p in points:
waypoints.append(p)

func _maybe_spawn_npc() -> void:
_despawn_far_npcs()
if _npcs.size() >= max_npc_cars:
return

var origin := player_ref.global_position if (player_ref != null and is_instance_valid(player_ref)) else Vector3.ZERO
var npc := _create_npc_car()
var pos := _pick_target_around(origin, spawn_radius * 0.45, spawn_radius)
pos.y = 0.5
npc.global_position = pos
npc.set_meta("is_npc", true)
npc.set_meta("npc_speed", randf_range(9.0, 14.0))
npc.set_meta("npc_target", _pick_next_target(pos, origin))
add_child(npc)
_npcs.append(npc)

func _create_npc_car() -> Node3D:
var glb_path := "res://assets/models/npc_car.tscn"
if ResourceLoader.exists(glb_path):
var res := ResourceLoader.load(glb_path)
if res is PackedScene:
var inst := (res as PackedScene).instantiate()
if inst is Node3D:
return inst as Node3D

var root := Node3D.new()
root.name = "NpcCar_%d" % _npcs.size()
var mesh_inst := MeshInstance3D.new()
var box := BoxMesh.new()
box.size = Vector3(1.8, 1.4, 4.0)
mesh_inst.mesh = box
root.add_child(mesh_inst)
return root

func _despawn_far_npcs() -> void:
if player_ref == null or not is_instance_valid(player_ref):
return
var origin := player_ref.global_position
var kept: Array[Node3D] = []
for npc in _npcs:
if not is_instance_valid(npc):
continue
if npc.global_position.distance_to(origin) > despawn_radius:
npc.queue_free()
else:
kept.append(npc)
_npcs = kept

func _physics_process(delta: float) -> void:
var origin := player_ref.global_position if (player_ref != null and is_instance_valid(player_ref)) else Vector3.ZERO
for npc in _npcs:
if not is_instance_valid(npc):
continue
var target: Vector3 = npc.get_meta("npc_target", Vector3.ZERO)
var speed: float = float(npc.get_meta("npc_speed", 10.0))
if npc.has_method("set_npc_state"):
npc.call("set_npc_state", true, speed, target)

var to_target := target - npc.global_position
to_target.y = 0.0
if to_target.length() < 4.5:
_reassign_arrived_npc_targets(npc, origin)
continue
var dir := to_target.normalized()
npc.global_position += dir * speed * delta
npc.look_at(npc.global_position + dir, Vector3.UP)

func _reassign_arrived_npc_targets(npc: Node3D, origin: Vector3) -> void:
npc.set_meta("npc_target", _pick_next_target(npc.global_position, origin))

func _pick_next_target(current_pos: Vector3, origin: Vector3) -> Vector3:
if not waypoints.is_empty():
var candidate := waypoints[randi() % waypoints.size()]
if candidate.distance_to(current_pos) > 8.0:
return candidate
return _pick_target_around(origin, 30.0, spawn_radius)

func _pick_target_around(origin: Vector3, min_r: float, max_r: float) -> Vector3:
var angle := randf() * TAU
var dist := randf_range(min_r, max_r)
return origin + Vector3(cos(angle) * dist, 0.5, sin(angle) * dist)
